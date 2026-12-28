import Foundation

/// A run, including any mistakes and hints gathered before it ended.
public struct Attempt: Codable, Hashable, Identifiable, Sendable {
  public let id: UUID
  public let puzzleID: String
  public let theme: String
  public let date: Date
  public let seconds: Double
  public let mistakes: Int
  public let hints: Int
  public let solved: Bool
  private let offset: Int

  public init(
    id: UUID = UUID(), puzzleID: String, theme: String, date: Date = .now,
    seconds: Double, mistakes: Int, hints: Int, solved: Bool = true, timeZone: TimeZone = .current
  ) {
    self.id = id
    self.puzzleID = puzzleID
    self.theme = theme
    self.date = date
    self.seconds = seconds.isFinite ? max(0, seconds) : 0
    self.mistakes = max(0, mistakes)
    self.hints = max(0, hints)
    self.solved = solved
    offset = timeZone.secondsFromGMT(for: date)
  }

  public var isClean: Bool { solved && hints == 0 && mistakes == 0 }
  public var timeZone: TimeZone { TimeZone(secondsFromGMT: offset) ?? .gmt }
  public var day: String { Self.dayKey(date, timeZone: timeZone) }

  /// Shift by the recorded offset, then count whole civil days from the UTC epoch.
  /// Floor is important for negative offsets near the epoch.
  var civilDay: Int { Self.civilDay(date, offset: offset) }

  static func civilDay(_ date: Date, offset: Int) -> Int {
    let local = date.timeIntervalSince1970 + Double(offset)
    return Int(exactly: (local / 86400).rounded(.down)) ?? 0
  }

  public static func dayKey(_ date: Date, timeZone: TimeZone = .current) -> String {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = timeZone
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
  }

  /// Keep persisted records bounded and safe to decode on constrained devices.
  public var isValid: Bool {
    (1...128).contains(puzzleID.utf8.count) && (1...128).contains(theme.utf8.count)
      && (-64800...64800).contains(offset) && seconds.isFinite && seconds >= 0
      && hints >= 0 && mistakes >= 0 && (0...253_402_300_799).contains(date.timeIntervalSince1970)
  }

  /// Maximum under a total order. Only used when one ID carries inconsistent payloads.
  public func merged(with other: Attempt) -> Attempt {
    if date != other.date { return date > other.date ? self : other }
    if solved != other.solved { return solved ? self : other }
    if mistakes != other.mistakes { return mistakes > other.mistakes ? self : other }
    if hints != other.hints { return hints > other.hints ? self : other }
    if seconds != other.seconds { return seconds > other.seconds ? self : other }
    if offset != other.offset { return offset > other.offset ? self : other }
    if puzzleID != other.puzzleID { return puzzleID > other.puzzleID ? self : other }
    return theme > other.theme ? self : other
  }

  public static func newestFirst(_ lhs: Attempt, _ rhs: Attempt) -> Bool {
    lhs.date == rhs.date ? lhs.id.uuidString > rhs.id.uuidString : lhs.date > rhs.date
  }

  static func unique(_ attempts: [Attempt]) -> [UUID: Attempt] {
    Dictionary(attempts.lazy.filter(\.isValid).map { ($0.id, $0) }) { $0.merged(with: $1) }
  }
}
