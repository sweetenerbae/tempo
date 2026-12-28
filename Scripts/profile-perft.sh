#!/bin/bash
# Run from the repository root. Keep the trace and symbols together in a fresh directory.
set -euo pipefail
root="$PWD"
work=$(mktemp -d "${TMPDIR:-/tmp}/TempoProfile.XXXXXX")
echo "Profile output in $work"
cd "$work"
cat > main.swift <<'SWIFT'
import Foundation

func count(_ position: Position, depth: Int) -> Int {
  if depth == 1 { return position.legalMoves.count }
  return position.successors().reduce(0) { $0 + count($1.1, depth: depth - 1) }
}
let start = try Position(fen: Position.startingFEN)
for _ in 1...8 { print(count(start, depth: 5)) }
SWIFT
swiftc -O -g -whole-module-optimization -swift-version 6 "$root"/Packages/Sources/ChessCore/*.swift main.swift -o probe
./probe > counts.txt &
pid=$!
xcrun xctrace record --template "Time Profiler" --time-limit 5s --output Perft.trace --attach "$pid"
wait "$pid"
test "$(grep -cx 4865609 counts.txt)" = 8
echo "All eight traversals passed. Open $work/Perft.trace in Instruments."
