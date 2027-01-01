<p align="center">
  <img src="docs/artwork/tempo.svg" width="100%" alt="Tempo. Chess tactics on your wrist for Apple Watch and iPhone.">
</p>

<p align="center">
  <a href="https://github.com/sweetenerbae/tempo/actions/workflows/verify.yml"><img src="https://github.com/sweetenerbae/tempo/actions/workflows/verify.yml/badge.svg?branch=main" alt="Verify Tempo on main"></a>
  &nbsp; <strong>Swift 6</strong> &nbsp;·&nbsp; watchOS 11+ &nbsp;·&nbsp; iOS 18+ &nbsp;·&nbsp; English &amp; Русский
</p>

<p align="center">
  <a href="#run-tempo">Run in Xcode</a> &nbsp; · &nbsp;
  <a href="#inside-tempo">Architecture</a> &nbsp; · &nbsp;
  <a href="#verification">Tests &amp; performance</a> &nbsp; · &nbsp;
  <a href="docs/DEMO.md">40-second demo script</a>
</p>

**Find the mate. Then tap the square you thought the king could escape to.** Tempo shows which piece covers it and why the defender can't capture the attacker or block the check.

All 50 puzzles work on Apple Watch with your phone at home. No account, network connection or remote chess engine required.

## Can you spot the same mate twice?

| Today's puzzle | White to move · 001 | Black to move · 006 |
| :---: | :---: | :---: |
| ![The watch home screen with a daily goal and a puzzle](docs/screenshots/WatchHome-49.png) | ![White has a rook on e1. The black king is on g8 behind three pawns.](docs/screenshots/WatchBoard-49.png) | ![Board rotated for Black. A black rook is on e8 and the white king is on g1.](docs/screenshots/WatchBlack-49.png) |

<details>
<summary><strong>Reveal both moves and see why they work</strong></summary>

**White plays 1. Re8#** from e1. **Black plays 1… Re1#** from e8 in the second position. Each rook cuts off the back rank while the king's own pawns block the way forward.

Look closely at **h8** in the first position. From e8 the rook appears to stop at the king on g8. But as soon as the king leaves g8, the rook attacks h8 too. No black piece can capture the rook or block the check on f8.

This is why [MateKit](Packages/Sources/MateKit/MateReport.swift) removes the king from its original square before inspecting escape routes. The explanation follows the position you actually played, including alternative solutions.

</details>

On the watch, tap a piece and its destination or turn the **Digital Crown** to browse legal choices. For more room, open the destination list after selecting a piece. A local bookmark keeps your place through interruptions.

[See the 40 mm layout](docs/screenshots/WatchSelected-40.png) · [Inspect the Crown controls](Apps/TempoWatch/WatchPractice.swift) · [Browse all captures](docs/screenshots)

## Take a closer look on iPhone

| Today | Legal moves | Why mate? | Progress · Demo |
| :---: | :---: | :---: | :---: |
| ![Daily challenge and training goal](docs/screenshots/PhoneToday.png) | ![Selected rook and its legal destinations](docs/screenshots/PhoneSelected.png) | ![Check line, blocked squares and explanation](docs/screenshots/PhoneWhy.png) | ![Seven-day chart using labelled demo data](docs/screenshots/PhoneProgressDemo.png) |

*Actual XCUITest captures from Apple Watch Ultra 4 and iPhone 14 simulators. The tests open a fixed study. Only the Progress screenshot uses sample history.*

- **Train** by theme or difficulty, try a 60-second challenge, or revisit mistakes. A hint or miss puts a study back in review. Clean solves gradually space reviews out by 1, 3, 7 and 14 days.
- **Explore the finish.** Tap a marked square in **Why mate?** to see its guards. Switch off Beginner mode for notation and candidate defenses.
- **Track progress** with 7, 30 and 90-day Swift Charts, a training calendar, streaks and a history of attempts. Accuracy counts first-try solves without hints.
- **Start from a glance.** Watch complications, a Smart Stack widget and two iPhone widget sizes link to `tempo://today`. Daily reminders are optional.

