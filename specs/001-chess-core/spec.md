# 001 · Chess rules

## Scenarios and state

- A player opens a puzzle, taps a piece and sees only legal destinations. Selecting a promotion requires a piece choice. Invalid taps leave the position unchanged.
- A player makes a move and sees notation, a check, mate or stalemate. Retrying restores the board including clocks, turn, castling rights and en passant target.
- The explanation view can inspect geometric attacks, including pinned attackers and rays through the king's old square.
- The importer reads a FEN and UCI line. Malformed input reports an error instead of crashing or silently changing the position.

The module itself has no UI. Its outputs drive invalid input, idle, selected, promotion pending, check, checkmate and stalemate states. Hint selection, grading, repetition draws and search are outside this module.

## Requirements

Represent standard 8×8 chess as immutable Sendable values shared by watchOS, iOS and the offline validator. Decode and encode six-field FEN, parse and format UCI moves, generate SAN with legal disambiguation and check or mate suffixes. Expose pseudo-legal moves, legal moves, attackers, checks, terminal conditions and reversible transitions.

Never capture a king or expose the moving side's king. Handle double check, pinned pieces, castling rights after rook capture, attacked transit squares, underpromotion, en passant discovered checks, and en passant evasions. A FEN must be structurally valid with plausible material, turn, rights, clocks, kings and en passant metadata. Full retrograde reachability is outside scope.

Use pure Swift without UI, storage or network dependencies. Keep move generation bounded to one ply on device. Measure release perft separately from interactive tests. Aim for ≥90% measured line coverage.
