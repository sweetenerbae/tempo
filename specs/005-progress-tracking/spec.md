# Progress and practice selection

A learner solves a puzzle on a commute, uses hints or retries a wrong move, then returns that evening. Today, Progress and review must agree on what happened without an account. Each completed or abandoned run has a stable UUID, puzzle ID, theme, absolute timestamp, local offset, active seconds, hints, mistakes and outcome. Local day keys use Gregorian dates at the offset when the run ended. Changing time zones preserves the day earned.

A solved run counts toward the daily goal. Only an unassisted first-pass solve counts toward accuracy. Unsolved runs count in the denominator. The active streak can end today or yesterday. Days without any solves break a streak. Multiple solves on one date earn one day. An empty history shows zeros and no theme rankings. Trends derive from the same events as lifetime totals.

The offline selector prefers due mistakes, under-practised themes and difficulty suited to observed performance. It rewards accuracy and speed and penalizes hints and errors. A failed or assisted run enters review. Clean repetitions progressively lengthen the interval. Use a deterministic ordering for ties. Never present these signals as a chess rating. Scoring one candidate must not scan the full history.

Storage errors must leave the previous successful snapshot visible with an error state. Demo data stays isolated. A repeated event must not inflate counts. Preserve two distinct attempts at the same instant.
