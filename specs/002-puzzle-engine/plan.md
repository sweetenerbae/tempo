# Delivery plan

1. Bind PuzzleKit values to ChessCore UCI, Position and Side. Store a Codable proof tree with separate moves for each legal defensive choice. Stable ordering fixes the authored principal variation and the in-app reply.
2. Build a host executable for import, search and verification. On an attacking turn collect every winning move. On a defending turn require every legal move to lose. Treat stalemate and exhausted depth as failure. Check shortest distance separately. Compare the rebuilt proof with the stored one.
3. Compose original positions, run the compiler in release mode and bundle the output as SwiftPM resources. Keep source records and reproduction commands with the tool.
4. Implement a small Sendable session. Check user moves against the tree, reapply on the local board and play a deterministic reply. Save the user path so an interrupted drill can be reconstructed without serializing derived state.
5. Exercise the package on the host. Connect both apps to the same API. Keep UI language, attempt recording, timing and Why mate? presentation outside PuzzleKit.
