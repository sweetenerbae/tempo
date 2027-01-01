import Foundation
import OSLog
import ProgressKit
import PuzzleKit
import SwiftUI
import SyncKit
import WidgetKit

private actor Library {
  func load() throws -> [Puzzle] { try PuzzleCatalog.load() }
}

private actor SnapshotWriter {
  private var lastRevision = 0
  func update(_ snapshot: WidgetSnapshot, revision: Int) {
    guard revision > lastRevision else { return }
    do {
      try snapshot.write()
      lastRevision = revision
      WidgetCenter.shared.reloadTimelines(ofKind: "TempoPractice")
    } catch {
      Logger(subsystem: "Tempo", category: "Widgets").error("Snapshot update failed")
    }
  }
}

@Observable @MainActor
final class Trainer {
  enum Phase { case loading, ready, error }
  private let log: TrainingLog
  private let snapshots = SnapshotWriter()
  @ObservationIgnored private var revision = 0
  let defaults: UserDefaults
  private let isolated: Bool
  private(set) var puzzles = [Puzzle]()
  private(set) var phase: Phase = .loading
  private(set) var bookmark: Bookmark?
  private var examples = [Attempt]()
  private var clock = Date()
  private var pendingURL = false
  var practice: Practice?
  var demo = false
  var language: String { didSet { defaults.set(language, forKey: "language") } }
  var goal: Int { didSet { defaults.set(goal, forKey: "goal") } }
  var error: Bool { !demo && log.error != nil }
  var attempts: [Attempt] { demo ? examples : log.attempts }
  var summary: ProgressSummary { ProgressSummary(attempts, now: clock) }
  var russian: Bool { language == "ru" }
  static var testing: Bool { ProcessInfo.processInfo.arguments.contains("-uitest") }

  init(preview: Bool = false, testDefaults: UserDefaults? = nil) {
    isolated = Self.testing || preview || testDefaults != nil
    let suite = "studio.tempo.tactics.fixture"
    let store = testDefaults ?? (isolated ? UserDefaults(suiteName: suite) ?? .standard : .standard)
    if Self.testing && ProcessInfo.processInfo.arguments.contains("-reset") {
      store.removePersistentDomain(forName: suite)
    }
    defaults = store
    log = TrainingLog(inMemory: isolated)
    let preferred =
      !isolated && Locale.preferredLanguages.first?.hasPrefix("ru") == true ? "ru" : "en"
    let saved = store.string(forKey: "language") ?? preferred
    language = ["en", "ru"].contains(saved) ? saved : preferred
    goal = min(20, max(1, store.object(forKey: "goal") as? Int ?? 3))
  }

  private func restoreBookmark() {
    guard !demo else { return }
    guard let data = defaults.data(forKey: "resume"),
      let saved = try? JSONDecoder().decode(Bookmark.self, from: data),
      let puzzle = puzzles.first(where: { $0.id == saved.id }),
      !log.attempts.contains(where: { $0.id == saved.run }),
      !queue.contains(where: { $0.id == saved.run }),
      (try? saved.restoredSession(for: puzzle)) != nil
    else {
      save(nil)
      return
    }
    bookmark = saved
  }

  func text(_ key: String, table: String = "Localizable") -> String {
    localizedCopy(key, language, table: table)
  }

  func start() async {
    phase = .loading
    do {
      let loaded = try await Library().load()
      try Task.checkCancellation()
      await log.start()
      puzzles = loaded
      if log.isReady { restoreBookmark() }
      await flush()
      try Task.checkCancellation()
      clock = .now
      phase = log.isReady ? .ready : .error
      #if DEBUG
        if Self.testing && ProcessInfo.processInfo.arguments.contains("-russian") {
          language = "ru"
        }
        if Self.testing && ProcessInfo.processInfo.arguments.contains("-daily") {
          pendingURL = true
        }
      #endif
      if pendingURL { openDaily() }
    } catch is CancellationError {
      return
    } catch {
      phase = .error
    }
  }

  var daily: Puzzle? {
    guard !puzzles.isEmpty else { return nil }
    #if DEBUG
      if Self.testing && ProcessInfo.processInfo.arguments.contains("-black") {
        return puzzles.first(where: { $0.side == .black })
      }
    #endif
    if demo || isolated { return puzzles.first }
    let ordinal = Calendar(identifier: .gregorian).ordinality(of: .day, in: .era, for: clock) ?? 0
    return puzzles[ordinal % puzzles.count]
  }

  func refresh() async {
    clock = .now
    guard phase == .ready else { return }
    await log.start()
    await flush()
    updateWidget()
  }

  func updateWidget() {
    guard !isolated, !demo, phase == .ready else { return }
    let totals = summary
    let snapshot = WidgetSnapshot(
      streak: totals.streak, today: totals.solvedToday, goal: goal,
      solved: totals.solved, language: language)
    revision += 1
    let current = revision
    Task { await snapshots.update(snapshot, revision: current) }
  }

  var reviews: [Puzzle] {
    let ids = AdaptiveTrainer(attempts, now: max(clock, .now)).reviewIDs
    let lookup = Dictionary(uniqueKeysWithValues: puzzles.map { ($0.id, $0) })
    return ids.compactMap { lookup[$0] }
  }

