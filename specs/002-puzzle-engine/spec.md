# 002 · Puzzle engine

## Player experience

A player opens a daily or practice puzzle offline. The board starts on the player's turn, oriented to that side. The goal is to force mate within the indicated number of moves. A theme highlights the tactic used by the author. A different valid mating line also wins. A player can request a hint, retry, leave and resume after a reply, then inspect Why mate? on the actual final board.

## Contract

- Supply at least 50 original, individually identified puzzles with a normalized FEN, side, difficulty, theme, mate distance, canonical UCI line, alternatives and defensive branches, bilingual hints and explanations, attribution and rights information.
- Support mates in one, two and three, fork, pin, skewer, discovered attack, back rank mate, double check and deflection. Thematic examples are mating studies. Labels describe the featured line, not a requirement to reproduce that line.
- Offline authoring verifies legal play, including underpromotions, and proves mate against every legal defense. Reject duplicate IDs or starting boards, malformed data, mismatched sides, impossible or inflated distances and incomplete proofs. Interpret the first move as the player's move. No implicit previous opponent move.
- The player sees ready, incorrect, opponent reply, solved or load failure. Illegal or unsuccessful moves preserve the board. A hint identifies a playable move on the current line. Retry resets play. Resume replays accepted moves and rejects corrupt history.
- Keep proof search and authoring tools outside the application. Runtime work is bounded by the local catalog, a short line and legal moves at the current position. Return errors for failed loading. No account, external service, engine download or stochastic analysis.
- Why mate? uses the resulting board, never an assumed final position from the canonical route. Explain all checks, escapes, captures and interpositions only where supported by ChessCore.
