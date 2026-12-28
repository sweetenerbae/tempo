import Foundation
import ProgressKit
import XCTest

final class ProgressBenchmark: XCTestCase {
  func testRebuildOneYearOfDailyTraining() throws {
    try XCTSkipUnless(ProcessInfo.processInfo.environment["TEMPO_BENCHMARKS"] == "1")
    let reference = Date(timeIntervalSince1970: 1_767_225_600)
    var events = [Attempt]()
    for index in 0..<3650 {
      let time = -Double(index / 10) * 86400 + Double(index % 10)
      let event = Attempt(
        puzzleID: String(index % 100), theme: String(index % 10),
        date: reference.addingTimeInterval(time),
        seconds: Double(index % 75), mistakes: index % 4 == 0 ? 1 : 0, hints: 0, timeZone: .gmt)
      events.append(event)
    }
    measure {
      let summary = ProgressSummary(events, now: reference, timeZone: .gmt)
      let selector = AdaptiveTrainer(events, now: reference.addingTimeInterval(10))
      XCTAssertEqual(summary.bestStreak, 365)
      XCTAssertEqual(selector.reviewIDs.count, 25)
    }
  }
}
