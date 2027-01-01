import ChessCore
import Foundation
import ProgressKit
import PuzzleKit
import Testing

@MainActor
struct TrainingTests {
  private final class Clock { var now = 0.0 }

  @Test(arguments: ["hint", "retry", "move", "pause", "tick"])
  func timeoutWinsAtTheDeadline(_ action: String) throws {
    let study = try #require(PuzzleCatalog.load().first)
    let clock = Clock()
    var results: [Attempt] = []
    var saved: Bookmark?
    let run = try Practice(
      study, restoring: Bookmark(id: study.id, timed: true), uptime: { clock.now },
      save: { _, value in saved = value }, finish: { _, attempt in results.append(attempt) })
    run.resume()
    clock.now = 12
    run.pause()
    clock.now = 612
    run.resume()
    clock.now = 659.75
    #expect(run.remaining == 1)
    let move = try #require(run.session.hint)
    run.tap(move.from)
    clock.now = 660
    switch action {
    case "hint": run.hint()
    case "retry": run.retry()
    case "move": run.play(move)
    case "pause": run.pause()
    default: run.checkTime()
    }
    #expect(run.expired && saved == nil)
    #expect(run.selection == nil && run.notation.isEmpty)
    clock.now += 3
    run.resume()
    run.checkTime()
    run.play(move)
    #expect(results.count == 1)
    let attempt = try #require(results.first)
    #expect(!attempt.solved && attempt.hints == 0 && attempt.seconds == 60)
  }

  @Test func corruptOrCompletedBookmarkCannotResume() throws {
    let study = try #require(PuzzleCatalog.load().first)
    for saved in [
      Bookmark(id: study.id, path: study.solution), Bookmark(id: study.id, seconds: -2),
      Bookmark(id: study.id, hints: .max), Bookmark(id: "unknown"),
    ] {
      #expect(throws: CatalogError.invalidHistory) { try saved.restoredSession(for: study) }
    }
    let old = Bookmark(id: study.id, seconds: 1e100, timed: true, selected: "g8")
    let run = try Practice(study, restoring: old, save: { _, _ in }, finish: { _, _ in })
    run.resume()
    #expect(run.selection == nil && run.expired && run.remaining == 0)
  }

  @Test func assistedSolveGoesStraightToReview() async throws {
    let model = Trainer.preview
    await model.clear()
    model.openDaily()
    let run = try #require(model.practice)
    run.hint()
    run.retry()
    run.play(try #require(run.session.hint))
    #expect(model.reviews.map(\.id) == [run.puzzle.id])
    #expect(model.summary.solved == 1 && model.summary.accuracy == 0)
    model.openDaily()
    let again = try #require(model.practice)
    #expect(again.id != run.id)
    again.play(try #require(again.session.hint))
    #expect(model.reviews.isEmpty)
  }

  @Test func oldPracticeCannotChangeReopenedLine() throws {
    let model = Trainer.preview
    let puzzle = try #require(model.puzzles.first { $0.mateIn == 2 })
    model.open(puzzle)
    let first = try #require(model.practice)
    first.play(try #require(first.session.hint))
    let reply = try #require(first.session.hint)
    first.tap(reply.from)
    first.pause()
    model.practice = nil
    model.resume()
    let second = try #require(model.practice)
    #expect(second.id == first.id && second !== first)
    #expect(second.session.position == first.session.position)
    #expect(second.selection == reply.from)
    let count = model.attempts.count
    first.retry()
    first.play(try #require(first.session.hint))
    first.play(reply)
    #expect(model.bookmark?.selected == reply.from.name && model.attempts.count == count)
    second.play(reply)
    #expect(model.attempts.count == count + 1 && model.bookmark == nil)
  }

  @Test func demoDoesNotReplaceRealBookmarkOrRecordLateSolves() async throws {
    let suite = "tempo.tests.\(UUID())"
    let store = try #require(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let model = Trainer(testDefaults: store)
    await model.start()
    model.openDaily()
    let original = try #require(model.practice)
    original.hint()
    model.setDemo(true)
    model.openDaily()
    let demo = try #require(model.practice)
    let move = try #require(demo.session.hint)
    model.setDemo(false)
    demo.play(move)
    await model.refresh()
    #expect(model.attempts.isEmpty && model.bookmark?.run == original.id)
    #expect(model.bookmark?.hints == 1)
    #expect(store.data(forKey: "pending") == nil)
  }

  @Test func expiredRetryKeepsFilterAndCreatesANewAttempt() async throws {
    let suite = "tempo.tests.\(UUID())"
    let store = try #require(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let study = try #require(PuzzleCatalog.load().first)
    let saved = Bookmark(id: study.id, seconds: 60, timed: true)
    store.set(try JSONEncoder().encode(saved), forKey: "resume")
    let model = Trainer(testDefaults: store)
    await model.start()
    model.startSet([study], first: study, timed: true)
    let expired = try #require(model.practice)
    #expect(expired.expired && expired.id == saved.run)
    model.repeatTimed(expired)
    let retry = try #require(model.practice)
    #expect(retry.id != saved.run && retry.remaining > 0)
    retry.play(try #require(retry.session.hint))
    model.advance(after: retry)
    #expect(model.practice?.puzzle.id == study.id)
    #expect(model.practice?.id != retry.id)
    await model.refresh()
    #expect(model.summary.solved == 1 && model.attempts.count == 2)
  }

  @Test func dailyLinkRestoresTimedSelectionWithoutRecordingAMiss() async throws {
    let suite = "tempo.tests.\(UUID())"
    let store = try #require(UserDefaults(suiteName: suite))
    defer { store.removePersistentDomain(forName: suite) }
    let study = try #require(PuzzleCatalog.load().first)
    let saved = Bookmark(id: study.id, hints: 1, seconds: 20, timed: true, selected: "e1")
    store.set(try JSONEncoder().encode(saved), forKey: "resume")
    store.set(-1, forKey: "goal")
    store.set("obsolete", forKey: "language")
    let model = Trainer(testDefaults: store)
    model.openDaily()
    await model.start()
    let current = try #require(model.practice)
    #expect(current.id == saved.run && current.selection?.name == "e1")
    #expect(current.bookmark.timed && current.remaining <= 40)
    model.openDaily()
    #expect(model.practice === current)
    #expect(model.language == "en" && model.goal == 1)
    #expect(model.attempts.isEmpty && store.data(forKey: "pending") == nil)
  }
}