  func next(in choices: [Puzzle], excluding: String? = nil) -> Puzzle? {
    let trainer = AdaptiveTrainer(attempts, now: max(clock, .now))
    func score(_ p: Puzzle) -> Double {
      trainer.score(
        puzzleID: p.id, theme: p.theme.rawValue,
        difficulty: p.difficulty == .easy ? 1 : (p.difficulty == .medium ? 2 : 3))
    }
    return choices.filter { $0.id != excluding }.max { score($0) < score($1) } ?? choices.first
  }

  func openDaily() {
    guard let daily, phase == .ready else {
      pendingURL = true
      return
    }
    pendingURL = false
    if let practice, practice.puzzle.id == daily.id, !practice.finished { return }
    open(daily, timed: bookmark?.id == daily.id && bookmark?.timed == true)
  }

  func resume() {
    if let bookmark, let p = puzzles.first(where: { $0.id == bookmark.id }) {
      open(p, timed: bookmark.timed)
    } else if let p = next(in: puzzles) {
      open(p)
    }
  }

  private var pool = [Puzzle]()

  func startSet(_ puzzles: [Puzzle], first: Puzzle, timed: Bool) {
    open(first, timed: timed)
    pool = puzzles
  }

  func repeatTimed(_ run: Practice) {
    guard practice === run, run.expired else { return }
    startSet(pool, first: run.puzzle, timed: true)
  }

  func advance(after run: Practice) {
    guard practice === run, run.finished else { return }
    let options = pool.isEmpty ? puzzles : pool
    if let puzzle = next(in: options, excluding: run.puzzle.id) {
      startSet(options, first: puzzle, timed: run.bookmark.timed)
    }
  }

  func open(_ puzzle: Puzzle, timed: Bool = false) {
    practice?.pause()
    pool = []
    let fresh = Bookmark(id: puzzle.id, timed: timed)
    var run = fresh
    if let old = bookmark {
      if old.id == puzzle.id && old.timed == timed {
        run = old
      } else if old.mistakes > 0 || !old.path.isEmpty || old.hints > 0,
        let previous = puzzles.first(where: { $0.id == old.id })
      {
        record(
          Attempt(
            id: old.run, puzzleID: previous.id, theme: previous.theme.rawValue,
            seconds: old.seconds, mistakes: old.mistakes, hints: old.hints, solved: false))
      }
    }
    func make(_ data: Bookmark) throws -> Practice {
      try Practice(
        puzzle, restoring: data,
        save: { [weak self] source, value in
          guard self?.practice === source else { return }
          self?.save(value)
        },
        finish: { [weak self] source, event in
          guard self?.practice === source else { return }
          self?.record(event)
        })
    }
    do {
      practice = try (try? make(run)) ?? make(fresh)
      practice?.resume()
    } catch { phase = .error }
  }

  private func save(_ value: Bookmark?) {
    bookmark = value
    if !demo { defaults.set(value.flatMap { try? JSONEncoder().encode($0) }, forKey: "resume") }
  }

  // A small write-ahead queue bridges termination between a tap and the actor's durable save.
  private var queue: [Attempt] {
    get {
      defaults.data(forKey: "pending").flatMap {
        try? JSONDecoder().decode([Attempt].self, from: $0)
      } ?? []
    }
    set { defaults.set(try? JSONEncoder().encode(newValue), forKey: "pending") }
  }

  private func record(_ event: Attempt) {
    clock = .now
    if demo {
      examples.insert(event, at: 0)
      return
    }
    queue.append(event)
    Task { await flush() }
  }

  private func flush() async {
    for event in queue {
      guard queue.contains(where: { $0.id == event.id }) else { continue }
      if await log.record(event) {
        queue.removeAll { $0.id == event.id }
      } else {
        break
      }
    }
  }

  func clear() async {
    if demo {
      practice = nil
      save(nil)
      examples.removeAll()
    } else {
      let activeID = bookmark?.run
      let staged = Set(queue.map(\.id))
      if await log.clear(including: staged) {
        queue.removeAll { staged.contains($0.id) }
        if !demo && bookmark?.run == activeID {
          practice = nil
          save(nil)
        }
      }
    }
  }

  func setDemo(_ value: Bool) {
    guard value != demo else { return }
    practice?.pause()
    practice = nil
    pool = []
    demo = value
    examples = []
    clock = .now
    bookmark = nil
    if !value {
      restoreBookmark()
      updateWidget()
      return
    }
    guard !puzzles.isEmpty else { return }
    for i in 0..<90 where i < 16 || i % 7 != 0 {
      let p = puzzles[(i * 13 + 1) % puzzles.count]
      let days = i == 0 ? 0 : (i + 1) / 2
      let date = Calendar.current.date(byAdding: .day, value: -days, to: clock) ?? clock
      examples.append(
        Attempt(
          puzzleID: p.id, theme: p.theme.rawValue, date: date.addingTimeInterval(-Double(i)),
          seconds: Double(9 + i % 31), mistakes: i % 5 == 0 ? 1 : 0, hints: i % 11 == 0 ? 1 : 0))
    }
  }

  #if DEBUG
    static var failedPreview: Trainer {
      let model = Trainer(preview: true)
      model.phase = .error
      return model
    }
  #endif

  static var preview: Trainer {
    let model = Trainer(preview: true)
    model.puzzles = (try? PuzzleCatalog.load()) ?? []
    model.phase = .ready
    model.setDemo(true)
    return model
  }
}
