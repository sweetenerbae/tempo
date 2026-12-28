public enum Side: String, Sendable, Codable, CaseIterable {
  case white, black
  public var opposite: Side { self == .white ? .black : .white }
  var direction: Int { self == .white ? 1 : -1 }
  var home: Int { self == .white ? 0 : 7 }
}

public enum PieceKind: String, Sendable, Codable, CaseIterable {
  case pawn, knight, bishop, rook, queen, king

  var symbol: String {
    switch self {
    case .pawn: "P"
    case .knight: "N"
    case .bishop: "B"
    case .rook: "R"
    case .queen: "Q"
    case .king: "K"
    }
  }
  static let promotions: [PieceKind] = [.queen, .rook, .bishop, .knight]
}

public struct Piece: Hashable, Sendable {
  public let side: Side
  public let kind: PieceKind
  public init(side: Side, kind: PieceKind) {
    self.side = side
    self.kind = kind
  }
  var fen: String { side == .white ? kind.symbol : kind.symbol.lowercased() }
  static let symbols = Dictionary(
    uniqueKeysWithValues: Side.allCases.flatMap { side in
      PieceKind.allCases.map { kind in
        let piece = Piece(side: side, kind: kind)
        return (piece.fen, piece)
      }
    })
}

/// File and rank are zero-based, with a1 at index 0.
public struct Square: Hashable, Sendable {
  let index: Int
  public var file: Int { index % 8 }
  public var rank: Int { index / 8 }
  public var name: String { fileLabel + String(rank + 1) }
  var fileLabel: String { String(UnicodeScalar(UInt8(file + 97))) }
  public static let all: [Square] = (0..<64).map(Square.init(index:))

  init(index: Int) { self.index = index }
  public init?(file: Int, rank: Int) {
    guard (0..<8).contains(file), (0..<8).contains(rank) else { return nil }
    index = rank * 8 + file
  }
  public init?(_ name: String) {
    guard name.utf8.count == 2, let f = name.utf8.first, let r = name.utf8.last else { return nil }
    self.init(file: Int(f) - 97, rank: Int(r) - 49)
  }
  func offset(_ fileDelta: Int, _ rankDelta: Int) -> Square? {
    Square(file: file + fileDelta, rank: rank + rankDelta)
  }
}

public struct Move: Hashable, Sendable {
  public let from: Square
  public let to: Square
  public let promotion: PieceKind?

  public init(from: Square, to: Square, promotion: PieceKind? = nil) {
    self.from = from
    self.to = to
    self.promotion = promotion
  }
  public init?(uci: String) {
    guard uci.utf8.count == 4 || uci.utf8.count == 5,
      let from = Square(String(uci.prefix(2))),
      let to = Square(String(uci.dropFirst(2).prefix(2))), from != to
    else { return nil }
    let suffix = String(uci.dropFirst(4))
    let promotion = PieceKind.promotions.first { $0.symbol.lowercased() == suffix }
    guard suffix.isEmpty || promotion != nil else { return nil }
    self.init(from: from, to: to, promotion: promotion)
  }
  public var uci: String { from.name + to.name + (promotion?.symbol.lowercased() ?? "") }
}

public enum ChessError: Error, Equatable, Sendable {
  case invalidFEN, illegalMove
}
