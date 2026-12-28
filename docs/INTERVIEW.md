# Engineering discussion guide

## Why a 64-element array?

Walk through [move generation](../Packages/Sources/ChessCore/Rules.swift) with an en passant capture that reveals a rook. Both pawn squares must change before the king-safety test. A saved value snapshot restores the board, castling rights, clocks and the previous en passant flag. Use the perft fixtures to discuss how you would validate a bitboard experiment without changing the domain API.

## What makes a puzzle correct?

Use [the proof builder](../Packages/Sources/PuzzleTool/Proof.swift). The attacker needs one successful continuation. Every defense must still lose. Stalemate refutes the attempt. Discuss why storing every winning root is different from accepting only the imported solution. Show a short alternative in the tests. The watch receives a bounded proof and rechecks moves. It never needs a search engine.

## How can the app prove mate to a person?

Play Re8# in the first study. The checked king on g8 hides h8 from the rook. [MateReport](../Packages/Sources/MateKit/MateReport.swift) removes the king for geometric inspection and first requires an actual checkmate. A separate double-check test shows why a geometrically available block may still be illegal. The text follows the played board even if the player found a different mate.

## What happens during a disconnect?

Draw the [event protocol](PROGRESS.md). Compare two deliveries of one UUID with two independent attempts on the same puzzle. Show how deletion wins against delayed replay and why acknowledgement must compare payloads. Talk about the cost of retaining tombstones and the danger of compacting them while the other device is offline.

## Where are the concurrency boundaries?

Use the session, catalogue loader and SwiftData model actor. Explain why an in-process revision prevents stale snapshots from replacing newer state. Point out the small gap between a tap and a completed durable write, how a pending queue and stable IDs address replay, and which behaviors still need fault injection on devices.

## What should be measured next?

Distinguish executable line coverage from rule correctness and a Mac benchmark from watch battery cost. Show the real simulator captures and the independent watch UI test. Discuss the cost of full-log snapshots, low contrast or tiny targets, and what you would measure before replacing the 64 accessible controls with a single canvas.
