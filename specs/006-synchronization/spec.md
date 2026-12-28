# Offline event replication

A watch user trains away from the phone. On reconnection both devices eventually see both histories. Simultaneous solves of one puzzle with different UUIDs must survive. If a batch arrives twice or out of order, neither totals nor streaks change after the first successful merge. For one conflicting UUID, use a deterministic winner independent of delivery order.

Store each event locally with SwiftData before requesting transport. When offline or unpaired, keep recording. Send small versioned batches over WatchConnectivity without relying on immediate reachability. Persist pending work across process restarts. A new peer must be able to request existing history. Retry after activation or restored connectivity. Immediate delivery and cross-device clock agreement are not guaranteed.

Clearing history removes the known payloads and replicates a deletion marker per known UUID. Deletion wins over delayed replays. A run created independently and unknown to the deleting device survives. Keep markers to avoid resurrection after long disconnections. In-memory sessions must never communicate with a peer.

Expose loading, ready, empty and storage error states. The UI remains usable without the peer. Confine writes to a single actor, send immutable values across boundaries and publish durable snapshots on the main actor. Never log puzzle histories or encode credentials.
