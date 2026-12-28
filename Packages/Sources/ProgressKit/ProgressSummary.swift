import Foundation

public struct ThemeStats: Identifiable, Sendable {
  public var id: String { theme }
  public let theme: String
  public fileprivate(set) var count = 0
  public fileprivate(set) var solved = 0
  public fileprivate(set) var clean = 0
  public var accuracy: Double { Double(clean) / Double(max(1, count)) }
}

public struct ProgressSummary: Sendable {
  public let solved: Int
  public let solvedToday: Int
  public let streak: Int
  public let bestStreak: Int
  public let accuracy: Double
  public let averageSeconds: Double
  public let byDay: [String: Int]
  public let themes: [ThemeStats]

  public init(_ attempts: [Attempt], now: Date = .now, timeZone: TimeZone = .current) {
    let events = Attempt.unique(attempts).values
    var days = [Int: Int]()
    var stats = [String: ThemeStats]()
    var clean = 0
    var solves = 0
    var mean = 0.0
    for event in events {
      var group = stats[event.theme] ?? ThemeStats(theme: event.theme)
      group.count += 1
      if event.solved {
        days[event.civilDay, default: 0] += 1
        solves += 1
        group.solved += 1
        mean += (event.seconds - mean) / Double(solves)
      }
      if event.isClean {
        clean += 1
        group.clean += 1
      }
      stats[event.theme] = group
    }
    let today = Attempt.civilDay(now, offset: timeZone.secondsFromGMT(for: now))
    // Only format dates once per active day, never for every attempt.
    var keys = [String: Int]()
    for (day, count) in days {
      let date = Date(timeIntervalSince1970: Double(day) * 86400)
      keys[Attempt.dayKey(date, timeZone: .gmt)] = count
    }
    byDay = keys
    solved = solves
    solvedToday = days[today] ?? 0
    themes = stats.values.sorted {
      $0.accuracy == $1.accuracy ? $0.theme < $1.theme : $0.accuracy > $1.accuracy
    }
    accuracy = Double(clean) / Double(max(1, events.count))
    averageSeconds = mean
    (streak, bestStreak) = Self.streaks(days.keys, today: today)
  }

  /// Compare civil dates on one fixed calendar. A DST fold or flight cannot split a day.
  private static func streaks(_ days: Dictionary<Int, Int>.Keys, today current: Int) -> (Int, Int) {
    var previous: Int?
    var run = 0
    var best = 0
    var active = 0
    for day in days.sorted() {
      run = previous == day - 1 ? run + 1 : 1
      best = max(best, run)
      if day == current || day == current - 1 { active = run }
      previous = day
    }
    return (active, best)
  }
}
