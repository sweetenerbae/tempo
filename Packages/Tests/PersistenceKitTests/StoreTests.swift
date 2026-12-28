import Foundation
import PersistenceKit
import ProgressKit
import Testing

private func event(_ id: UUID = UUID(), mistakes: Int = 0) -> Attempt {
  Attempt(
    id: id, puzzleID: "one", theme: "mate", date: Date(timeIntervalSince1970: 1_800_000_000),
    seconds: 10, mistakes: mistakes, hints: 0)
}

@Test func persistentQueueAndIdentity() async throws {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
  defer { try? FileManager.default.removeItem(at: directory) }
  let url = directory.appendingPathComponent("Attempts.store")
  let run = event()
  let id: UUID
  do {
    let store = try await AttemptStore.open(url: url)
    id = try await store.identity()
    _ = try await store.merge([.run(run)], local: true)
  }
  let restored = try await AttemptStore.open(url: url)
  #expect(try await restored.identity() == id)
  #expect(try await restored.load().attempts == [run])
  #expect(try await restored.pending() == [.run(run)])
  try await restored.acknowledge([.run(run)])
  #expect(try await restored.pending().isEmpty)
  try await restored.connect(to: UUID())
  #expect(try await restored.pending() == [.run(run)])
}

@Test func removalWinsAndOldReceiptCannotDropDeletion() async throws {
  let store = try await AttemptStore.open(inMemory: true)
  let one = event()
  let two = event()
  _ = try await store.merge([.run(one)], local: true)
  _ = try await store.clear()
  try await store.acknowledge([.run(one)])
  #expect(try await store.pending() == [.removal(one.id)])
  let replay = try await store.merge([.run(one), .run(two)], local: false)
  #expect(replay.attempts == [two])
  #expect(replay.outgoing == [.removal(one.id)])
}

@Test func concurrentWritesAndDuplicateDelivery() async throws {
  let store = try await AttemptStore.open(inMemory: true)
  let events = (0..<24).map { _ in event() }
  try await withThrowingTaskGroup(of: Void.self) { group in
    for run in events + events {
      group.addTask { _ = try await store.merge([.run(run)], local: true) }
    }
    try await group.waitForAll()
  }
  #expect(try await store.load().attempts == events.sorted(by: Attempt.newestFirst))
}

@Test func conflictingVersionsConverge() async throws {
  let id = UUID()
  let original = event(id)
  let edited = event(id, mistakes: 1)
  for pair in [[original, edited], [edited, original]] {
    let store = try await AttemptStore.open(inMemory: true)
    for run in pair { _ = try await store.merge([.run(run)], local: false) }
    #expect(try await store.load().attempts == [edited])
  }
}
