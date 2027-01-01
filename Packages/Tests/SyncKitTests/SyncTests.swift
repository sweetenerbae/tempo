import Foundation
import PersistenceKit
import ProgressKit
import Testing

@testable import SyncKit

@MainActor
private final class Link: PeerTransport {
  var id: UUID?
  var receive: (@MainActor @Sendable (PeerEvent) async -> Void)?
  var queue = [Data]()

  func activate(id: UUID, receive: @escaping @MainActor @Sendable (PeerEvent) async -> Void) {
    self.id = id
    self.receive = receive
  }

  func send(_ data: Data) { queue.append(data) }

  func reconnect(_ remote: Link) async {
    await receive?(.ready(remote.id))
    await remote.receive?(.ready(id))
  }

  func deliver(to remote: Link, twice: Bool = false) async {
    let messages = queue.reversed()
    queue.removeAll()
    for data in messages {
      await remote.receive?(.packet(data))
      if twice { await remote.receive?(.packet(data)) }
    }
  }
}

private func attempt(_ number: Int = 0) -> Attempt {
  Attempt(puzzleID: String(number), theme: "mate", seconds: 4, mistakes: 0, hints: 0)
}

@Test @MainActor func offlineEditsAndOutOfOrderReplay() async throws {
  let a = Link()
  let b = Link()
  let phone = TrainingLog(inMemory: true, transport: a)
  let watch = TrainingLog(inMemory: true, transport: b)
  await phone.start()
  await watch.start()
  await a.reconnect(b)
  let first = attempt()
  let second = attempt()
  await phone.record(first)
  await watch.record(second)
  a.queue.removeAll()
  b.queue.removeAll()
  #expect(phone.attempts == [first] && watch.attempts == [second])
  await a.reconnect(b)
  await a.deliver(to: b, twice: true)
  await b.deliver(to: a, twice: true)
  await a.deliver(to: b)
  #expect(phone.attempts == watch.attempts)
  #expect(phone.attempts.count == 2)
  await a.reconnect(b)
  #expect(a.queue.isEmpty && b.queue.isEmpty)
  await phone.clear()
  await a.deliver(to: b)
  await b.deliver(to: a)
  #expect(phone.attempts.isEmpty && watch.attempts.isEmpty)
}

@Test @MainActor func concurrentUIWritesAndBatches() async throws {
  let a = Link()
  let b = Link()
  let log = TrainingLog(inMemory: true, transport: a)
  let other = TrainingLog(inMemory: true, transport: b)
  await other.start()
  let events = (0..<35).map { attempt($0) }
  await withTaskGroup(of: Void.self) { group in
    for event in events { group.addTask { _ = await log.record(event) } }
  }
  #expect(log.attempts.count == events.count)
  a.queue.removeAll()
  await a.reconnect(b)
  #expect(a.queue.count == 3)
  await a.deliver(to: b)
  #expect(other.attempts == log.attempts)
}

@Test @MainActor func invalidPacketsIgnored() async throws {
  let a = Link()
  let log = TrainingLog(inMemory: true, transport: a)
  await log.start()
  let invalid = Packet(version: 2, sender: UUID(), receiptFor: nil, changes: [.run(attempt())])
  await a.receive?(.packet(try JSONEncoder().encode(invalid)))
  await a.receive?(.packet(Data([0xFF])))
  await a.receive?(.packet(Data(count: Packet.maxBytes + 1)))
  #expect(log.attempts.isEmpty && a.queue.isEmpty)
  let isolated = TrainingLog(inMemory: true)
  await isolated.record(attempt())
  #expect(isolated.attempts.count == 1 && log.attempts.isEmpty)
}

@Test @MainActor func serviceLifetimeDoesNotDependOnTransport() async {
  let link = Link()
  weak var weakLog: TrainingLog?
  do {
    let log = TrainingLog(inMemory: true, transport: link)
    weakLog = log
    await log.start()
  }
  #expect(weakLog == nil)
}

@Test @MainActor func clearingWhileAWriteIsQueuedSurvivesItsLateDelivery() async throws {
  let a = Link()
  let b = Link()
  let phone = TrainingLog(inMemory: true, transport: a)
  let watch = TrainingLog(inMemory: true, transport: b)
  await phone.start()
  await watch.start()
  await a.reconnect(b)
  let staged = attempt(1)
  let independent = attempt(2)
  await watch.record(staged)
  await watch.record(independent)
  let cleared = await phone.clear(including: [staged.id])
  #expect(cleared)
  let committed = await phone.record(staged)
  #expect(committed && phone.attempts.isEmpty)
  await b.deliver(to: a, twice: true)
  await a.deliver(to: b, twice: true)
  await b.deliver(to: a)
  #expect(phone.attempts == [independent])
  #expect(watch.attempts == [independent])
  await a.reconnect(b)
  #expect(a.queue.isEmpty && b.queue.isEmpty)
}

@Test @MainActor func failedWriteCannotAcknowledgeAQueuedAttempt() async {
  let log = TrainingLog(inMemory: true)
  let invalid = Attempt(puzzleID: "", theme: "mate", seconds: 1, mistakes: 0, hints: 0)
  let committed = await log.record(invalid)
  #expect(!committed && log.error != nil)
  #expect(log.attempts.isEmpty)
}
