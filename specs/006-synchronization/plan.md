# Plan

1. Share a deterministic event merge between ProgressKit and PersistenceKit. Use a SwiftData model actor to fetch, merge, delete payloads, and persist the outbound queue atomically.
2. Isolate WatchConnectivity behind a protocol. Decode bounded batches with an explicit schema version. Store before acknowledging receipt. Retry unacknowledged values on a later activation. Advertise a stable store identity so a replacement peer can bootstrap.
3. In SyncKit, expose one observable TrainingLog for startup, recording, and clearing. Prevent an older snapshot from overwriting newer results after actor reentrancy. In-memory mode bypasses transport entirely.
4. Inject a test transport for dropped, repeated, reversed and concurrent delivery. Exercise store reopen and the production Apple targets separately.
