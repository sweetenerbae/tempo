import ChessCore
import Foundation
import MateKit
import Observation
import ProgressKit
import PuzzleKit

struct Bookmark: Codable {
  let id: String
  var run = UUID()
  var path: [String] = []
  var mistakes = 0
  var hints = 0
  var seconds: Double = 0
  var timed = false
  var selected: String?
  var wrong = false
}

@MainActor @Observable
final class Practice: Identifiable {
  let id: UUID
  private(set) var session: PuzzleSession
  private(set) var legal: [Move]
  private(set) var selection: Square?
  private(set) var status = ""
  private(set) var bookmark: Bookmark
  private(set) var report: MateReport?
  private(set) var notation = ""
  private(set) var expired = false
  private(set) var hinted: Square?
  var promotions: [Move] = []
  @ObservationIgnored private var start: TimeInterval?
  @ObservationIgnored private let save: (Bookmark?) -> Void
  @ObservationIgnored private let onFinish: (Attempt) -> Void
  var puzzle: Puzzle { session.puzzle }
  var finished: Bool { session.solved || expired }
  var moves: [Move] { legal.filter { $0.from == selection } }

  init(
    _ puzzle: Puzzle, restoring: Bookmark, save: @escaping (Bookmark?) -> Void,
    finish: @escaping (Attempt) -> Void
  ) throws {
    let session = try PuzzleSession(puzzle: puzzle, history: restoring.path)
    self.session = session
    self.id = restoring.run
    self.legal = session.position.legalMoves
    self.bookmark = restoring
    self.selection = restoring.selected.flatMap(Square.init)
    self.status = restoring.wrong ? "wrong" : ""
    self.save = save
    self.onFinish = finish
  }

  var elapsed: TimeInterval {
    bookmark.seconds + (start.map { max(0, ProcessInfo.processInfo.systemUptime - $0) } ?? 0)
  }
  var remaining: Int { max(0, Int(ceil(60 - elapsed))) }

  func resume() {
    guard !finished, start == nil else { return }
    start = ProcessInfo.processInfo.systemUptime
    checkpoint()
  }

  func pause() {
    guard !finished else { return }
    checkpoint()
    start = nil
  }

  private func checkpoint() {
    bookmark.seconds = elapsed
    if start != nil { start = ProcessInfo.processInfo.systemUptime }
    bookmark.selected = selection?.name
    bookmark.path = session.history
    bookmark.wrong = status == "wrong"
    save(bookmark)
  }

  func tap(_ square: Square) {
    guard !finished else { return }
    checkTime()
    guard !finished else { return }
    hinted = nil
    status = ""
    let chosen = moves.filter { $0.to == square }
    if chosen.count > 1 {
      promotions = chosen
    } else if let move = chosen.first {
      play(move)
    } else {
      selection =
        selection == square || !legal.contains(where: { $0.from == square }) ? nil : square
      checkpoint()
    }
  }

  func hint() {
    guard !finished, let move = session.hint else { return }
    bookmark.hints += 1
    selection = move.from
    hinted = move.to
    status = "hint"
    checkpoint()
  }

  func play(_ move: Move) {
    checkTime()
    guard !finished else { return }
    let previous = session.position
    selection = nil
    promotions = []
    hinted = nil
    switch session.play(move) {
    case .illegal: status = "illegal"
    case .incorrect:
      status = "wrong"
      bookmark.mistakes += 1
    case .correct(let reply):
      status = "reply"
      notation = reply.uci
      legal = session.position.legalMoves
    case .solved:
      notation = (try? previous.san(move)) ?? move.uci
      status = "solved"
      report = MateReport(session.position)
      finish()
      return
    }
    checkpoint()
  }

  func retry() {
    guard !finished else { return }
    session.retry()
    selection = nil
    hinted = nil
    status = ""
    legal = session.position.legalMoves
    checkpoint()
  }

  func checkTime() {
    if bookmark.timed && !finished && remaining == 0 {
      expired = true
      status = "timeout"
      finish()
    }
  }

  private func finish() {
    bookmark.seconds = elapsed
    start = nil
    legal = []
    onFinish(
      Attempt(
        id: id, puzzleID: puzzle.id, theme: puzzle.theme.rawValue, seconds: bookmark.seconds,
        mistakes: bookmark.mistakes, hints: bookmark.hints, solved: session.solved))
    save(nil)
  }
}
