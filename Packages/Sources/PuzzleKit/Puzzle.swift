import ChessCore
import Foundation

public enum Theme: String, CaseIterable, Codable, Sendable {
  case mateIn1, mateIn2, mateIn3
  case fork, pin, skewer, discoveredAttack, backRankMate, doubleCheck, deflection

  public var requiredDistance: Int? {
    switch self {
    case .mateIn1: 1
    case .mateIn2: 2
    case .mateIn3: 3
    default: nil
    }
  }
}

public enum Difficulty: String, CaseIterable, Codable, Sendable {
  case easy, medium, hard
}

public struct PuzzleText: Codable, Hashable, Sendable {
  public let english: String
  public let russian: String

  public init(_ english: String, _ russian: String) {
    self.english = english
    self.russian = russian
  }
}

/// Every move here is a winning choice for the player. A leaf must be checkmate.
public struct Win: Codable, Hashable, Sendable {
  public let move: String
  public let defenses: [Defense]

  public init(move: String, defenses: [Defense]) {
    self.move = move
    self.defenses = defenses
  }
}

/// A study includes *all* legal defenses, including those that shorten the mate.
public struct Defense: Codable, Hashable, Sendable {
  public let move: String
  public let wins: [Win]

  public init(move: String, wins: [Win]) {
    self.move = move
    self.wins = wins
  }
}

public struct Puzzle: Identifiable, Hashable, Codable, Sendable {
  public let id: String
  public let fen: String
  public let side: Side
  public let difficulty: Difficulty
  public let theme: Theme
  public let mateIn: Int
  public let wins: [Win]
  public let source: String
  public let license: String
  private let clue: PuzzleText
  private let lesson: PuzzleText

  public init(
    id: String, fen: String, side: Side, difficulty: Difficulty, theme: Theme, mateIn: Int,
    wins: [Win], source: String, license: String, clue: PuzzleText, lesson: PuzzleText
  ) {
    self.id = id
    self.fen = fen
    self.side = side
    self.difficulty = difficulty
    self.theme = theme
    self.mateIn = mateIn
    self.wins = wins
    self.source = source
    self.license = license
    self.clue = clue
    self.lesson = lesson
  }

  /// The first choice at each node is the reference line shown in study mode.
  public var solution: [String] {
    var line = [String]()
    var next = wins.first
    while let choice = next {
      line.append(choice.move)
      guard let reply = choice.defenses.first else { break }
      line.append(reply.move)
      next = reply.wins.first
    }
    return line
  }

  public func hint(russian: Bool) -> String {
    russian ? clue.russian : clue.english
  }

  public func explanation(russian: Bool) -> String {
    russian ? lesson.russian : lesson.english
  }
}

public enum CatalogError: Error, Equatable {
  case missingResource
  case empty
  case duplicate(String)
  case invalidStudy(String)
  case invalidHistory
}

public enum PuzzleCatalog {
  public static func load() throws -> [Puzzle] {
    try Task.checkCancellation()
    guard let url = Bundle.module.url(forResource: "Studies", withExtension: "json") else {
      throw CatalogError.missingResource
    }
    return try decode(Data(contentsOf: url))
  }

  /// Lightweight input checks. Exhaustive proof verification runs on the host.
  public static func decode(_ data: Data) throws -> [Puzzle] {
    try Task.checkCancellation()
    let studies = try JSONDecoder().decode([Puzzle].self, from: data)
    guard !studies.isEmpty else { throw CatalogError.empty }
    var ids = Set<String>()
    var boards = Set<String>()
    for study in studies {
      try Task.checkCancellation()
      let position = try Position(fen: study.fen)
      let fields = [
        study.id, study.source, study.license, study.hint(russian: true),
        study.hint(russian: false), study.explanation(russian: true),
        study.explanation(russian: false),
      ]
      guard position.turn == study.side,
        (1...3).contains(study.mateIn),
        study.theme.requiredDistance.map({ $0 == study.mateIn }) ?? true,
        fields.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }),
        wellFormed(study.wins, depth: study.mateIn)
      else { throw CatalogError.invalidStudy(study.id) }
      // Ignore halfmove and move counters when comparing starting diagrams.
      let key = position.fen.split(separator: " ").prefix(4).joined(separator: " ")
      guard ids.insert(study.id).inserted, boards.insert(key).inserted else {
        throw CatalogError.duplicate(study.id)
      }
    }
    return studies
  }

  private static func wellFormed(_ wins: [Win], depth: Int) -> Bool {
    guard depth > 0, !wins.isEmpty else { return false }
    var moves = Set<String>()
    for win in wins {
      guard Move(uci: win.move) != nil, moves.insert(win.move).inserted else { return false }
      var replies = Set<String>()
      for defense in win.defenses {
        guard Move(uci: defense.move) != nil,
          replies.insert(defense.move).inserted,
          wellFormed(defense.wins, depth: depth - 1)
        else { return false }
      }
    }
    return true
  }
}
