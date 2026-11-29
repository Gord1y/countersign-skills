# Work in another repo

Read this when an issue or a unit belongs to a repo other than the current one.

Work in another repo the user develops runs in a new T3 thread in that repo's project, started
without asking the user: `t3_thread_launch` with its `projectId`, on its main checkout or a
worktree, on Claude, with a builder brief. `delegate_task` runs only in the current thread's
project, and the write hook refuses paths outside the current repo, so neither reaches the other
repo. The launching session reviews the result and commits it there.

Another team's repo still gets only a note for that team: a verified brief of what is wrong,
where, and the fix.
