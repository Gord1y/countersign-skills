# Step 10: close the run

- Run `"${CLAUDE_SKILL_DIR}/scripts/plan-lint" unfence` from the landing checkout.
- **Only your own builders' worktrees.** A worktree this session did not spawn is never yours to
  clear, unless the user names it.
- If the repo documents a guarded cleanup command, use it (dry run first), and relay every line
  about something it kept.
- Never unlock or remove a locked worktree: the harness holds the lock while a builder runs.
- Run `remove-worktree <path>...`, alone in its Bash call, for each of your builders' worktrees
  still present, and relay every `kept` line with its reason. Removing what it removes needs no
  question.
- For a kept worktree give the user only `remove-worktree <path>` to run once its work is landed,
  never `rm -rf`. Mention that `remove-worktree --landed` sweeps every landed builder worktree,
  clean detached scratch worktree and folder of ignored output, from any session, and that the
  install runs that sweep and `prune-branches` by itself: from `harness-hook` on each session stop,
  at most every 30 minutes, and from the `SessionEnd` hook when a CLI session ends.
- Once a branch is merged or squash-merged on the remote, the next sweep deletes its local branch.
  To do it now, run `prune-branches`, alone in its Bash call: it deletes each local branch whose
  changes are already on a remote branch, which `git branch -d` refuses after a squash.
- Refresh the PR description. When the branch has a PR, or the run's folder already holds a
  `pr.md`, rewrite that `pr.md` draft with `feature-pr-description` over the whole branch,
  including this run's commits. Find the PR with `gh pr view --json number,title`, run as a command
  of its own. Do not edit the PR on GitHub. The closing summary gives the user one ready block of
  exact commands: `git push`, then `gh pr edit <N> --title "<title>" --body-file <path>`, or
  `gh pr create …` when no PR exists. When the user asks to push, push and edit the PR together.
- Never push unprompted.
