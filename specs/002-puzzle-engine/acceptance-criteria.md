# Acceptance

- Load the production collection offline and assert at least 50 distinct IDs and positions. Verify all metadata, language variants, goals and categories.
- Rerun the host verifier on the resource. Reconstruct the complete proof to detect omitted defenses, omitted wins, wrong turns, illegal continuations or a non-mate leaf. Check a false distance and a duplicate import fail.
- Play a valid principal line and an alternative. Both finish on a position where ChessCore reports checkmate. A wrong legal move leaves the position and history unchanged. An illegal move is distinct.
- Request a hint before and after an opponent response. Both identify valid continuations. Restore from accepted user moves and compare boards. Reject corrupted paths. Retry from a solved state restores the initial position.
- An absent or broken resource fails safely. The watch target has no dependency on the proof-search executable. Why mate? operates on the played terminal board.

## Local evidence

The release verifier reconstructed the 50 bundled trees (154 attacking choices, 65 defense edges and 115 mate leaves). Eight positions allow multiple first moves. Manual negative CLI checks rejected a side mismatch, an inflated distance, a duplicate diagram with different counters and an omitted defense. The package tests replay the stored branches independently and exercise the interactive session. See [the data guide](../../docs/DATA_SOURCES.md) for reproduction.
