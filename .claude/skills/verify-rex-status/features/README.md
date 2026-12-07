# rex-status.nvim verification map

Each file describes one user-visible behavior. Its sub-feature IDs are the `PASS` and `FAIL` lines of `verify-rex-status check <feature>`, implemented as `journey_<feature>` in [`../scripts/verify-rex-status`](../scripts/verify-rex-status). A new behavior gets a file here and a journey there.

Each file has an H1, one paragraph, and the H2s `Sub-features`, `How to get to it (user POV)`, `Driving it with verify-rex-status`, and `Gotchas`.

- [Forward status](./forward-status.md): the query answer, forwarding, record IDs, and several terminals.
- [Clear on end](./clear-on-end.md): clearing a record on exit, wipe, and quit.
- [Late reports](./late-reports.md): reports Neovim delivers after the terminal closed.
- [Outside Rex](./outside-rex.md): Neovim without `REX_BLOCK`.
