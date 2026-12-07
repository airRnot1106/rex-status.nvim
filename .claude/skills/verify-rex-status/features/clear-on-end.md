# Clear on end

When a program's terminal ends, the plugin removes the program's records from Rex, so Rex never shows the status of a program that is gone.

## Sub-features

- `clear-exit`: the records disappear when the program exits.
- `clear-children`: a `nvim<buffer>/<ID>` record exists before exit, so `clear-exit` covers child records.
- `clear-wipe`: the record disappears when the buffer is wiped while the program runs.
- `clear-quit`: every record disappears when Neovim quits.

## How to get to it (user POV)

- Let the program exit, wipe its buffer with `:bwipeout!`, or quit Neovim.

## Driving it with verify-rex-status

- `verify-rex-status check clear-on-end`

## Gotchas

- Wiping the buffer of a running program also ends the program, so `TermClose` clears the record first. `clear-wipe` passes without the plugin's `BufWipeout` handler and does not cover it.
