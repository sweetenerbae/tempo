# Architecture
Four executable targets share one local Swift package with independent products. Dependency direction runs from SwiftUI to rules and data. A session owns ephemeral interaction state and a replayable accepted path. On completion a stable UUID crosses the durable event boundary. Widgets use only a derived snapshot. No live SwiftData objects cross isolation boundaries.

```mermaid
flowchart TD
  Phone[Tempo iOS] --> Shared[Shared presentation]
  Watch[Tempo Watch] --> Shared
  Shared --> DesignSystem
  Shared --> PuzzleKit --> ChessCore
  Shared --> MateKit --> ChessCore
  Shared --> SyncKit --> PersistenceKit --> ProgressKit
  SyncKit --> ProgressKit
  Shared --> Snapshot[App Group snapshot]
  Snapshot --> Widgets[WidgetKit extensions]
  PuzzleTool --> PuzzleKit
```
See [ADR 1](adr/001-boundaries.md), [ADR 2](adr/002-events.md) and [ADR 3](adr/003-content.md).

## Interaction and lifetime

SwiftUI owns one main-actor Trainer per app. It chooses the daily study from the local Gregorian day ordinal and delegates legal interaction to a Practice object. Practice holds one PuzzleSession and caches moves until a transition. A hint selects an origin and marks a destination. Picking a promotion is explicit. Active time uses system uptime, pauses when inactive and is checkpointed with the selected square and accepted path. The current bookmark is local to the device. Changing studies records an unfinished attempt only after a hint, legal miss or accepted move.

The terminal board goes through MateKit. It only accepts a checkmate, enumerates checkers and inspects all neighboring squares with the checked king removed to expose x-rays. Pseudo-legal captures and interpositions are distinguished from moves that keep the king safe. The UI shows guards, own blockers and geometric blocking squares. Only a reference solution can show its authored coda.

A small local pending queue precedes the asynchronous SwiftData write. The durable layer uses a model actor and sends a value snapshot to the main actor. The [replication protocol](PROGRESS.md) describes receipts, retries and tombstones. An atomic, replaceable widget snapshot crosses the local App Group boundary. Demo runs stay in memory and skip these writes. Language and visual settings are device-local.

## Cost model

The engine uses a 64-element array with immutable precomputed jumps, neighbors and rays. A legal candidate copies a position and checks king safety after moving, including any off-square capture. Swift value semantics make undo and failed transitions easy to reason about. No engine search runs in the UI process. Content generation expands a bounded AND/OR tree on a Mac. Runtime play picks an already proved continuation.

A cold load decodes the small JSON pack in an actor. A merge currently reads the full log and produces a sorted snapshot. Summaries are linear in attempts plus sorting of day keys. Adaptive selection sorts events once per selector, then scores a candidate in constant time. For longer histories measure incremental aggregates before adding indexing complexity.
