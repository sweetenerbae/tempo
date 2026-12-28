# Performance and correctness evidence

## Environment and interpretation

Local runs used an arm64 Mac with eight logical CPUs and 8 GB RAM, macOS 27.0.1, Xcode 27.2 (27B52) and Swift 6.4.2. iOS and watchOS SDKs were 27.2. All timings below are host measurements. Compilation and simulator startup are excluded. Background build load varied. Do not extrapolate these numbers to a watch.

## Reproduce

```sh
TEMPO_SLOW=1 TEMPO_BENCH=1 TEMPO_BENCHMARKS=1 swift test --package-path Packages -c release -j 2
swift test --package-path Packages --enable-code-coverage
python3 Scripts/check-coverage.py "$(swift build --package-path Packages --show-bin-path)/codecov"
swift test --package-path Packages --sanitize=thread --filter 'SyncKitTests|PersistenceKitTests'
```

- **Rules.** Starting position depths 1 through 5 produced 20, 400, 8,902, 197,281 and 4,865,609. The final Release run took 1.253 s for depth five. A focused run took 1.260 s. A separate integrated run under concurrent load took 2.591 s. The three engine source files covered 464 of 464 executable lines in the debug coverage build. A focused report counted 304 of 306 regions. Coverage does not establish chess correctness by itself.
- **Catalogue.** XCTest measures decoding, structural validation and FEN validation of all 50 studies. Another measurement generates legal moves for the 50 starting boards after setup. Neither runs a game tree search.
- **Long history.** A synthetic fixture of 3,650 attempts over 365 days, 100 puzzles and ten themes rebuilds the summary and selector. Caching integer civil dates during aggregation instead of formatting every event reduced the focused mean from 24 ms to 15 ms in two runs of ten iterations. Relative standard deviation in the latter run was 19.3%. These observations have no regression threshold.
- **Isolation.** All eight storage and sync tests passed with Thread Sanitizer. They cover concurrent writers, reordered messages, receipts and reconnection. A weak-reference test checks that the log is released even when a transport keeps the callback. Process-wide leakage requires a separate check.

## Release benchmarks

Each row summarizes ten XCTest wall-clock readings from the final local run. High variability makes these useful as starting points for investigation. Compare another run under similar load before drawing conclusions.

| Workload | Median | Mean | Relative standard deviation |
| --- | ---: | ---: | ---: |
| Decode and validate the bundled catalogue | 2.40 ms | 2.89 ms | 35.9% |
| Generate moves for all 50 starting boards | 0.96 ms | 1.13 ms | 28.5% |
| Recompute progress and selection for 3,650 attempts | 10.65 ms | 12.95 ms | 40.6% |

Running `leaks --atExit -- "$PWD/Packages/.build/release/PuzzleTool" verify` reported zero leaked bytes during a successful catalogue verification. The tool warned about restricted access to the release process. The result is specific to the command-line validator. It provides no evidence about retained SwiftUI views or WatchConnectivity sessions.

## Instruments on the Mac

Run `bash Scripts/profile-perft.sh` from the checkout. The script builds the ChessCore sources with optimization and debug symbols in a temporary directory, attaches Time Profiler to eight consecutive depth-five traversals and checks the eight counts. Open the resulting trace in Instruments.

One five-second recording produced 5,478 running samples for the probe. The top frame was `swift_release` in 780 samples and `swift_retain` in 663. Among the chess routines, candidate generation appeared at the top in 190 samples and the attack scan in 181. Each count denotes samples with that top frame. If offline verification becomes a bottleneck, compare allocations and reference-count traffic for temporary board copies under the same perft checks. The watch never runs this traversal. A separate attempt to launch the short-lived validator directly under Time Profiler stalled and was discarded.

## Design choices

The engine uses contiguous, copy-on-write board storage. Move geometry is a process-wide immutable table, with a fast exit when the first attacker is found. Perft uses generated successors and avoids formatting SAN. A practice caches legal choices for the current board. Scrolling the Crown only changes the cursor. A timer refreshes once each second on a timed phone session. The watch has no polling loop. The app decodes content off the main actor. Attempts cross into a SwiftData model actor. Widget updates use a serial writer and skip stale revisions.

## Physical-device profiling

In Xcode select the watch scheme, Release profiling and a paired device. Record Time Profiler and SwiftUI while selecting one piece, moving the Crown ten stops, solving, opening Why mate and returning home. Repeat with Allocations and Leaks. Compare retained Practice and TrainingLog instances before and after 30 cycles. Use the energy instruments over a sustained session including wrist-down intervals. Check pending transfer growth while disconnected. Measure main actor work for a multi-year history separately from a cold catalogue load. No watch battery, frame timing or hardware memory figures were collected here.
