import ChessCore
import MateKit
import PuzzleKit
import Testing

@Test func backRankXRay() throws {
  let board = try Position(fen: "4R1k1/5ppp/8/8/8/8/8/K7 b - - 0 1")
  let report = try #require(MateReport(board))
  #expect(report.checks.first?.interpositions.map(\.name) == ["f8"])
  #expect(report.flights.first { $0.square.name == "h8" }?.guards.map(\.name) == ["e8"])
  #expect(report.flights.filter(\.occupiedByDefender).count == 3)
}

@Test func contactMateAndNonMate() throws {
  let report = try #require(MateReport(Position(fen: "7k/6Q1/5K2/8/8/8/8/8 b - - 0 1")))
  #expect(report.checks.first?.guards.map(\.name) == ["f6"])
  #expect(report.checks.first?.interpositions.isEmpty == true)
  #expect(try MateReport(Position(fen: "7k/5Q2/6K1/8/8/8/8/8 b - - 0 1")) == nil)
}

@Test func explainEveryCanonicalMate() throws {
  for puzzle in try PuzzleCatalog.load() {
    var board = try Position(fen: puzzle.fen)
    for uci in puzzle.solution {
      board = try board.applying(#require(Move(uci: uci)))
    }
    let report = try #require(MateReport(board))
    #expect(!report.checks.isEmpty)
    #expect(report.flights.allSatisfy { $0.occupiedByDefender || !$0.guards.isEmpty })
  }
}

@Test func doubleCheckDefensesCannotStopBothAttackers() throws {
  let board = try Position(fen: "R6k/2r1rNpp/8/8/8/8/8/6K1 b - - 1 1")
  let report = try #require(MateReport(board))
  #expect(report.checks.count == 2)
  let rook = try #require(report.checks.first { $0.source.name == "a8" })
  let knight = try #require(report.checks.first { $0.source.name == "f7" })
  #expect(Set(rook.failedBlocks.map(\.uci)) == ["c7c8", "e7e8"])
  #expect(knight.failedCaptures.map(\.uci) == ["e7f7"])
  #expect(knight.interpositions.isEmpty)
}
