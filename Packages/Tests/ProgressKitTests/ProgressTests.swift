import Foundation
import ProgressKit
import Testing

private let epoch = Date(timeIntervalSince1970: 1_767_225_600)  // 2026-01-01 UTC
private func run(
  _ id: String = "one", day: Double = 0, solved: Bool = true, mistakes: Int = 0,
  hints: Int = 0, seconds: Double = 10, zone: TimeZone = .gmt
) -> Attempt {
  Attempt(
    puzzleID: id, theme: "mate", date: epoch.addingTimeInterval(day * 86400),
    seconds: seconds, mistakes: mistakes, hints: hints, solved: solved, timeZone: zone)
}

@Test func emptyAndInvalidData() {
  let empty = ProgressSummary([])
  #expect(empty.solved == 0 && empty.accuracy == 0 && empty.themes.isEmpty && empty.streak == 0)
  #expect(AdaptiveTrainer([]).reviewIDs.isEmpty)
  #expect(AdaptiveTrainer([]).score(puzzleID: "one", theme: "mate", difficulty: .max).isFinite)
  let invalid = run("", mistakes: -1, hints: -2, seconds: .nan)
  #expect(!invalid.isValid && invalid.seconds == 0 && invalid.hints == 0 && invalid.mistakes == 0)
}

@Test func duplicatesMistakesAndSeparateAttempts() {
  let clean = run()
  let assisted = run(hints: 1, seconds: 30)
  let failed = run(solved: false, seconds: 60)
  let summary = ProgressSummary([clean, assisted, failed, clean], now: epoch, timeZone: .gmt)
  #expect(summary.accuracy == 1.0 / 3)
  #expect(summary.averageSeconds == 20)
  #expect(summary.solved == 2 && summary.solvedToday == 2)
  #expect(summary.themes.first?.count == 3 && summary.themes.first?.accuracy == summary.accuracy)
  #expect(summary.streak == 1)
}

@Test func midnightAndTravel() throws {
  let west = try #require(TimeZone(secondsFromGMT: -3600))
  let east = try #require(TimeZone(secondsFromGMT: 3600))
  let events = [run(day: -0.5), run(zone: west), run(zone: east)]
  let summary = ProgressSummary(events, now: epoch, timeZone: east)
  #expect(summary.byDay == ["2025-12-31": 2, "2026-01-01": 1])
  #expect(summary.streak == 2 && summary.solvedToday == 1)
  let tomorrow = ProgressSummary(events, now: epoch.addingTimeInterval(86400), timeZone: .gmt)
  #expect(tomorrow.streak == 2 && tomorrow.solvedToday == 0)
  let later = ProgressSummary(events, now: epoch.addingTimeInterval(172800), timeZone: .gmt)
  #expect(later.streak == 0 && later.bestStreak == 2)
}

@Test func springForwardDoesNotBreakStreak() throws {
  let zone = try #require(TimeZone(identifier: "America/New_York"))
  let first = try Date("2026-03-07T17:00:00Z", strategy: .iso8601)
  let second = first.addingTimeInterval(23 * 3600)
  let events = [first, second].map {
    Attempt(
      puzzleID: "one", theme: "mate", date: $0, seconds: 1, mistakes: 0, hints: 0, timeZone: zone)
  }
  #expect(ProgressSummary(events, now: second, timeZone: zone).streak == 2)
}

@Test func spacedReviewAndOrderIndependence() {
  let missed = run(day: -1, mistakes: 1)
  #expect(AdaptiveTrainer([missed], now: epoch).reviewIDs == ["one"])
  let clean = run()
  let fresh = AdaptiveTrainer([missed, clean], now: epoch)
  #expect(fresh.reviewIDs.isEmpty)
  #expect(
    fresh.score(puzzleID: "two", theme: "mate", difficulty: 1)
      > fresh.score(puzzleID: "one", theme: "mate", difficulty: 1))
  #expect(
    AdaptiveTrainer([clean, missed], now: epoch.addingTimeInterval(86400)).reviewIDs == ["one"])
  let afterTwo = [missed, clean, run(day: 1)]
  #expect(AdaptiveTrainer(afterTwo, now: epoch.addingTimeInterval(3 * 86400)).reviewIDs.isEmpty)
  #expect(
    AdaptiveTrainer(afterTwo + [run(day: 2, hints: 1)], now: epoch.addingTimeInterval(2 * 86400))
      .reviewIDs == ["one"])
  let due = AdaptiveTrainer(afterTwo.reversed(), now: epoch.addingTimeInterval(4 * 86400))
  #expect(due.reviewIDs == ["one"])
  #expect(
    due.score(puzzleID: "one", theme: "mate", difficulty: 3)
      > due.score(puzzleID: "two", theme: "mate", difficulty: 1))
  let done = afterTwo + [run(day: 4), run(day: 11), run(day: 25)]
  #expect(AdaptiveTrainer(done, now: epoch.addingTimeInterval(80 * 86400)).reviewIDs.isEmpty)
}

@Test func skillTracksPerformanceByTheme() {
  let failed = AdaptiveTrainer((1...5).map { run(String($0), mistakes: 3, seconds: 90) })
  let expert = AdaptiveTrainer((1...5).map { run(String($0), seconds: 1) })
  for (trainer, preferred, other) in [(failed, 1, 3), (expert, 3, 1)] {
    #expect(
      trainer.score(puzzleID: "new", theme: "mate", difficulty: preferred)
        > trainer.score(puzzleID: "new", theme: "mate", difficulty: other))
    #expect(
      trainer.score(puzzleID: "new", theme: "fork", difficulty: 2)
        > trainer.score(puzzleID: "new", theme: "fork", difficulty: 3))
  }
}
