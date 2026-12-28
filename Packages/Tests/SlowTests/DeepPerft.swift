import ChessCore
import Foundation
import Testing

struct DeepPerft {
  @Test(.enabled(if: ProcessInfo.processInfo.environment["TEMPO_SLOW"] == "1"))
  func initialDepthFive() throws {
    func count(_ position: Position, depth: Int) -> Int {
      if depth == 1 { return position.legalMoves.count }
      return position.successors().reduce(0) { $0 + count($1.1, depth: depth - 1) }
    }
    let start = try Position(fen: Position.startingFEN)
    let elapsed = ContinuousClock().measure {
      let nodes = count(start, depth: 5)
      #expect(nodes == 4_865_609)
    }
    print("Initial position, depth 5: \(elapsed)")
  }
}
