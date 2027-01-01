# Practice, progress and replication

## What counts

A run ends when a puzzle is solved or when a started run is abandoned. Replaying a puzzle creates a new UUID. Retries and hints within a run accumulate on that one event. The UUID is the unit of idempotence. Two watches or a phone and watch may solve the same position at the same time and earn separate solves.

- **Solved** counts successful runs, including assisted runs. Average time includes those runs only.
- **Accuracy** is the number of successful runs without hints or mistakes divided by all recorded runs. An empty denominator displays zero. The same definition applies per theme.
- **Day** is the local Gregorian date of completion, using the offset recorded at completion. Moving time zones preserves that date. Today uses the viewer's current zone. A westbound traveller can have historical events dated tomorrow in local time.
- **Streak** counts successive civil dates with at least one solve. The active run can end today or yesterday. Best streak spans the entire history. These are calendar days even across daylight saving changes.

## Selection model

`AdaptiveTrainer` takes a fixed clock and replays unique attempts chronologically with UUID tie-breaking. It aggregates each theme and remembers each puzzle's review step. It then scores a candidate in constant time. Larger scores win. The caller supplies a stable catalogue order for ties.

For a theme with *n* attempts and *c* clean solves, start with a smoothed success fraction *(c + 1) / (n + 2)*. Compute each attempt's cost using active seconds *t*, mistakes *m* and hints *h*.

```text
cost  = 0.15 min(t/90, 1) + 0.20 min(m/3, 1) + 0.15 min(h/2, 1)
skill = max(0, (c+1)/(n+2) - mean(cost))
fit   = 1 - abs(difficulty - (1 + 2 skill))/2
score = fit + 0.4 (1 - skill) + 0.2/(n+1) + recency + review
```

The cost of an empty history is zero. Difficulty bands run from 1 to 3. A new theme has skill 0.5 and therefore favors medium puzzles. The two practice terms favor weaker themes and sparse evidence. An unseen puzzle has recency 1. Otherwise recency is elapsed time since last practice in days divided by 14 and clamped to 0…1.

A failed or assisted run enters review immediately and resets its step. A clean solve when due delays the next review by 1, 3, 7 and then 14 days. The fifth successful due review retires the puzzle. Early clean repeats cannot accelerate the schedule. These intervals use 24 hours per day to avoid travel-dependent scheduling. A future review adds −2 to the score. Due reviews add 3 plus up to 1 for lateness, growing linearly over 14 days. Other puzzles receive zero. The explicit review queue sorts due dates first and puzzle IDs second.

These weights are product heuristics for short practice sessions. A small sample, repeated memorized puzzles, different input speeds and device clock skew can bias them. They have no external rating calibration. Before tuning them, evaluate delayed recall and opt-out rates with consent.

## Durable event protocol

```mermaid
sequenceDiagram
    participant A as Watch
    participant L as Watch SwiftData
    participant WC as WatchConnectivity
    participant R as Phone SwiftData
    participant B as iPhone
    A->>L: Save UUID and pending flag atomically
    L-->>A: Committed snapshot
    A->>WC: Queue changes
    WC-->>B: Deliver when possible
    B->>R: Merge batch and persist
    R-->>B: Committed snapshot
    B->>WC: Receipt for exact values
    WC-->>A: Deliver receipt
    A->>L: Clear matching pending flags
```

Both devices implement both sides of this flow. The SwiftData model actor serializes mutations. No model objects cross to UI code. A monotonically increasing in-process revision prevents stale snapshots from replacing newer ones after suspension.

A normal event is immutable. If a UUID mistakenly gets two payloads, take the lexicographic maximum by date, solved flag, mistakes, hints, seconds, time zone offset, puzzle ID and theme. A deletion marker always wins. The winner is independent of arrival order. Removing history replaces all known records with UUID-only markers. A distinct attempt still unknown to the deleting device survives. A clear operation also creates deletion markers for UUIDs still waiting in the local write queue. If an earlier write finishes after the clear, the deletion marker wins and the successful merge drains that queued UUID. A failed transaction leaves queued attempts available for retry. Tombstones currently have no expiry. This lets a long-offline device reconnect safely and costs storage proportional to lifetime event count.

Use application context for store identity and user-info transfers for changes and receipts, limited to 16 events and 48 KiB per packet. Receipts match current content exactly, so an old acknowledgement cannot discard a pending deletion. Invalid or unsupported packets are ignored. Pending changes survive process death. App activation, renewed reachability and a foreground refresh attempt retransmission. An unfamiliar peer identity queues the entire known log for bootstrap. Transport timing belongs to the OS. There is no delivery deadline. The design assumes one active paired peer. It does not provide multi-peer routing, synchronized settings, secure storage erasure or backup recovery.

## Verification

Run the deterministic tests with `swift test --package-path Packages --filter 'ProgressKitTests|PersistenceKitTests|SyncKitTests'`. They cover conflicting delivery, reordered receipts, concurrent writes, durable queue replay, connection loss, deletion markers, a replacement peer, day boundaries and review timing. Tests use an injected transport. Physical device pairing and background scheduling are separate manual checks in [the acceptance criteria](../specs/006-synchronization/acceptance-criteria.md).
