# Step 9: QA the run, then leave a walkthrough

Once the gate is green, prove the composed run works in the running product. The batches were
checked one by one in Step 8; this pass covers what they could not. Its folder is
`writeups/changes/<date>-<run>/`, resolved from the main checkout as `qa-tester` resolves it.

1. **QA and the walkthrough, in one spawn.** Spawn `qa` (`agents/qa.md`) with `model: "sonnet"`
   and `effort: "medium"`. Its prompt gives what changed, unit by unit; the surfaces each touched;
   the batch verdicts and their `results.md` paths; the cases to run now (those that cross
   batches, every case still BLOCKED, and one smoke pass per touched surface); the run name; the
   folder; and whether to write the walkthrough, as the Repo fact says: `always`, `when UI changed`
   (a web, native, mobile or game surface changed), or `off`. It preloads `qa-tester` and loads
   `walkthrough` when it writes one, so screenshots and logs stay in its context and only its
   report reaches yours. It
   exercises the main checkout, which the user's servers serve. A check that starts a server, such
   as serving a worktree, is yours: `qa` never starts or stops one, and a subagent's shell returns
   to the main checkout on every call.
2. **Fix what it finds.** All FAIL cases go into one fix unit with their repros, on the normal path
   (brief, builder, land, commit, gate). Then a second `qa` spawn re-runs those cases and updates
   the walkthrough. A case that still fails goes to the closing summary as ❌. A BLOCKED case (a
   server down, a missing tool) is never a pass: it goes to the summary with what unblocks it.
   Record these verdicts as Step 8 does.

Where no `qa` agent is installed, invoke `qa-tester` with the same scope (it runs forked), then
`walkthrough`.

**A surface you can't launch** (a native app when the sandbox blocks `open`, a device you don't
have) is never skipped silently. QA every surface you can reach. For that one, the closing summary
lists the exact checks for the user, each with what to look for, and its cases count as BLOCKED,
never passed.

**The one skip.** A small fix the user can check at a glance (a copy change, a one-line config)
skips the batch checks and this step. The closing summary then names the exact check: the page,
request or command, and what to look for. A run no surface can observe (a refactor with no behaviour change, CI, docs) has
nothing to QA; the summary says so.
