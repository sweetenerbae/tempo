#if os(iOS) || os(watchOS)
  import Foundation
  import OSLog
  import WatchConnectivity

  /// Delegate callbacks arrive on a serial background queue. Only extracted value types cross actors.
  @MainActor
  final class WatchTransport: NSObject, PeerTransport, WCSessionDelegate {
    private var receive: (@MainActor @Sendable (PeerEvent) async -> Void)?
    private var id: UUID?
    private let logger = Logger(subsystem: "Tempo", category: "Connectivity")

    func activate(id: UUID, receive: @escaping @MainActor @Sendable (PeerEvent) async -> Void) {
      guard WCSession.isSupported() else { return }
      self.id = id
      self.receive = receive
      let session = WCSession.default
      session.delegate = self
      if session.activationState == .activated {
        wake()
      } else {
        session.activate()
      }
    }

    private var available: Bool {
      let session = WCSession.default
      guard session.activationState == .activated else { return false }
      #if os(iOS)
        return session.isPaired && session.isWatchAppInstalled
      #else
        return session.isCompanionAppInstalled
      #endif
    }

    func send(_ data: Data) {
      guard id != nil, available else { return }
      let session = WCSession.default
      guard
        !session.outstandingUserInfoTransfers.contains(where: {
          $0.userInfo["tempo"] as? Data == data
        })
      else { return }
      session.transferUserInfo(["tempo": data])
    }

    nonisolated private func wake() {
      Task { @MainActor [weak self] in
        guard let self, let id, available else { return }
        let session = WCSession.default
        if (session.applicationContext["log"] as? String) != id.uuidString {
          do {
            try session.updateApplicationContext(["log": id.uuidString])
          } catch {
            logger.warning("Unable to publish log identity. Will retry at next activation.")
          }
        }
        let remote = (session.receivedApplicationContext["log"] as? String).flatMap(
          UUID.init(uuidString:))
        await receive?(.ready(remote))
      }
    }

    nonisolated func session(
      _ session: WCSession, activationDidCompleteWith state: WCSessionActivationState,
      error: (any Error)?
    ) {
      if state == .activated { wake() }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
      if session.isReachable { wake() }
    }

    nonisolated func session(
      _ session: WCSession, didReceiveApplicationContext context: [String: Any]
    ) {
      wake()
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any]) {
      guard let data = userInfo["tempo"] as? Data else { return }
      Task { @MainActor [weak self] in
        await self?.receive?(.packet(data))
      }
    }

    #if os(iOS)
      nonisolated func sessionWatchStateDidChange(_ session: WCSession) { wake() }
      nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
      nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    #else
      nonisolated func sessionCompanionAppInstalledDidChange(_ session: WCSession) { wake() }
    #endif
  }
#endif
