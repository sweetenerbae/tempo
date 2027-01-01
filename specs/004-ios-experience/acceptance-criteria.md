# Phone companion · acceptance-criteria

Release checks

- First launch shows zero solves.
- Play an incorrect and correct move and inspect Why mate.
- Compare week, month and quarter after practice.
- Relaunch and inspect settings and session restoration.
- Disable demo and confirm the original log survives.
- Count only active time in a timed practice. At 60 seconds, hints, retry, pause and moves must all commit exactly one timeout. A completed timed run starts its retry with a fresh UUID.
- Keep the selected set through a timeout retry. A widget link for the same unfinished puzzle preserves its line.
- Entering and leaving demo preserves the real bookmark. A stale demo callback must never create a real attempt.
