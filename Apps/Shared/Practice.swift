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

  func restoredSession(for puzzle: Puzzle) throws -> PuzzleSession {
    guard id == puzzle.id, (0..<puzzle.mateIn).contains(path.count),
      seconds.isFinite, seconds >= 0, (0..<Int.max).contains(mistakes),
      (0..<Int.max).contains(hints)
    else { throw CatalogError.invalidHistory }
    let session = try PuzzleSession(puzzle: puzzle, history: path)
    guard !session.solved else { throw CatalogError.invalidHistory }
    return session
  }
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
  @ObservationIgnored private let uptime: () -> TimeInterval
  @ObservationIgnored private var start: TimeInterval?
  @ObservationIgnored private let save: (Practice, Bookmark?) -> Void
  @ObservationIgnored private let onFinish: (Practice, Attempt) -> Void
  var puzzle: Puzzle { session.puzzle }
  var finished: Bool { session.solved || expired }
  var moves: [Move] { legal.filter { $0.from == selection } }

  init(
    _ puzzle: Puzzle, restoring: Bookmark,
    uptime: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    save: @escaping (Practice, Bookmark?) -> Void,
    finish: @escaping (Practice, Attempt) -> Void
  ) throws {
    let session = try restoring.restoredSession(for: puzzle)
    self.uptime = uptime
    self.session = session
    self.id = restoring.run
    let legal = session.position.legalMoves
    self.legal = legal
    self.bookmark = restoring
    if let square = restoring.selected.flatMap(Square.init),
      legal.contains(where: { $0.from == square })
    {
      self.selection = square
    }
    self.status = restoring.wrong ? "wrong" : ""
    self.save = save
    self.onFinish = finish
  }

  var elapsed: TimeInterval {
    bookmark.seconds + (start.map { max(0, uptime() - $0) } ?? 0)
  }
  var remaining: Int { Int(ceil(max(0, 60 - elapsed))) }

  func resume() {
    guard !finished, start == nil else { return }
    checkTime()
    guard !finished else { return }
    start = uptime()
    checkpoint()
  }

  func pause() {
    checkTime()
    guard !finished, start != nil else { return }
    checkpoint()
    start = nil
  }

  private func checkpoint() {
    bookmark.seconds = elapsed
    if start != nil { start = uptime() }
    bookmark.selected = selection?.name
    bookmark.path = session.history
    bookmark.wrong = status == "wrong"
    save(self, bookmark)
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
    checkTime()
    guard !finished, let move = session.hint else { return }
    if bookmark.hints < Int.max { bookmark.hints += 1 }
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
      if bookmark.mistakes < Int.max { bookmark.mistakes += 1 }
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
    checkTime()
    guard !finished else { return }
    session.retry()
    promotions = []
    notation = ""
    selection = nil
    hinted = nil
    status = ""
    legal = session.position.legalMoves
    checkpoint()
  }

  func checkTime() {
    if bookmark.timed && !finished && remaining == 0 {
      expired = true
      selection = nil
      promotions = []
      hinted = nil
      notation = ""
      status = "timeout"
      finish()
    }
  }

  private func finish() {
    bookmark.seconds = bookmark.timed ? min(60, elapsed) : elapsed
    start = nil
    legal = []
    onFinish(
      self,
      Attempt(
        id: id, puzzleID: puzzle.id, theme: puzzle.theme.rawValue, seconds: bookmark.seconds,
        mistakes: bookmark.mistakes, hints: bookmark.hints, solved: session.solved))
    save(self, nil)
  }
}
