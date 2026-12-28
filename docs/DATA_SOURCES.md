# Original studies and artwork

Tempo ships 50 original compositions. The pack includes constructed opening patterns, tactical diagrams and endgame studies selected from generated candidate positions. Each has an English and Russian clue and a short lesson for the reference variation. The set includes 21 mates in one, 28 in two and one in three. The seven non-distance entries describe motifs in the reference line. Every goal in this release is checkmate. A different winning tactic also scores.

No chess website database, game archive, commercial artwork or remote engine is required. The chess artwork is drawn for Tempo. The system supplies its own fonts and SF Symbols at runtime.

Every record carries the source `Tempo original` and the project-specific rights identifier `LicenseRef-Tempo-Original`. Rights to the original collection and the accompanying texts remain reserved pending the owner's release decision. This identifier makes no third-party licensing claim. Familiar chess patterns can arise independently in many games.

## Reproduce from the repository root

```sh
swift run --package-path Packages -c release PuzzleTool import \
  Packages/Sources/PuzzleTool/Studies.tsv \
  Packages/Sources/PuzzleKit/Resources/Studies.json
swift run --package-path Packages -c release PuzzleTool verify
swift test --package-path Packages --filter SessionTests
```

The importer is specific to the original pack. It reads UTF-8 lines with eleven tab-separated fields. The header starts with `#`. The columns are ID, six-field FEN, side (`white` or `black`), objective in player moves (1–3), difficulty, theme, preferred first UCI move or `-`, hint in English and Russian, then lesson in English and Russian. The first move belongs to the player. A record beginning with a preceding opponent move would need conversion before use. Do not mix in external data without changing how provenance is recorded.

Import validates the side and checks the requested distance against the shortest forced mate. It rejects duplicate IDs and positions even when counters differ. Output is written atomically after validation. Verification without an argument checks the bundled JSON. Supply an explicit JSON path to check another export.

## Proof model

The authoring executable alternates existential attacking choices and universal legal defenses. A stalemate refutes a line. Each retained defense contains at least one forced continuation. The solver retains every attacking move that wins within the remaining budget, including underpromotions. It orders defenses by longest survival, then UCI. An explicit reference move can lead the root choices. The first branch at each step gives a reproducible principal variation. The verifier regenerates the entire tree and requires equality, catching missing wins, invented moves and missing defenses. No search code links into either app.

The runtime checks structure, IDs and FENs at load time. During play it checks the actual board for immediate mate, looks up the chosen branch and applies one deterministic reply. Resume replays accepted user moves, so reordered defenses or edited studies need new IDs. Why mate? uses the played position rather than the authored lesson.

These are diagram exercises. Local FEN validation does not establish historical reachability from the initial position. Draw claims depending on prior history are outside the drill. Motif labels, difficulty and bilingual lessons are editorial. Proof verification covers the mate goal and legal defenses.
