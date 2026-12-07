# Late reports

Neovim can deliver a program's last report after the terminal already closed, when the program printed a lot just before exiting. The plugin drops such a report, so it never leaves a status in Rex that nothing will clear.

## Sub-features

- `late-drop`: Rex shows no record for 4 seconds after the program exits.
- `late-exercised`: the report reached Neovim after `TermClose`, so `late-drop` tested the late path.

## How to get to it (user POV)

- A program prints many lines, reports its status, and exits at once.

## Driving it with verify-rex-status

- `verify-rex-status check late-reports`

## Gotchas

- None beyond the check.
