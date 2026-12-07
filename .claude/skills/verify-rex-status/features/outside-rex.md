# Outside Rex

When Neovim does not run inside Rex, the plugin stays off. Programs in `:terminal` get no answer to their query, as in plain Neovim, and nothing is forwarded.

## Sub-features

- `outside-no-answer`: the program receives no answer to its query.
- `outside-no-forward`: Rex shows no record.
- `outside-report-arrived`: the report reached Neovim, so `outside-no-forward` tested the plugin and not a silent program.

## How to get to it (user POV)

- Start Neovim in a terminal other than Rex.

## Driving it with verify-rex-status

- `verify-rex-status check outside-rex`. It launches Neovim with `REX_BLOCK` removed.

## Gotchas

- None beyond the check.
