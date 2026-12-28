import ChessCore
import PuzzleKit

struct Invalid: Error, CustomStringConvertible {
  let description: String
  init(_ reason: String) { description = reason }
}

extension Win {
  /// Count player moves against the defense that delays mate the longest.
  var distance: Int {
    1 + (defenses.compactMap { $0.wins.first?.distance }.max() ?? 0)
  }
}

/// Host-only AND/OR proof. The attacker needs one move, but keep *all* winners
/// within the budget. A single refuting defense discards a candidate immediately.
func prove(_ start: Position, depth: Int) -> [Win] {
  var wins = [Win]()
  for (move, child) in start.successors() {
    if depth == 1 {
      if child.isCheck && !child.hasLegalMove {
        wins.append(Win(move: move.uci, defenses: []))
      }
      continue
    }
    let responses = child.successors()
    if responses.isEmpty && !child.isCheck { continue }  // stalemate
    var replies = [Defense]()
    for (defense, position) in responses {
      let continuations = prove(position, depth: depth - 1)
      if continuations.isEmpty { break }
      replies.append(Defense(move: defense.uci, wins: continuations))
    }
    guard replies.count == responses.count else { continue }
    replies.sort { lhs, rhs in
      let a = lhs.wins.first?.distance ?? 0
      let b = rhs.wins.first?.distance ?? 0
      return a == b ? lhs.move < rhs.move : a > b
    }
    wins.append(Win(move: move.uci, defenses: replies))
  }
  return wins.sorted {
    $0.distance == $1.distance ? $0.move < $1.move : $0.distance < $1.distance
  }
}

func checkedTree(fen: String, goal: Int, preferred: String?) throws -> [Win] {
  guard (1...3).contains(goal) else { throw Invalid("Goal must be 1...3") }
  var wins = prove(try Position(fen: fen), depth: goal)
  guard let first = wins.first else { throw Invalid("No forced mate in \(goal)") }
  guard first.distance == goal else { throw Invalid("Shorter mate via \(first.move)") }
  if let preferred {
    guard let index = wins.firstIndex(where: { $0.move == preferred }) else {
      throw Invalid("Expected \(preferred), found \(wins.map { $0.move })")
    }
    wins.insert(wins.remove(at: index), at: 0)
  }
  return wins
}

func verify(_ studies: [Puzzle]) throws {
  for study in studies {
    let expected = try checkedTree(
      fen: study.fen, goal: study.mateIn, preferred: study.wins.first?.move)
    guard study.wins == expected else {
      throw Invalid("\(study.id) has an illegal, missing or unordered proof branch")
    }
  }
  print("Verified \(studies.count) studies and every legal defense.")
}
