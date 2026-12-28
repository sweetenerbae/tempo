# Implementation plan

1. Index squares by rank × 8 + file, a1 = 0. Keep a contiguous 64-entry board with copy-on-write storage for simple snapshots. Cache king squares for frequent safety checks.
2. Parse coordinates and metadata defensively. Reject a position if the side that just moved is in check. Keep geometric analysis snapshots distinct from valid game imports.
3. Generate candidates by piece, occupancy and special rights. Verify castling start and transit before applying. Test king safety on resulting boards after removing captures. Use target-centric attack scans so the hot path can stop at the first attacker.
4. Commit a legal transition as a new value. The caller retains the original for undo. Compute SAN from the legal set and the resulting position.
5. Check published starting perft totals from the brief and targeted edge cases. Keep depth five in the slow test target. Measure release time and line coverage, reviewing uncovered branches before changing representation.
