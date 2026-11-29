# When a builder parks or fails

Read this when a hand-back reports a gap that stopped the builder, or a unit fails.

## A parked unit

A parked unit is a brief with a gap, not a failed attempt, and doesn't use the retry. If the
plan's defaults or the reversible-call rule settle it, decide, fold the answer into the brief and
respawn. If it is load-bearing, mark it parked and write a `parked` row in the decision log
(`plan-contract.md`) with the question, options and your recommendation; units depending on it
park too; the rest of the run finishes, and it all goes to the user as ❓ in the closing summary.

Respawn, don't resume: a builder that stops without changes has its worktree removed by the
harness, so a resumed one finds none.

## A deviation

A builder that meets a product-visible decision, or needs a file outside its slice, stops and
reports. You never decide it and never ask the user mid-run: park that slice with a `parked` row,
land the rest, and put the question in the closing summary. When `land-worktree --files` refuses
a file, treat it the same way (`orchestrator-mode.md` Step 8).

## Edits done, tooling blocked

A builder whose diff is complete but whose install or gate the sandbox or auto mode stopped has
not failed. Verify the hand-back as Step 7 says, reading the whole diff, land it, and let Step 8's
gate cover it; record `tooling blocked` and the gate runs as 0 in the unit table. Use the retry
only when the diff itself falls short of the brief.

## A stuck or over-budget builder

Past twice its budget, stop the builder with `TaskStop`. A message through `SendMessage` does not
stop a running agent. Then note why and re-brief a smaller unit.

## A failed unit

**One corrected retry, then park it.** The retry is a fresh agent with the brief plus the prior
hand-back, and the brief names exactly what went wrong and fixes the fact the builder got wrong.
A second failure parks the unit with both attempts in the closing summary. Don't finish it
yourself, don't retry a third time; the other units still land. The top tier is never automatic:
only after two failed runs may the user rerun a parked unit on it.
