# Delivery checklist

- [x] Define square, side, piece, move and position values.
- [x] Parse and serialize FEN and UCI with invalid input tests.
- [x] Implement attack detection, move generation, check, mate and stalemate.
- [x] Implement castling, en passant, promotions, undo and SAN.
- [x] Run focused rule tests and starting perft through depth four.
- [x] Run isolated release depth five, measure coverage and report results.

## Verification

A focused Swift 6.4.2 macOS Debug run of ChessCoreTests with code coverage passed the normal suite and all four external reference cases. The separate Release Swift Testing run with `TEMPO_SLOW=1` confirmed 4,865,609 nodes. Measured line coverage is scoped to the three source files in ChessCore. Region coverage is lower because defensive guards also protect internally generated candidates. See [performance notes](../../docs/PERFORMANCE.md).
