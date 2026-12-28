struct Castle: Hashable, Sendable {
  let side: Side
  let flag: Character
  let king: Square
  let rook: Square
  let transit: Square
  let destination: Square
  let extra: Square?

  init(_ side: Side, _ flag: Character, short: Bool) {
    self.side = side
    self.flag = flag
    let base = side.home * 8
    king = Square(index: base + 4)
    rook = Square(index: base + (short ? 7 : 0))
    transit = Square(index: base + (short ? 5 : 3))
    destination = Square(index: base + (short ? 6 : 2))
    extra = short ? nil : Square(index: base + 1)
  }
  static let all = [
    Castle(.white, "K", short: true), Castle(.white, "Q", short: false),
    Castle(.black, "k", short: true), Castle(.black, "q", short: false),
  ]
}

public struct Position: Hashable, Sendable {
  public static let startingFEN = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1"
  var board: [Piece?]
  var whiteKing: Square
  var blackKing: Square
  var rights: [Castle]
  public internal(set) var turn: Side
  public internal(set) var enPassant: Square?
  public internal(set) var halfmove: Int
  public internal(set) var fullmove: Int

  public subscript(_ square: Square) -> Piece? { board[square.index] }
  public func king(of side: Side) -> Square { side == .white ? whiteKing : blackKing }

  /// A geometric analysis snapshot only. The cached king origins are preserved
  /// so attackers can be queried through a vacated square.
  public func removing(_ square: Square) -> Position {
    var copy = self
    copy.board[square.index] = nil
    return copy
  }

  public init(fen: String) throws {
    guard fen.utf8.count <= 256 else { throw ChessError.invalidFEN }
    let fields = fen.split(separator: " ")
    guard fields.count == 6, fields[1] == "w" || fields[1] == "b",
      let half = Int(fields[4]), half >= 0, String(half) == fields[4],
      let full = Int(fields[5]), full > 0, String(full) == fields[5]
    else {
      throw ChessError.invalidFEN
    }
    halfmove = half
    fullmove = full
    turn = fields[1] == "w" ? .white : .black
    let rows = fields[0].split(separator: "/", omittingEmptySubsequences: false)
    guard rows.count == 8 else { throw ChessError.invalidFEN }
    var pieces = [Piece?]()
    for row in rows.reversed() {
      let start = pieces.count
      var gap = false
      for symbol in row {
        if let piece = Piece.symbols[String(symbol)] {
          pieces.append(piece)
          gap = false
        } else if !gap, symbol.isASCII, let n = symbol.wholeNumberValue, (1...8).contains(n) {
          pieces.append(contentsOf: repeatElement(nil, count: n))
          gap = true
        } else {
          throw ChessError.invalidFEN
        }
      }
      guard pieces.count - start == 8 else { throw ChessError.invalidFEN }
    }
    board = pieces
    whiteKing = try Self.validate(pieces, side: .white)
    blackKing = try Self.validate(pieces, side: .black)
    rights = Castle.all.filter { fields[2].contains($0.flag) }
    guard fields[2] == "-" || fields[2].count == rights.count,
      rights.allSatisfy({
        pieces[$0.king.index] == Piece(side: $0.side, kind: .king)
          && pieces[$0.rook.index] == Piece(side: $0.side, kind: .rook)
      }),
      !attacked(king(of: turn.opposite), by: turn)
    else { throw ChessError.invalidFEN }

    if fields[3] != "-" {
      guard let target = Square(String(fields[3])), target.rank == (turn == .white ? 5 : 2),
        half == 0, self[target] == nil,
        let pawn = target.offset(0, -turn.direction), let origin = target.offset(0, turn.direction),
        self[pawn] == Piece(side: turn.opposite, kind: .pawn), self[origin] == nil
      else {
        throw ChessError.invalidFEN
      }
      enPassant = target
    }
  }

  private static func validate(_ pieces: [Piece?], side: Side) throws -> Square {
    let own = Square.all.filter { pieces[$0.index]?.side == side }
    func squares(_ kind: PieceKind) -> [Square] { own.filter { pieces[$0.index]?.kind == kind } }
    let kings = squares(.king)
    let pawns = squares(.pawn)
    let bishops = squares(.bishop)
    let light = bishops.filter { ($0.file + $0.rank) % 2 == 1 }.count
    let bishopPromotions = max(0, light - 1) + max(0, bishops.count - light - 1)
    let promotions =
      bishopPromotions + max(0, squares(.queen).count - 1)
      + max(0, squares(.rook).count - 2) + max(0, squares(.knight).count - 2)
    guard own.count <= 16, kings.count == 1, pawns.count + promotions <= 8,
      pawns.allSatisfy({ (1...6).contains($0.rank) })
    else { throw ChessError.invalidFEN }
    return kings[0]
  }

  public var fen: String {
    var rows: [String] = []
    for rank in (0..<8).reversed() {
      var row = ""
      var gap = 0
      for file in 0..<8 {
        guard let piece = board[rank * 8 + file] else {
          gap += 1
          continue
        }
        if gap > 0 {
          row += String(gap)
          gap = 0
        }
        row += piece.fen
      }
      if gap > 0 { row += String(gap) }
      rows.append(row)
    }
    return [
      rows.joined(separator: "/"), turn == .white ? "w" : "b",
      rights.isEmpty ? "-" : String(rights.map(\.flag)), enPassant?.name ?? "-",
      String(halfmove), String(fullmove),
    ].joined(separator: " ")
  }
}
