import Foundation

public struct AdaptiveTrainer: Sendable {
  private struct Observations: Sendable {
    var count = 0
    var clean = 0
    var cost = 0.0

    mutating func add(_ event: Attempt) {
      count += 1
      if event.isClean { clean += 1 }
      cost +=
        0.15 * min(event.seconds / 90, 1)
        + 0.20 * min(Double(event.mistakes) / 3, 1)
        + 0.15 * min(Double(event.hints) / 2, 1)
    }

    var skill: Double {
      max(0, (Double(clean) + 1) / Double(count + 2) - cost / Double(max(count, 1)))
    }
  }

  private struct Review: Sendable {
    var last: Date
    var step = 0
    var due: Date?

    mutating func update(_ event: Attempt) {
      last = event.date
      if !event.isClean {
        step = 0
        due = last
      } else if let due, last >= due {
        let intervals = [1, 3, 7, 14]
        self.due =
          step < intervals.count ? last.addingTimeInterval(Double(intervals[step]) * 86400) : nil
        step += 1
      }
    }
  }

  private let now: Date
  private var themes = [String: Observations]()
  private var reviews = [String: Review]()
  public private(set) var reviewIDs = [String]()

  public init(_ attempts: [Attempt], now: Date = .now) {
    self.now = now
    for event in Attempt.unique(attempts).values.sorted(by: Attempt.newestFirst).reversed() {
      themes[event.theme, default: Observations()].add(event)
      reviews[event.puzzleID, default: Review(last: event.date)].update(event)
    }
    reviewIDs = reviews.compactMap { id, review -> (String, Date)? in
      guard let due = review.due, due <= now else { return nil }
      return (id, due)
    }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 < $1.1 }.map(\.0)
  }

  /// Larger values are preferred. Difficulty is 1 (easy) through 3 (hard).
  public func score(puzzleID: String, theme: String, difficulty: Int) -> Double {
    let observation = themes[theme] ?? Observations()
    let skill = observation.skill
    let fit = 1 - abs(Double(min(3, max(1, difficulty))) - (1 + 2 * skill)) / 2
    let practice = 0.4 * (1 - skill) + 0.2 / Double(observation.count + 1)
    guard let review = reviews[puzzleID] else { return fit + practice + 1 }
    let age = max(0, now.timeIntervalSince(review.last) / 86400)
    let recency = min(1, age / 14)
    guard let due = review.due else { return fit + practice + recency }
    let overdue = now.timeIntervalSince(due) / 86400
    return fit + practice + recency + (overdue >= 0 ? 3 + min(1, overdue / 14) : -2)
  }
}
