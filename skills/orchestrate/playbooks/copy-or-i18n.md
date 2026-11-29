# copy-or-i18n

Strings added, changed or translated, every change inside the message catalogs. It ends in a PR
with the translation check green.

Copy these steps into the todo list. A skipped step stays as `skip: <reason>`.

1. **restate**: the `Goal:` line.
2. **build**: `i18n-translate`; one commit per task. No plan when no question is load-bearing.
3. **prove**: `gate`, which runs the repo's scoped i18n line when one exists. A diff that touches a
   file outside the catalogs switches to `ui-change`; log a `call` row.
4. **knowledge**: `skip: catalog-only`.
5. **review**: `skip: catalog-only`.
6. **walkthrough and QA**: `skip: catalog-only`.
7. **pr**: `feature-pr-description` writes `pr.md`; give the push commands.
8. **clickup**: `skip: no ClickUp task` until a task id is known.
9. **retro**: `retro` after a correction, failed gate, revert or parked unit, else
   `skip: clean run`.
