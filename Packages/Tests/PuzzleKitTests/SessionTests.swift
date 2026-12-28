import ChessCore
import Foundation
import PuzzleKit
import Testing

struct SessionTests {
  private func study(_ id: String) throws -> Puzzle {
    let catalog = try PuzzleCatalog.load()
    return try #require(catalog.first { $0.id == id })
  }

  @Test func launchAndRetry() throws {
    let puzzle = try study("tempo-001")
    var session = try PuzzleSession(puzzle: puzzle)
    #expect(session.hint?.uci == "e1e8")
    let illegal = try #require(Move(uci: "e1f2"))
    let wrong = try #require(Move(uci: "e1e2"))
    let mate = try #require(session.hint)
    #expect(session.play(illegal) == .illegal)
    #expect(session.play(wrong) == .incorrect)
    #expect(session.position.fen == puzzle.fen)
    #expect(session.history.isEmpty)
    #expect(session.play(mate) == .solved)
    #expect(session.play(mate) == .illegal)
    #expect(session.hint == nil)
    #expect(session.position.isCheckmate)
    session.retry()
    #expect(!session.solved && session.history.isEmpty)
    #expect(session.position.fen == puzzle.fen)
  }

  @Test func replyAndResume() throws {
    let puzzle = try study("tempo-008")
    var session = try PuzzleSession(puzzle: puzzle)
    let move = try #require(session.hint)
    let reply = try #require(Move(uci: "f8g8"))
    #expect(session.play(move) == .correct(reply: reply))
    var restored = try PuzzleSession(puzzle: puzzle, history: session.history)
    #expect(restored.position == session.position)
    let finish = try #require(restored.hint)
    #expect(finish.uci == "h6f7")
    #expect(restored.play(finish) == .solved)
    #expect(restored.history == ["a2g8", "h6f7"])
    for bad in [["??"], ["h6f7"], restored.history + ["a2g8"]] {
      #expect(throws: CatalogError.invalidHistory) {
        try PuzzleSession(puzzle: puzzle, history: bad)
      }
    }
  }

  @Test func acceptsOtherMatesAndUnderpromotion() throws {
    let puzzle = try study("tempo-019")
    var session = try PuzzleSession(puzzle: puzzle)
    #expect(session.hint?.uci == "a7a8q")
    let rook = try #require(Move(uci: "a7a8r"))
    #expect(session.play(rook) == .solved)
    #expect(session.position.isCheckmate)
  }

  @Test func acceptsAlternativeForcedMate() throws {
    let puzzle = try study("tempo-004")
    let other = try #require(puzzle.wins.dropFirst().first)
    var session = try PuzzleSession(puzzle: puzzle)
    let move = try #require(Move(uci: other.move))
    let reply = try #require(other.defenses.first.flatMap { Move(uci: $0.move) })
    #expect(session.play(move) == .correct(reply: reply))
    let finish = try #require(session.hint)
    #expect(session.play(finish) == .solved)
  }

  @Test func rejectsCorruptResources() throws {
    let item = try study("tempo-001")
    let encoder = JSONEncoder()
    let duplicate = try encoder.encode([item, item])
    #expect(throws: CatalogError.duplicate(item.id)) { try PuzzleCatalog.decode(duplicate) }
    #expect(throws: CatalogError.empty) { try PuzzleCatalog.decode(Data("[]".utf8)) }
    #expect(throws: DecodingError.self) { try PuzzleCatalog.decode(Data("{".utf8)) }
    let source = String(decoding: try encoder.encode([item]), as: UTF8.self)
    for bad in ["white", "e1e8"] {
      let replacement = bad == "white" ? "black" : "xxxx"
      let data = Data(source.replacingOccurrences(of: bad, with: replacement).utf8)
      #expect(throws: CatalogError.invalidStudy(item.id)) { try PuzzleCatalog.decode(data) }
    }
  }

  @Test func cancelledLoadStopsBeforeDecoding() async {
    let load = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try PuzzleCatalog.decode(Data())
    }
    await #expect(throws: CancellationError.self) { try await load.value }
  }

  @Test func bundledProofs() throws {
    let catalog = try PuzzleCatalog.load()
    #expect(catalog.count >= 50)
    #expect(Set(catalog.map(\.theme)) == Set(Theme.allCases))
    #expect(Set(catalog.map(\.difficulty)) == Set(Difficulty.allCases))
    #expect(Set(catalog.map(\.side)) == Set(Side.allCases))
    for puzzle in catalog {
      #expect(puzzle.solution.count == puzzle.mateIn * 2 - 1)
      var session = try PuzzleSession(puzzle: puzzle)
      for _ in 0..<puzzle.mateIn {
        let move = try #require(session.hint)
        _ = session.play(move)
      }
      #expect(session.solved && session.position.isCheckmate)
      try verifyDefenses(puzzle.wins, in: Position(fen: puzzle.fen), remaining: puzzle.mateIn)
    }
  }

  /// Replay every stored edge independently of the compiler, including replies
  /// that the deterministic session never picks in normal play.
  private func verifyDefenses(_ wins: [Win], in board: Position, remaining: Int) throws {
    try #require(remaining > 0 && !wins.isEmpty)
    for win in wins {
      let move = try #require(Move(uci: win.move))
      let checked = try board.applying(move)
      if win.defenses.isEmpty {
        #expect(checked.isCheckmate)
      } else {
        #expect(Set(win.defenses.map(\.move)) == Set(checked.legalMoves.map(\.uci)))
        for reply in win.defenses {
          let defense = try #require(Move(uci: reply.move))
          try verifyDefenses(reply.wins, in: checked.applying(defense), remaining: remaining - 1)
        }
      }
    }
  }
}
