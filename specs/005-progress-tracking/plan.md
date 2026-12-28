# Plan

1. Keep immutable attempts, calendar logic and selection in ProgressKit with Foundation only. Sanitize counters and duration. Sort on timestamp then UUID to make equal-time ordering reproducible.
2. Build counts in a single traversal after deduplication. Use calendar arithmetic over civil day keys for streaks, including daylight saving transitions.
3. Precompute theme observations and per-puzzle review state. Feed only ID, theme and a difficulty band to the selector.
4. Save via the single writer described in [synchronization](../006-synchronization/spec.md). Derive summaries on snapshot or day changes. Test the algorithm with explicit dates and time zones.