The [original vector pieces](Packages/Sources/DesignSystem/Pieces.swift) share a 48-unit drawing grid. Selection frames, move dots, capture rings and VoiceOver actions distinguish board states across three palettes. The interface supports Dynamic Type, Increase Contrast and Reduce Motion.

## Run Tempo

On a Mac with Xcode and the iOS and watchOS platforms installed, run the following commands.

```sh
git clone https://github.com/sweetenerbae/tempo.git
cd tempo
open Tempo.xcodeproj
```

| Scheme | Destination | First thing to try |
| --- | --- | --- |
| **TempoWatch** | watchOS 11+ simulator | Open today's puzzle and turn the Crown to move the cursor. |
| **Tempo** | iOS 18+ iPhone simulator | Enable **Settings → Demo mode**, open **Today** and play the first puzzle above. |

Press **⌘R** to run or **⌘U** to run the scheme's UI tests. Demo history stays in memory. Exit Demo mode to return to your own progress.

<details>
<summary>Physical devices, toolchain and project generation</summary>

For hardware, choose your development team, provision the two apps and their two extensions, and configure a matching App Group. Keep the companion identifier, bundle prefixes, [entitlements](Apps/Tempo.entitlements) and [snapshot container](Apps/Common/Shared.swift) aligned.

Local builds used Xcode 27.2 and Swift 6.4.2 in Swift 6 mode with strict concurrency checking. The Xcode project is included. All libraries live in [one local Swift package](Packages/Package.swift). If you change the target layout, edit [project.yml](project.yml) and run `xcodegen generate` with XcodeGen 2.46.0.

</details>

## Inside Tempo

**The Mac proves the puzzle. The watch plays it.** The offline compiler explores the game tree once. On the wrist, turning the Crown changes an index into cached choices. The app only needs to generate moves for the current position.

```mermaid
flowchart TD
    W[Apple Watch] --> UI[SwiftUI + Observation]
    I[iPhone] --> UI
    UI --> DesignSystem
    UI --> PuzzleKit
    UI --> MateKit
    PuzzleKit --> ChessCore
    MateKit --> ChessCore
    Tool[PuzzleTool · Mac] -. writes verified studies .-> PuzzleKit
    UI --> SyncKit --> PersistenceKit --> ProgressKit
    UI --> ProgressKit
    UI --> Snapshot[App Group snapshot] --> WidgetKit
```

### What makes a puzzle correct?

A move wins if it forces mate **against every legal reply** within the remaining moves. One defense that escapes is enough to reject a candidate. The [proof builder](Packages/Sources/PuzzleTool/Proof.swift) also rejects stalemates and shorter mates than the advertised distance. **Eight of the 50 studies have multiple winning first moves.** Every winning branch within the move budget is retained.

[ChessCore](Packages/Sources/ChessCore/Rules.swift) uses a 64-square array, precomputed rays and jumps, and value snapshots for undo. To test king safety it applies every effect of a move first. That detail matters when an en passant capture removes two pawns from a rank and exposes a rook. [Rule tests](Packages/Tests/ChessCoreTests/RulesTests.swift) cover this case alongside castling, underpromotion, pins, double check, FEN, UCI and SAN.

### What happens if both devices solve the same puzzle offline?

Two independent solves count twice. A single solve delivered twice counts once. Each attempt gets a UUID, and each device commits its own events to SwiftData before sending them through WatchConnectivity.

<details>
<summary>Follow an attempt through a disconnect and a retry</summary>

```mermaid
sequenceDiagram
    participant W as Watch
    participant A as Watch store
    participant C as WatchConnectivity
    participant B as Phone store
    participant P as iPhone
    W->>A: Save attempt and pending flag
    W->>C: Queue batch when available
    C-->>P: Deliver attempt
    P->>B: Merge by UUID and commit
    P->>C: Return receipt for saved values
    Note over W,P: A delayed receipt can trigger another delivery
    W->>C: Retry pending batch
    C-->>P: Deliver same UUID
    P->>B: Keep one attempt
    P->>C: Return receipt again
    C-->>W: Deliver matching receipt
    W->>A: Clear pending flag
```

