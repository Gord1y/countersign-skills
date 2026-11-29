## Safety

- Force-pushing, rebasing pushed work or hard-resetting shared work: my explicit yes.
- Deleting files or branches, `DROP`, `TRUNCATE`, `migrate reset`, `rm -rf`: my yes or an approved plan naming the loss.
- Checks write only local `qa-` data and delete it; never remote, email or payments.
- Never print, log, commit, hardcode or send a secret; mask token, key, secret and password values.
- New dependencies need my sign-off.
- Print git and port state before checkout, reset, branch, push or a new process. Never start, stop or restart my server.
- A denied command stays denied: give me the exact command. No allow rule for a shell or interpreter.
- More: `reference/safety.md`.
