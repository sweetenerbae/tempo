/// Precompute edge clipping once for both move generation and attack scans.
private struct Geometry: Sendable {
  let jumps: [Square]
  let neighbors: [Square]
  let whiteCaptures: [Square]
  let blackCaptures: [Square]
  let rays: [(kind: PieceKind, squares: [Square])]

  static let table = Square.all.map(Geometry.init)
  init(_ square: Square) {
    jumps = [(1, 2), (2, 1), (2, -1), (1, -2), (-1, -2), (-2, -1), (-2, 1), (-1, 2)].compactMap(
      square.offset)
    let steps = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
    neighbors = steps.compactMap(square.offset)
    whiteCaptures = [-1, 1].compactMap { square.offset($0, 1) }
    blackCaptures = [-1, 1].compactMap { square.offset($0, -1) }
    rays = steps.map { dx, dy in
      var ray: [Square] = []
      var next = square.offset(dx, dy)
      while let target = next {
        ray.append(target)
        next = target.offset(dx, dy)
      }
      return (dx == 0 || dy == 0 ? .rook : .bishop, ray)
    }
  }
  func captures(_ side: Side) -> [Square] { side == .white ? whiteCaptures : blackCaptures }
}

extension Position {
  public var isCheck: Bool { attacked(king(of: turn), by: turn.opposite) }
  public var isCheckmate: Bool { isCheck && !hasLegalMove }
  public var isStalemate: Bool { !isCheck && !hasLegalMove }

  /// Geometric attacks count pinned attackers too, as required for king safety.
  public func attackers(of square: Square, by side: Side) -> [Square] {
    var result: [Square] = []
    _ = scan(square, side) {
      result.append($0)
      return false
    }
    return result
  }

  public func attackedSquares(by side: Side) -> Set<Square> {
    Set(Square.all.filter { attacked($0, by: side) })
  }

  func attacked(_ square: Square, by side: Side) -> Bool {
    scan(square, side) { _ in true }
  }

  private func scan(_ square: Square, _ side: Side, until stop: (Square) -> Bool) -> Bool {
    let geometry = Geometry.table[square.index]
    for origin in geometry.captures(side.opposite)
    where self[origin] == Piece(side: side, kind: .pawn) && stop(origin) { return true }
    for origin in geometry.jumps
    where self[origin] == Piece(side: side, kind: .knight) && stop(origin) { return true }
    for origin in geometry.neighbors
    where self[origin] == Piece(side: side, kind: .king) && stop(origin) { return true }
    for ray in geometry.rays {
      for origin in ray.squares {
        guard let piece = self[origin] else { continue }
        if piece.side == side && (piece.kind == ray.kind || piece.kind == .queen) && stop(origin) {
          return true
        }
        break
      }
    }
    return false
  }

  public var pseudoLegalMoves: [Move] {
    var moves: [Move] = []
    moves.reserveCapacity(32)
    for square in Square.all { appendCandidates(from: square, to: &moves) }
    return moves
  }

  private func appendCandidates(from: Square, to moves: inout [Move]) {
    guard let piece = self[from], piece.side == turn else { return }
    let geometry = Geometry.table[from.index]
    switch piece.kind {
    case .pawn:
      func push(_ target: Square) {
        if target.rank == turn.opposite.home {
          for promotion in PieceKind.promotions {
            moves.append(Move(from: from, to: target, promotion: promotion))
          }
        } else {
          moves.append(Move(from: from, to: target))
        }
      }
      let step = turn.direction
      if let one = from.offset(0, step), self[one] == nil {
        push(one)
        if from.rank == turn.home + step, let two = one.offset(0, step), self[two] == nil {
          push(two)
        }
      }
      for target in geometry.captures(turn) {
        if target == enPassant
          || (self[target]?.side == turn.opposite && self[target]?.kind != .king)
        {
          push(target)
        }
      }
    case .king, .knight:
      for target in piece.kind == .king ? geometry.neighbors : geometry.jumps
      where self[target]?.side != turn && self[target]?.kind != .king {
        moves.append(Move(from: from, to: target))
      }
      guard piece.kind == .king, !rights.isEmpty else { return }
      for castle in rights where castle.side == turn {
        guard self[castle.transit] == nil, self[castle.destination] == nil,
          castle.extra.map({ self[$0] == nil }) ?? true, !isCheck,
          !attacked(castle.transit, by: turn.opposite)
        else { continue }
        moves.append(Move(from: from, to: castle.destination))
      }
    case .queen, .rook, .bishop:
      for ray in geometry.rays where piece.kind == .queen || ray.kind == piece.kind {
        for target in ray.squares {
          if let other = self[target] {
            if other.side != turn && other.kind != .king {
              moves.append(Move(from: from, to: target))
            }
            break
          }
          moves.append(Move(from: from, to: target))
        }
      }
    }
  }

