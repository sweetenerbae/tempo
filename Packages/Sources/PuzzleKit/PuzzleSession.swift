import ChessCore

public enum MoveResult: Equatable, Sendable {
  case illegal
  case incorrect
  case correct(reply: Move)
  case solved
}

public struct PuzzleSession: Sendable {
  public let puzzle: Puzzle
  public private(set) var position: Position
  public private(set) var history: [String] = []
  public private(set) var solved = false
  private let initial: Position
  private var choices: [Win]

  public init(puzzle: Puzzle, history: [String] = []) throws {
    let initial = try Position(fen: puzzle.fen)
    guard initial.turn == puzzle.side, !puzzle.wins.isEmpty else {
      throw CatalogError.invalidStudy(puzzle.id)
    }
    self.puzzle = puzzle
    self.initial = initial
    position = initial
    choices = puzzle.wins
    for uci in history {
      guard let move = Move(uci: uci) else { throw CatalogError.invalidHistory }
      switch play(move) {
      case .illegal, .incorrect: throw CatalogError.invalidHistory
      case .correct, .solved: break
      }
    }
  }

  public var hint: Move? {
    choices.first.flatMap { Move(uci: $0.move) }
  }

  /// Choose a deterministic defense so only accepted player moves need to be persisted.
  /// Both half moves commit together. Broken proof data cannot partially advance the board.
  public mutating func play(_ move: Move) -> MoveResult {
    guard !solved, let after = try? position.applying(move) else { return .illegal }
    if after.isCheckmate {
      position = after
      history.append(move.uci)
      choices = []
      solved = true
      return .solved
    }
    guard let choice = choices.first(where: { $0.move == move.uci }) else { return .incorrect }
    guard let defense = choice.defenses.first, !defense.wins.isEmpty,
      let reply = Move(uci: defense.move), let next = try? after.applying(reply)
    else { return .illegal }
    position = next
    history.append(move.uci)
    choices = defense.wins
    return .correct(reply: reply)
  }

  public mutating func retry() {
    position = initial
    choices = puzzle.wins
    history.removeAll()
    solved = false
  }
}
