# Acceptance criteria

| Given | When | Then |
|---|---|---|
| Starting position | Count legal paths at depths 1–5 | 20, 400, 8,902, 197,281, 4,865,609 |
| A legal FEN | Read, move, undo and serialize | All six fields restored |
| Malformed board, clocks, rights, moves or impossible kings | Decode or apply | Reject safely |
| A pinned piece or a double check | Select a piece | No moves leaving own king in check |
| Castling through check or en passant opening a rook line | Generate moves | Illegal candidate absent |
| Pawn reaching last rank | Inspect moves | Four legal promotions when safe |
| Two legal knights attacking one square | Format a move | SAN disambiguates only legal alternatives |
| Mate and stalemate fixtures | Inspect terminal status | Distinguish check with no moves from no moves without check |
| A sliding checker | Inspect escape control after vacating king square | Attackers include newly opened rays |

Run standard and slow tests independently. Record real timings and coverage with build configuration. The core must compile under Swift 6 without platform UI frameworks.

Use the [Chess Programming Wiki reference counts](https://chessprogramming.org/Perft_Results) as an independent oracle for positions 2–5. At depth three, expect 97,862 (Kiwipete), 2,812 (rook endgame), 9,467 (promotion and castling), and 62,379 (promotion and discovered check).
