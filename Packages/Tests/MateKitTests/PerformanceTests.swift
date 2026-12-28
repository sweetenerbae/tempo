import ChessCore
import PuzzleKit
import XCTest

final class PerformanceTests: XCTestCase {
  func testLoadCatalogue() throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["TEMPO_BENCH"] == "1")
    measure {
      do {
        let catalogue = try PuzzleCatalog.load()
        XCTAssertGreaterThanOrEqual(catalogue.count, 50)
      } catch { XCTFail(String(describing: error)) }
    }
  }

  func testLegalMovesForCatalogue() throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["TEMPO_BENCH"] == "1")
    let positions = try PuzzleCatalog.load().map { try Position(fen: $0.fen) }
    measure {
      let count = positions.reduce(0) { $0 + $1.legalMoves.count }
      XCTAssertGreaterThanOrEqual(count, positions.count)
    }
  }
}
