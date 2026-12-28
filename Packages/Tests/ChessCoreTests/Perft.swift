import ChessCore
import Testing

struct Perft {
  private func count(_ position: Position, depth: Int) -> Int {
    if depth == 1 { return position.legalMoves.count }
    return position.successors().reduce(0) { $0 + count($1.1, depth: depth - 1) }
  }

  @Test func initial() throws {
    let start = try Position(fen: Position.startingFEN)
    for (index, expected) in [20, 400, 8_902, 197_281].enumerated() {
      #expect(count(start, depth: index + 1) == expected)
    }
  }

  // Fixtures 2–5 from https://chessprogramming.org/Perft_Results
  @Test(arguments: [
    ("r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1", 97_862),
    ("8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", 2_812),
    ("r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", 9_467),
    ("rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", 62_379),
  ])
  func referenceDepthThree(fen: String, nodes: Int) throws {
    #expect(count(try Position(fen: fen), depth: 3) == nodes)
  }
}
