# Forward status

A program in Neovim's `:terminal` asks whether the terminal supports OSC 7501, gets an answer from the plugin, and its status reports appear in Rex on the pane that runs Neovim.

## Sub-features

- `forward-answer`: the program receives the 80-byte answer listing the states and kinds Rex supports.
- `forward-report`: a report appears in Rex with the record ID `nvim<buffer>`.
- `forward-nested-id`: a report with its own ID appears as `nvim<buffer>/<ID>`.
- `forward-several`: two terminals in one Neovim keep separate records.
- `forward-claude`: Claude Code's own status appears. Runs only with `--claude`.

## How to get to it (user POV)

- Start a program that speaks OSC 7501, such as Claude Code, with `:terminal` or nvim-aibo inside Neovim inside Rex.

## Driving it with verify-rex-status

- `verify-rex-status check forward-status`, plus `--claude` for `forward-claude`.

## Gotchas

- `forward-claude` waits up to 30 seconds. On the first start in a checkout Claude Code shows `blocked` with `trust this folder`, which still passes.
