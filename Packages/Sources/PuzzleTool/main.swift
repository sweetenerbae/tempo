import ChessCore
import Foundation
import PuzzleKit

func compile(_ row: Substring) throws -> Puzzle {
  let fields = row.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
  guard fields.count == 11, let side = Side(rawValue: fields[2]), let depth = Int(fields[3]),
    let difficulty = Difficulty(rawValue: fields[4]), let theme = Theme(rawValue: fields[5])
  else { throw Invalid("Expected 11 fields with valid metadata") }
  let position = try Position(fen: fields[1])
  guard position.turn == side else { throw Invalid("Side differs from FEN") }
  let wins = try checkedTree(
    fen: position.fen, goal: depth, preferred: fields[6] == "-" ? nil : fields[6])
  return Puzzle(
    id: fields[0], fen: position.fen, side: side, difficulty: difficulty, theme: theme,
    mateIn: depth,
    wins: wins, source: "Tempo original", license: "LicenseRef-Tempo-Original",
    clue: PuzzleText(fields[7], fields[8]), lesson: PuzzleText(fields[9], fields[10])
  )
}

func importStudies(_ input: String, _ output: String) throws {
  let source = try String(contentsOfFile: input, encoding: .utf8)
  var studies = [Puzzle]()
  var errors = [String]()
  for (index, row) in source.split(whereSeparator: { $0.isNewline }).enumerated()
  where !row.hasPrefix("#") {
    do {
      let study = try compile(row)
      studies.append(study)
      print(study.id, study.solution.joined(separator: " "), "choices", study.wins.count)
    } catch {
      errors.append("Row \(index + 1) \(row.prefix(9)) — \(error)")
    }
  }
  guard errors.isEmpty else { throw Invalid(errors.joined(separator: "\n")) }
  let encoder = JSONEncoder()
  encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
  let data = try encoder.encode(studies)
  _ = try PuzzleCatalog.decode(data)
  try data.write(to: URL(fileURLWithPath: output), options: .atomic)
  print("Compiled \(studies.count) studies.")
}

let arguments = Array(CommandLine.arguments.dropFirst())
do {
  switch (arguments.first, arguments.count) {
  case ("import", 3):
    try importStudies(arguments[1], arguments[2])
  case ("verify", 1):
    try verify(PuzzleCatalog.load())
  case ("verify", 2):
    let data = try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
    try verify(PuzzleCatalog.decode(data))
  default:
    throw Invalid("Usage: PuzzleTool import input.tsv output.json | verify [studies.json]")
  }
} catch {
  FileHandle.standardError.write(Data("PuzzleTool: \(error)\n".utf8))
  exit(1)
}
