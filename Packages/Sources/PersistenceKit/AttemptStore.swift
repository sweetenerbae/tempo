import Foundation
import ProgressKit
import SwiftData

public enum Change: Hashable, Codable, Sendable {
  case run(Attempt)
  case removal(UUID)

  public var id: UUID {
    switch self {
    case .run(let attempt): attempt.id
    case .removal(let id): id
    }
  }

  var attempt: Attempt? {
    guard case .run(let attempt) = self else { return nil }
    return attempt
  }

  public var isValid: Bool { attempt?.isValid ?? true }

  func merged(with other: Change) -> Change {
    guard let lhs = attempt, let rhs = other.attempt else { return .removal(id) }
    return .run(lhs.merged(with: rhs))
  }
}

@Model
private final class Record {
  @Attribute(.unique) var id: UUID
  // A nil payload is a tombstone. No puzzle data survives deletion in the record.
  var payload: Data?
  var pending: Bool

  init(id: UUID, payload: Data?, pending: Bool) {
    self.id = id
    self.payload = payload
    self.pending = pending
  }

  func read() throws -> Change {
    guard let payload else { return .removal(id) }
    let event = try JSONDecoder().decode(Attempt.self, from: payload)
    guard event.id == id, event.isValid else { throw StoreError.invalidEvent }
    return .run(event)
  }
}

@Model
private final class Pairing {
  @Attribute(.unique) var local: UUID
  var remote: UUID?

  init(local: UUID) { self.local = local }
}

public enum StoreError: Error { case invalidEvent }

public struct HistorySnapshot: Sendable {
  public let revision: UInt64
  public let attempts: [Attempt]
  public let outgoing: [Change]
}

@ModelActor
public actor AttemptStore {
  private var revision: UInt64 = 0

  /// Construct both the container and the actor's context outside the UI actor.
  public static func open(inMemory: Bool = false, url: URL? = nil) async throws -> AttemptStore {
    let config =
      url.map { ModelConfiguration(url: $0, cloudKitDatabase: .none) }
      ?? ModelConfiguration(isStoredInMemoryOnly: inMemory, cloudKitDatabase: .none)
    let container = try ModelContainer(for: Record.self, Pairing.self, configurations: config)
    return AttemptStore(modelContainer: container)
  }

  public func identity() throws -> UUID {
    if let pair = try modelContext.fetch(FetchDescriptor<Pairing>()).first { return pair.local }
    let pair = Pairing(local: UUID())
    modelContext.insert(pair)
    try save()
    return pair.local
  }

  /// The peer's persistent identity changes on replacement or fresh installation.
  public func connect(to peer: UUID) throws {
    _ = try identity()
    guard let pair = try modelContext.fetch(FetchDescriptor<Pairing>()).first, pair.remote != peer
    else { return }
    let records = try modelContext.fetch(FetchDescriptor<Record>())
    pair.remote = peer
    for record in records { record.pending = true }
    try save()
  }

  public func pending() throws -> [Change] {
    let filter = #Predicate<Record> { $0.pending }
    return try modelContext.fetch(FetchDescriptor(predicate: filter)).map { try $0.read() }
  }

  public func acknowledge(_ changes: [Change]) throws {
    let values = Set(changes)
    let ids = changes.map(\.id)
    let filter = #Predicate<Record> { ids.contains($0.id) && $0.pending }
    let rows = try modelContext.fetch(FetchDescriptor(predicate: filter))
    let accepted = try rows.filter { values.contains(try $0.read()) }
    for row in accepted { row.pending = false }
    try save()
  }

  public func load() throws -> HistorySnapshot {
    try snapshot(from: modelContext.fetch(FetchDescriptor<Record>()), outgoing: [])
  }

  public func clear(including staged: Set<UUID> = []) throws -> HistorySnapshot {
    let rows = try modelContext.fetch(FetchDescriptor<Record>())
    var changes = [Change]()
    // Cover a queued attempt even when its first local write is still in flight.
    for id in staged.subtracting(rows.map(\.id)) {
      modelContext.insert(Record(id: id, payload: nil, pending: true))
      changes.append(.removal(id))
    }
    for row in rows where row.payload != nil {
      row.payload = nil
      row.pending = true
      changes.append(.removal(row.id))
    }
    try save()
    return HistorySnapshot(revision: revision, attempts: [], outgoing: changes)
  }

  /// Commit the payload and queue flag together. No suspension points inside a transaction.
  public func merge(_ changes: [Change], local: Bool) throws -> HistorySnapshot {
    guard changes.allSatisfy(\.isValid) else { throw StoreError.invalidEvent }
    let rows = try modelContext.fetch(FetchDescriptor<Record>())
    var byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
    let reduced = Dictionary(changes.map { ($0.id, $0) }) { $0.merged(with: $1) }
    var outgoing = [Change]()
    do {
      for (id, incoming) in reduced {
        let row = byID[id]
        let current = try row?.read()
        let winner = current?.merged(with: incoming) ?? incoming
        // Send the winning local value back on conflict, never echo a normal receive.
        let pending = local || incoming != winner
        if current != winner {
          let payload = try winner.attempt.map { try JSONEncoder().encode($0) }
          if let row {
            row.payload = payload
            row.pending = pending
          } else {
            let new = Record(id: id, payload: payload, pending: pending)
            modelContext.insert(new)
            byID[id] = new
          }
        } else if pending && !local {
          row?.pending = true
        }
        if pending && byID[id]?.pending == true { outgoing.append(winner) }
      }
      let result = try snapshot(from: Array(byID.values), outgoing: outgoing)
      try save()
      return HistorySnapshot(revision: revision, attempts: result.attempts, outgoing: outgoing)
    } catch {
      modelContext.rollback()
      throw error
    }
  }

  private func snapshot(from rows: [Record], outgoing: [Change]) throws -> HistorySnapshot {
    let attempts = try rows.compactMap { try $0.read().attempt }.sorted(by: Attempt.newestFirst)
    return HistorySnapshot(revision: revision, attempts: attempts, outgoing: outgoing)
  }

  private func save() throws {
    guard modelContext.hasChanges else { return }
    do {
      try modelContext.save()
      revision += 1
    } catch {
      modelContext.rollback()
      throw error
    }
  }
}
