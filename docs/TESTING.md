# Verification

Run from the checkout root on a Mac with full Xcode. Swift Testing exercises the value types, persistence and transport. XCTest supplies opt-in wall clock benchmarks. XCUITest drives actual applications, using an in-memory log, isolated bookmark suite and deterministic first puzzle. No test hooks change the rules.

## Fast checks

```sh
xcodebuild -project Tempo.xcodeproj -scheme TrainingTests -destination 'platform=macOS' test
swift build --package-path Packages -Xswiftc -warnings-as-errors
swift test --package-path Packages --enable-code-coverage
python3 Scripts/check-coverage.py "$(swift build --package-path Packages --show-bin-path)/codecov"
python3 Scripts/check-catalogs.py
swiftc -swift-version 6 Apps/Common/Shared.swift Scripts/CheckWidget.swift -o /tmp/check-tempo-widget
/tmp/check-tempo-widget
xcrun swift-format lint --strict --recursive Apps Tests Packages/Sources Packages/Tests Scripts Packages/Package.swift
swift run -c release --package-path Packages PuzzleTool verify
```

Perft checks 20, 400, 8,902 and 197,281 nodes plus four [reference positions](https://www.chessprogramming.org/Perft_Results). Additional tests cover illegal positions, castling paths, promotion choices, discovered checks on en passant, double check, pins, notation, undo, alternative solutions, automatic replies, cancellation, malformed input, all reference explanations, DST, travel, delayed delivery and concurrent writes. The coverage gate uses executable lines across the ChessCore source directory.

## Separate runs

```sh
TEMPO_SLOW=1 swift test --package-path Packages -c release --filter SlowTests
swift test --package-path Packages --sanitize=thread --filter 'SyncKitTests|PersistenceKitTests'
xcodebuild -project Tempo.xcodeproj -scheme TempoWatch -destination 'generic/platform=watchOS Simulator' build
xcodebuild -project Tempo.xcodeproj -scheme Tempo -destination 'generic/platform=iOS Simulator' build analyze
xcrun simctl list devices available
```

Set PHONE and WATCH to simulator UUIDs from that list. Unpaired watch simulators exercise the independent path. On a constrained Mac run one simulator at a time.

```sh
xcodebuild -project Tempo.xcodeproj -scheme Tempo -destination "id=$PHONE" -parallel-testing-enabled NO test
xcodebuild -project Tempo.xcodeproj -scheme TempoWatch -destination "id=$WATCH" -parallel-testing-enabled NO test
xcrun simctl openurl "$PHONE" tempo://today
```

To collect the actual test attachments use an empty output directory and the xcresult path printed by xcodebuild.

```sh
xcrun xcresulttool export attachments --path "$RESULT" --output-path "$EXPORT"
python3 Scripts/export-screenshots.py "$EXPORT"
```

## Manual release checklist

- Launch on the smallest and largest available watch. Compare white and black orientations. Turn the Crown from a piece to a destination, confirm and cancel. Check the enlarged destination panel and promotion picker.
- Lower the wrist, lock, background, force quit and resume after an automatic reply. Check haptics, Always On and the timer against active use.
- Run in Russian and English. Test VoiceOver traversal, selected origin, destination and feedback. Check larger accessibility sizes, light and dark, Reduce Motion and Increase Contrast.
- Turn off Bluetooth, solve on both devices, reconnect and wait for receipts. Launch apps in either order. Repeat delivery and delete history on one device. An unknown concurrent event survives.
- On provisioned devices verify complication, Smart Stack, small and medium widgets, first installation, deep links, midnight rollover and daily reminder delivery. Widget refresh timing is discretionary.
- Profile sustained solving on physical devices. Inspect a memory graph before and after repeated practice, hint and explanation presentation. See [measurements](PERFORMANCE.md).

## Local build and test results

Xcode 27.2 completed both simulator builds including both extensions. The iOS scheme also passed `xcodebuild analyze`. The package built with warnings treated as errors. Strict swift-format lint passed. The English and Russian catalog check covered 180 keys across five files. The host widget check passed round-trip, malformed input, language, goal and rollover assertions.

The Release run passed 40 Swift Testing cases including slow perft and three additional XCTest performance cases. In Debug the opt-in cases were skipped, leaving 39 Swift Testing cases and 464 of 464 executable lines covered for ChessCore. Ten storage and synchronization tests also passed with Thread Sanitizer. PuzzleTool verified all 50 studies and reimporting the source produced a byte-identical JSON file. See [measurements](PERFORMANCE.md) for timings, sampling and limitations.

## Training lifecycle

The [TrainingTests](../Tests/Training/TrainingTests.swift) scheme compiles the shared application models on macOS and exercises them without a simulator. All seven tests passed locally. A controlled uptime source advances through a ten-minute suspension, then checks the 60-second deadline during a hint, retry, move, pause and timer tick. Each path commits one failed attempt. Other tests exercise damaged bookmarks, multi-move resume, obsolete callbacks, immediate review, demo isolation, timed retry within a filter and a cold daily link.

The synchronization suite also covers clearing a pending write before it reaches SwiftData, followed by a delayed duplicate and a distinct offline solve. A failed write must never acknowledge the queue entry.

## Local evidence by integration stage

| Stage | What was exercised | Scope |
| --- | --- | --- |
| Rules | ChessCore Xcode build, reference perft, special moves, notation, malformed positions, undo | Host Swift 6, including a separate depth-five release run |
| Content | Release proof regeneration, reply tree replay, alternate solutions, incomplete and damaged input, terminal diagrams | Original offline pack with all ten themes |
| Wrist | TempoWatch build including extension, wrist practice and explanation, Crown selection, oversized and compact watch layouts | Simulator checks and real test screenshots, physical feedback pending |
| Phone | Daily mate, feedback for a miss, relaunch after selecting a rook, coordinates, sample progress and chart | Five flows and a separate cold-launch link test on iPhone 14 with iOS 26.2 |
| Integration | Watch app embedded in the phone app, both WidgetKit targets, bilingual catalog inspection, offline and concurrent SwiftData tests, formatting and coverage | Local Xcode and SwiftPM runs. [Hosted CI results](https://github.com/sweetenerbae/tempo/actions/workflows/verify.yml) are tracked per commit. |

The iPhone tests used a dedicated simulator. An initial iOS 27.2 simulator launch was interrupted before the suite started. The 49 mm test was rerun on an independent simulator to avoid booting a paired iPhone simultaneously. Early screenshots caught both an overlaid dismissal control and a status clock over the board. The watch now switches the root view during practice and reserves a taller row on large screens. Both UI test suites exercise the checked-in study with production rules. The default UI fixture skips WatchConnectivity and widgets. Transport tests use injected links, SwiftData stores and real encode/decode paths.

### Simulator runs

| Destination | Results |
| --- | --- |
| Apple Watch SE 3, 40 mm, watchOS 27.2 | Both tests passed. Rotated the simulated Crown, checked legal-square labels, solved as White, opened Why mate, verified the black rook label in Russian, inverted rank order and solved as Black. |
| Apple Watch Ultra 4, 49 mm, watchOS 27.2 | The same two tests passed. Reviewed captures for the clock, board and control strip. |
| iPhone 14, iOS 26.2 | Five UI flows passed together. A sixth test passed separately using XCUIApplication to open tempo://today on cold launch and assert both board squares. The relaunch test restores the selected rook before tapping its destination. Demo progress is confirmed by the exit banner and rendered chart. |

The latest recorded UI runs are simulator evidence. Screenshot attachments are unmodified. Later shared changes included a board button style to preserve contrast on disabled cells and factoring the widget rollover calculation into a host-testable method. These are covered by the final builds, watch runs and snapshot checks. No physical iPhone or Apple Watch was used.

### Widget integration boundary

The normal app launch on the iPhone 14 simulator wrote a Russian-language snapshot to the App Group with zero attempts and a goal of three. The installed app contained the phone extension. The four simulated entitlement outputs specified the same App Group ID. The simulator did not resolve the extension as a standalone application through `get_app_container`. Reading from a live widget timeline remains a manual check.

Opening the scheme from outside the app with `simctl openurl` showed the system confirmation prompt. The cold-launch XCUITest passed the URL directly to the app and observed the board. Verify the complete tap from an installed widget or complication on a provisioned device.
