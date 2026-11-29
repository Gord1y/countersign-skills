# Step 7: verify the hand-back

```bash
git -C <worktree> log -1 --oneline    # the base: a commit on the working branch
git -C <worktree> status --short      # exactly the unit's files, nothing stray
git -C <worktree> diff                # read it before landing, not after
```

`git diff` does not show new files: read each `??` file from the status whole, since
`land-worktree` lands it too. A builder's claims about repo state are unverified until checked.

Every unit over about 300 changed lines, new files included, gets a `reviewer` before it lands;
size it from `git -C <worktree> diff --stat` plus the `??` files. Spawn `reviewer`
(`agents/reviewer.md`) with `model: "sonnet"` and `effort: "high"`, the worktree path and the
brief's path. Read its findings and `git -C <worktree> diff --stat` instead of the whole diff, and
open only the files a finding names. Where no `reviewer` agent is installed, run
`thorough-diff-review` yourself on `git -C <worktree> diff` and change nothing.

## When a builder parks or fails

Read `references/exceptions.md`: a parked unit, a failed one and one whose tooling alone was
blocked take different paths, and you never finish a unit's edits yourself.

## Anti-patterns

- Trusting a builder's account of repo state instead of its base and diff.