A [SwiftData model actor](Packages/Sources/PersistenceKit/AttemptStore.swift) serializes writes. [SyncKit](Packages/Sources/SyncKit/TrainingLog.swift) only clears pending changes when the acknowledged values still match. A delayed receipt cannot undo a deletion. Attempts retain their original local day when you change time zones. Settings and unfinished lines stay on the device.

[Protocol and scoring model](docs/PROGRESS.md) · [Reordering and reconnection tests](Packages/Tests/SyncKitTests/SyncTests.swift)

</details>

## Verification

The following results come from local runs. [GitHub Actions](https://github.com/sweetenerbae/tempo/actions/workflows/verify.yml) reports the status of each push to `main` and each pull request separately.

| Check | Recorded result |
| --- | --- |
| SwiftPM Release | 40 Swift Testing cases and 3 XCTest benchmarks passed |
| [Training lifecycle](Tests/Training/TrainingTests.swift) | 7 tests passed, including 5 ways to reach the timeout boundary |
| ChessCore line coverage | **464 / 464** executable lines in Debug |
| Initial position, perft depths 1–5 | 20 · 400 · 8,902 · 197,281 · **4,865,609** |
| Puzzle validation | 50 studies verified against every legal defense, byte-identical reimport |
| Thread Sanitizer | 10 storage and synchronization tests passed |
| XCUITest | 6 iPhone flows plus 2 watch flows on each of the 40 mm and 49 mm simulators |
| Xcode | Both simulator builds, both widget extensions and iOS static analysis passed |

On the development Mac, the median of ten Release measurements was **2.76 ms** to load and validate the catalogue and **0.73 ms** to generate legal moves across its 50 starting boards. [Performance notes](docs/PERFORMANCE.md) include variance, Instruments findings and the hardware profiling plan.

<details>
<summary>Reproduce the checks locally</summary>

```sh
xcodebuild -project Tempo.xcodeproj -scheme TrainingTests -destination 'platform=macOS' test
swift test --package-path Packages --enable-code-coverage
python3 Scripts/check-coverage.py "$(swift build --package-path Packages --show-bin-path)/codecov"
TEMPO_SLOW=1 TEMPO_BENCH=1 TEMPO_BENCHMARKS=1 swift test --package-path Packages -c release
swift run --package-path Packages -c release PuzzleTool verify
swift test --package-path Packages --sanitize=thread --filter 'SyncKitTests|PersistenceKitTests'
```

[Full test guide](docs/TESTING.md) · [Time Profiler script](Scripts/profile-perft.sh) · [CI workflow](.github/workflows/verify.yml)

</details>

## Scope and next steps

The [original collection](docs/DATA_SOURCES.md) contains **21 mates in one, 28 in two and one in three**. Seven additional motifs, including pins, forks and deflections, describe tactics within those studies. The verifier proves mate from the diagram. It doesn't reconstruct the preceding game. Difficulty and review weights are editorial choices.

Next up on the [roadmap](docs/ROADMAP.md) are paired-device delivery, widget timelines, VoiceOver, haptics and energy measurements on physical watches. The current simulator runs and injected transport tests cover different parts of that work.

### Project notes

| Product | Engineering | Development |
| --- | --- | --- |
| [Product brief](docs/PRD.md) | [Architecture](docs/ARCHITECTURE.md) | [Eight feature specifications](specs) |
| [Design system](docs/DESIGN_SYSTEM.md) | [Decision records](docs/adr) | [Contributor guide](AGENTS.md) |
| [Demo script](docs/DEMO.md) | [Engineering walkthrough](docs/INTERVIEW.md) | [Data and provenance](docs/DATA_SOURCES.md) |

Tempo includes original code, studies and artwork. Apple supplies the system fonts and symbols. No third-party puzzle database is bundled. No open-source license has been assigned.
