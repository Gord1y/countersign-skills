# Step 5: hand down facts, keep builders fast

- **Paste, don't point.** Measurements, inventories, baselines, decisions: into the brief. Paste
  signatures and the 10-40 lines that matter; read those files yourself first. For a fixture or a
  generated file, paste the shape the unit needs, or name the exact line range; never the whole
  file.
- **Name the shape.** Every new type and function with its signature, every user-facing string
  verbatim.
- **Fence the scope.** List test cases exactly and write "Out of scope". "Handle odd shapes" or
  "be defensive" with no list is open-ended by construction. Each brief has one `Files:` line
  inside its slice's globs, and every brief is a file: `units/NN-<slug>.md` in a run folder, else
  `~/.claude/plans/<repo>-<run>-NN.md`.
- **Set a budget**, about 20-30 minutes for a `sonnet` unit. Over 45 honest minutes: split it.
- **One full gate per unit.** Name the fast-loop commands; more than 1 reported gate run is
  flagged in the unit table.
- **Settle review points up front.** Check the brief against what you will check at hand-back: a
  non-obvious constant's reason in the docs, every factual claim in user-facing text, overlap with
  a unit in flight. Each one caught later is a full round trip.
- **No two-phase units.** Sequence a unit after its dependency instead.

## Anti-patterns

- Letting a builder measure what you already know.
- Open-ended briefs with no case list and no budget.
