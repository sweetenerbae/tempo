import ChessCore

/// An explanation is valid only for the actual terminal board, including alternate lines.
public struct MateReport: Sendable {
  public struct Flight: Sendable {
    public let square: Square
    public let occupiedByDefender: Bool
    public let guards: [Square]
  }

  public struct Check: Sendable {
    public let source: Square
    public let guards: [Square]
    public let interpositions: [Square]
    public let failedCaptures: [Move]
    public let failedBlocks: [Move]
  }

  public let king: Square
  public let checks: [Check]
  public let flights: [Flight]

  public init?(_ board: Position) {
    guard board.isCheckmate else { return nil }
    let defender = board.turn
    let target = board.king(of: defender)
    king = target
    // Vacating the king's origin can reveal an attack on a potential flight square.
    let rays = board.removing(target)
    let candidates = board.pseudoLegalMoves
    flights = Square.all.compactMap { square in
      guard Self.distance(target, square) == 1 else { return nil }
      return Flight(
        square: square, occupiedByDefender: board[square]?.side == defender,
        guards: rays.attackers(of: square, by: defender.opposite))
    }
    checks = board.attackers(of: target, by: defender.opposite).map { source in
      let count = Self.distance(target, source)
      var between = [Square]()
      if board[source]?.kind != .knight && count > 1 {
        let dx = (source.file - target.file).signum()
        let dy = (source.rank - target.rank).signum()
        between = (1..<count).compactMap {
          Square(file: target.file + $0 * dx, rank: target.rank + $0 * dy)
        }
      }
      return Check(
        source: source,
        guards: rays.attackers(of: source, by: defender.opposite),
        interpositions: between,
        failedCaptures: candidates.filter { move in
          if move.to == source { return true }
          // An en passant capture lands behind the pawn it would remove.
          return move.to == board.enPassant && board[move.from]?.kind == .pawn
            && move.from.rank == source.rank && move.to.file == source.file
        },
        failedBlocks: candidates.filter { $0.from != target && between.contains($0.to) })
    }
  }

  private static func distance(_ a: Square, _ b: Square) -> Int {
    max(abs(a.file - b.file), abs(a.rank - b.rank))
  }
}
