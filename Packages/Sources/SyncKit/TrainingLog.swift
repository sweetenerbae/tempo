import Foundation
import OSLog
import Observation
import PersistenceKit
import ProgressKit

enum PeerEvent: Sendable {
  case ready(UUID?)
  case packet(Data)
}

@MainActor
protocol PeerTransport: AnyObject {
  func activate(id: UUID, receive: @escaping @MainActor @Sendable (PeerEvent) async -> Void)
  func send(_ data: Data)
}

struct Packet: Codable, Sendable {
  var version = 1
  let sender: UUID
  let receiptFor: UUID?
  let changes: [Change]

  static let batchSize = 16
  static let maxBytes = 48 * 1024

  static func decode(_ data: Data) -> Packet? {
    guard data.count <= maxBytes, let packet = try? JSONDecoder().decode(Self.self, from: data),
      packet.version == 1, (1...batchSize).contains(packet.changes.count),
      packet.changes.allSatisfy(\.isValid)
    else { return nil }
    return packet
  }
}

@MainActor
@Observable
public final class TrainingLog {
  public private(set) var attempts: [Attempt] = []
  public private(set) var error: String?
  public private(set) var isReady = false

  private let logger = Logger(subsystem: "Tempo", category: "TrainingLog")
  private let inMemory: Bool
  private let transport: (any PeerTransport)?
  @ObservationIgnored private var store: AttemptStore?
  @ObservationIgnored private var opening: Task<Void, Never>?
  @ObservationIgnored private var revision: UInt64 = 0
  @ObservationIgnored private var identity: UUID?
  @ObservationIgnored private var peer: UUID?

  public convenience init(inMemory: Bool = false) {
    #if os(iOS) || os(watchOS)
      self.init(inMemory: inMemory, transport: inMemory ? nil : WatchTransport())
    #else
      self.init(inMemory: inMemory, transport: nil)
    #endif
  }

  init(inMemory: Bool, transport: (any PeerTransport)?) {
    self.inMemory = inMemory
    self.transport = transport
  }

  public func start() async {
    if let opening {
      await opening.value
      return
    }
    if let store {
      await retry(store)
      return
    }
    let task = Task { [self] in
      do {
        let storage = try await AttemptStore.open(inMemory: inMemory)
        let id = try await storage.identity()
        let snapshot = try await storage.load()
        identity = id
        store = storage
        publish(snapshot)
        isReady = true
        transport?.activate(id: id) { [weak self] event in
          await self?.receive(event)
        }
      } catch {
        report(error)
      }
    }
    opening = task
    await task.value
    opening = nil
  }

  /// A committed deletion also resolves a retry, even though no attempt is visible.
  @discardableResult public func record(_ attempt: Attempt) async -> Bool {
    if store == nil { await start() }
    guard let store else { return false }
    do {
      publish(try await store.merge([.run(attempt)], local: true))
      return true
    } catch {
      report(error)
      return false
    }
  }

  @discardableResult public func clear(including staged: Set<UUID> = []) async -> Bool {
    if store == nil { await start() }
    guard let store else { return false }
    do {
      publish(try await store.clear(including: staged))
      return true
    } catch {
      report(error)
      return false
    }
  }

  private func publish(_ snapshot: HistorySnapshot) {
    if snapshot.revision >= revision {
      revision = snapshot.revision
      attempts = snapshot.attempts
      error = nil
    }
    transmit(snapshot.outgoing)
  }

  private func receive(_ event: PeerEvent) async {
    guard let store else { return }
    do {
      switch event {
      case .ready(let remote):
        if let remote {
          peer = remote
          try await store.connect(to: remote)
        }
        await retry(store)
      case .packet(let data):
        guard let packet = Packet.decode(data), packet.sender != identity else { return }
        if let recipient = packet.receiptFor {
          guard recipient == identity, packet.sender == peer else { return }
          try await store.acknowledge(packet.changes)
        } else {
          publish(try await store.merge(packet.changes, local: false))
          transmit(packet.changes, receiptFor: packet.sender)
        }
      }
    } catch { report(error) }
  }

  private func retry(_ store: AttemptStore) async {
    guard transport != nil else { return }
    do {
      transmit(try await store.pending())
    } catch { report(error) }
  }

  private func transmit(_ changes: [Change], receiptFor: UUID? = nil) {
    guard let transport, let identity, !changes.isEmpty else { return }
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    for start in stride(from: 0, to: changes.count, by: Packet.batchSize) {
      let batch = Array(changes[start...].prefix(Packet.batchSize))
      let packet = Packet(sender: identity, receiptFor: receiptFor, changes: batch)
      do {
        let data = try encoder.encode(packet)
        guard data.count <= Packet.maxBytes else { throw StoreError.invalidEvent }
        transport.send(data)
      } catch { report(error) }
    }
  }

  private func report(_ failure: any Error) {
    logger.error("Training log operation failed: \(String(describing: failure), privacy: .private)")
    error = failure.localizedDescription
  }
}