  public var legalMoves: [Move] { pseudoLegalMoves.filter { legalChild($0) != nil } }
  public var hasLegalMove: Bool { pseudoLegalMoves.contains { legalChild($0) != nil } }

  /// Reuse the board created by the legality check in the offline proof tool.
  public func successors() -> [(Move, Position)] {
    pseudoLegalMoves.compactMap { move in legalChild(move).map { (move, $0) } }
  }

  public func applying(_ move: Move) throws -> Position {
    var candidates: [Move] = []
    appendCandidates(from: move.from, to: &candidates)
    guard candidates.contains(move), let next = legalChild(move) else {
      throw ChessError.illegalMove
    }
    return next
  }

  /// Accept only internally generated candidates. Check safety after all
  /// captures and rook displacement so discovered attacks are visible.
  private func legalChild(_ move: Move) -> Position? {
    let from = move.from
    let to = move.to
    guard let piece = self[from] else { return nil }
    var next = self
    next.board[from.index] = nil
    next.board[to.index] = Piece(side: turn, kind: move.promotion ?? piece.kind)
    next.enPassant = nil
    if piece.kind == .pawn {
      if to == enPassant {
        next.board[from.rank * 8 + to.file] = nil
      } else if abs(to.rank - from.rank) == 2 {
        next.enPassant = from.offset(0, turn.direction)
      }
    } else if piece.kind == .king {
      if turn == .white { next.whiteKing = to } else { next.blackKing = to }
      if abs(to.file - from.file) == 2, let castle = rights.first(where: { $0.destination == to }) {
        next.board[castle.transit.index] = self[castle.rook]
        next.board[castle.rook.index] = nil
      }
    }
    guard !next.isCheck else { return nil }
    if !rights.isEmpty && (piece.kind == .king || piece.kind == .rook || self[to]?.kind == .rook) {
      next.rights.removeAll { $0.king == from || $0.rook == from || $0.rook == to }
    }
    if piece.kind == .pawn || self[to] != nil {
      next.halfmove = 0
    } else if halfmove < Int.max {
      next.halfmove += 1
    }
    if turn == .black && fullmove < Int.max { next.fullmove += 1 }
    next.turn = turn.opposite
    return next
  }

  public func san(_ move: Move) throws -> String {
    let next = try applying(move)
    guard let piece = self[move.from] else { throw ChessError.illegalMove }
    let suffix = next.isCheckmate ? "#" : next.isCheck ? "+" : ""
    if piece.kind == .king && abs(move.from.file - move.to.file) == 2 {
      return (move.to.file == 6 ? "O-O" : "O-O-O") + suffix
    }
    let capture = self[move.to] != nil || (piece.kind == .pawn && move.to == enPassant)
    var notation = ""
    if piece.kind == .pawn {
      if capture { notation = move.from.fileLabel }
    } else {
      notation = piece.kind.symbol
      let rivals = legalMoves.filter {
        $0.from != move.from && $0.to == move.to && self[$0.from] == piece
      }
      if !rivals.isEmpty {
        let sameFile = rivals.contains { $0.from.file == move.from.file }
        let sameRank = rivals.contains { $0.from.rank == move.from.rank }
        if !sameFile || sameRank { notation += move.from.fileLabel }
        if sameFile { notation += String(move.from.rank + 1) }
      }
    }
    if capture { notation += "x" }
    notation += move.to.name
    if let promotion = move.promotion { notation += "=" + promotion.symbol }
    return notation + suffix
  }
}

/// A short line can retain exact snapshots for undo without reconstructing
/// castling rights, en passant state, or clocks from a move.
public struct Game: Sendable {
  public private(set) var position: Position
  private var history: [Position] = []
  public init(position: Position) { self.position = position }
  public mutating func play(_ move: Move) throws {
    let next = try position.applying(move)
    history.append(position)
    position = next
  }
  @discardableResult
  public mutating func undo() -> Bool {
    guard let prior = history.popLast() else { return false }
    position = prior
    return true
  }
}
