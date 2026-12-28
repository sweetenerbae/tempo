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

  init(preview: Bool = false) {
    isolated = Self.testing || preview
    let suite = "studio.tempo.tactics.fixture"
    let store = isolated ? UserDefaults(suiteName: suite) ?? .standard : .standard
    if isolated && ProcessInfo.processInfo.arguments.contains("-reset") {
      store.removePersistentDomain(forName: suite)
    }
    defaults = store
    log = TrainingLog(inMemory: isolated)
    language =
      store.string(forKey: "language")
      ?? (isolated
        ? "en" : (Locale.preferredLanguages.first?.hasPrefix("ru") == true ? "ru" : "en"))
    goal = max(1, store.object(forKey: "goal") as? Int ?? 3)
    bookmark = store.data(forKey: "resume").flatMap {
      try? JSONDecoder().decode(Bookmark.self, from: $0)
    }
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
      await flush()
      phase = log.isReady ? .ready : .error
      #if DEBUG
        if Self.testing && ProcessInfo.processInfo.arguments.contains("-russian") {
          language = "ru"
        }
        if Self.testing && ProcessInfo.processInfo.arguments.contains("-daily") {
          pendingURL = true
        }
      #endif
      if let run = bookmark,
        !loaded.contains(where: { $0.id == run.id })
          || log.attempts.contains(where: { $0.id == run.run })
      {
        save(nil)
      }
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
    let ids = AdaptiveTrainer(attempts, now: clock).reviewIDs
    let lookup = Dictionary(uniqueKeysWithValues: puzzles.map { ($0.id, $0) })
    return ids.compactMap { lookup[$0] }
  }

  func next(in choices: [Puzzle], excluding: String? = nil) -> Puzzle? {
    let trainer = AdaptiveTrainer(attempts, now: clock)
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
    if practice?.puzzle.id == daily.id { return }
    open(daily)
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

  func advance(after run: Practice) {
    let options = pool.isEmpty ? puzzles : pool
    if let puzzle = next(in: options, excluding: run.puzzle.id) {
      startSet(options, first: puzzle, timed: run.bookmark.timed)
    }
  }

  func open(_ puzzle: Puzzle, timed: Bool = false) {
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
        save: { [weak self] value in
          guard self?.practice?.id == data.run else { return }
          self?.save(value)
        }, finish: { [weak self] in self?.record($0) })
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
      await log.record(event)
      if log.attempts.contains(where: { $0.id == event.id }) {
        queue.removeAll { $0.id == event.id }
      }
    }
  }

  func clear() async {
    save(nil)
    if demo {
      examples.removeAll()
    } else {
      queue = []
      await log.clear()
    }
  }

  func setDemo(_ value: Bool) {
    demo = value
    examples = []
    bookmark =
      value
      ? nil
      : defaults.data(forKey: "resume").flatMap {
        try? JSONDecoder().decode(Bookmark.self, from: $0)
      }
    guard value, !puzzles.isEmpty else { return }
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
