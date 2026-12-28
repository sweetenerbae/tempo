import ChessCore
import Testing

private func move(_ uci: String) throws -> Move { try #require(Move(uci: uci)) }
private func square(_ name: String) throws -> Square { try #require(Square(name)) }

struct RulesTests {
  @Test func coordinatesAndUCI() throws {
    for s in Square.all {
      #expect(Square(s.name) == s)
      #expect(Square(file: s.file, rank: s.rank) == s)
    }
    for name in ["", "é", "A8", "a9", "i2", "は", "b2b"] { #expect(Square(name) == nil) }
    #expect(Square(file: Int.max, rank: 0) == nil)
    for uci in ["", "a1a1", "♜e4", "e2e4q!", "a7a8k", "a2a1P", "c4i5", "f9g7"] {
      #expect(Move(uci: uci) == nil)
    }
    for uci in ["a2a3", "b7b8q", "f2g1n", "e7d8r", "c7c8b"] {
      #expect(try move(uci).uci == uci)
    }
  }

  @Test(arguments: [
    "", String(repeating: "8", count: 300), "8/8 w - - 0 1",
    "8/8/8/8/8/8/8/8 w - - 0 1",
    "4k3/8/8/44/8/8/8/4K3 w - - 0 1",
    "4k3/8/8/8/8/8/8/4K2 w - - 0 1",
    "4k3/8/8/8/8/8/8/4K2P w - - 0 1",
    "4k3/8/8/8/8/8/8/4K2K w - - 0 1",
    "4k3/8/8/8/8/8/8/4K3 w K - 0 1",
    "4k3/8/8/8/8/8/8/4K2R w KK - 0 1",
    "4k3/8/8/8/8/8/8/4K3 w - d6 0 1",
    "4k3/8/8/8/8/8/8/4K3 w - - -1 1",
    "4k3/8/8/8/8/8/8/4K3 w - - 0 0",
    "4k3/8/8/8/8/8/8/4K3 x - - 0 1",
    "4k3/4K3/8/8/8/8/8/8 w - - 0 1",
    "4k3/8/8/8/8/8/4R3/4K3 w - - 0 1",
    "4k3/8/8/8/8/P7/PPPPPPPP/4K3 w - - 0 1",
    "4k3/8/8/8/8/8/PPPPPPPP/2B1B1K1 w - - 0 1",
  ])
  func invalidFEN(_ fen: String) {
    #expect(throws: ChessError.invalidFEN) { try Position(fen: fen) }
  }

  @Test func rejectsInvalidMovesAndPreservesState() throws {
    var game = Game(position: try Position(fen: Position.startingFEN))
    for uci in ["b1b2", "a1a8", "e2e5", "e2e4q", "a7a6", "e3e4", "e1g1"] {
      #expect(throws: ChessError.illegalMove) { try game.play(move(uci)) }
    }
    #expect(game.position.fen == Position.startingFEN)
    let undone = game.undo()
    #expect(!undone)
  }

  @Test func roundTripAndUndo() throws {
    var game = Game(position: try Position(fen: Position.startingFEN))
    let line = ["e2e4", "c7c5", "g1f3", "d7d6", "f1b5", "b8c6", "e1g1"]
    for uci in line {
      try game.play(move(uci))
      #expect(try Position(fen: game.position.fen) == game.position)
    }
    #expect(game.position.fullmove == 4)
    #expect(game.position.halfmove == 3)
    for _ in line {
      let undone = game.undo()
      #expect(undone)
    }
    #expect(game.position.fen == Position.startingFEN)
  }

  @Test func castling() throws {
    let throughCheck = try Position(fen: "k4r2/8/8/8/8/8/8/4K2R w K - 0 1")
    #expect(!throughCheck.legalMoves.contains(try move("e1g1")))
    let start = try Position(fen: "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
    #expect(try start.san(move("e1g1")) == "O-O")
    #expect(try start.san(move("e1c1")) == "O-O-O")
    let long = try start.applying(move("e1c1"))
    #expect(long.fen == "r3k2r/8/8/8/8/8/8/2KR3R b kq - 1 1")
    let capture = try start.applying(move("a1a8"))
    #expect(capture.fen == "R3k2r/8/8/8/8/8/8/4K2R b Kk - 0 1")
    #expect(!capture.legalMoves.contains(try move("e8g8")))
  }

  @Test func enPassant() throws {
    let pinned = try Position(fen: "7k/8/8/r4pPK/8/8/8/8 w - f6 0 2")
    let take = try move("g5f6")
    #expect(pinned.pseudoLegalMoves.contains(take))
    #expect(!pinned.legalMoves.contains(take))
    let evasion = try Position(fen: "7k/8/8/5pP1/6K1/8/8/8 w - f6 0 2")
    #expect(evasion.isCheck)
    #expect(try evasion.san(take) == "gxf6")
    #expect(try evasion.applying(take).fen == "7k/8/5P2/8/6K1/8/8/8 b - - 0 2")
  }

  @Test func promotions() throws {
    let position = try Position(fen: "7k/P7/8/8/8/8/8/4K3 w - - 0 1")
    #expect(Set(position.legalMoves.compactMap(\.promotion)) == [.queen, .rook, .bishop, .knight])
    #expect(try position.san(move("a7a8q")) == "a8=Q+")
    #expect(try position.san(move("a7a8n")) == "a8=N")
    #expect(throws: ChessError.illegalMove) { try position.applying(move("a7a8")) }
  }

  @Test func pinsAndDisambiguation() throws {
    let pinned = try Position(fen: "k3r3/8/8/8/8/8/4N1N1/4K3 w - - 0 1")
    let target = try square("f4")
    #expect(pinned.attackers(of: target, by: .white).count == 2)
    #expect(pinned.attackedSquares(by: .white).contains(target))
    #expect(try pinned.san(move("g2f4")) == "Nf4")
    let many = try Position(fen: "k7/4N3/8/8/8/2N1N3/8/4K3 w - - 0 1")
    #expect(try many.san(move("e3d5")) == "Ne3d5")
    #expect(try many.san(move("e7d5")) == "N7d5")
    #expect(try many.san(move("c3d5")) == "Ncd5")
  }

  @Test func doubleCheckAndVacatedSquare() throws {
    let position = try Position(fen: "k3r3/8/8/8/2b5/8/4K3/7R w - - 0 1")
    let king = position.king(of: .white)
    #expect(position.attackers(of: king, by: .black).count == 2)
    #expect(position.hasLegalMove)
    #expect(position.legalMoves.allSatisfy { $0.from == king })
    let retreat = try square("e1")
    #expect(position.attackers(of: retreat, by: .black).isEmpty)
    #expect(try position.removing(king).attackers(of: retreat, by: .black) == [square("e8")])
  }

  @Test func mateAndStalemate() throws {
    var game = Game(position: try Position(fen: Position.startingFEN))
    for uci in ["f2f3", "e7e5", "g2g4"] { try game.play(move(uci)) }
    #expect(try game.position.san(move("d8h4")) == "Qh4#")
    try game.play(move("d8h4"))
    #expect(game.position.isCheckmate)
    #expect(!game.position.isStalemate)
    let draw = try Position(fen: "k7/8/1QK5/8/8/8/8/8 b - - 0 1")
    #expect(!draw.isCheckmate)
    #expect(draw.isStalemate)
  }
}
