---
name: verify-event-orders
description: Exhaustive check that rex-status.nvim never leaves a stale status in Rex, over every order in which Neovim 0.12 can deliver TermOpen, TermRequest, TermClose, BufWipeout, and VimLeavePre. Use when changing lua/rex-status.lua, when changing which autocmds it listens to, or when moving to a Neovim version whose terminal event delivery may differ.
---

# Verify event orders

## What it proves

- **Property.** Once a program in `:terminal` has ended, or Neovim has quit, Rex shows no record for it.
- **Harm if broken.** Rex keeps showing `working` or `blocked` for a program that is gone, and the user waits on or acts on a status that is no longer true.
- Also checked on every step: a report from a running program shows in Rex under `nvim<buffer>` or `nvim<buffer>/<id>` right after it is delivered, and a running program's query gets exactly one answer.

## Run it

```sh
nvim --headless --clean -l verification/event-orders.lua
```

It prints `ok: <states> states, ...` and exits 0, or prints `VIOLATION: <what>` with the shortest numbered sequence of events that reaches it and exits 1. It takes about 4 seconds. `nix flake check` runs the same file as the `event-orders` check on the Neovim from `flake.lock`.

## How it works

`verification/event-orders.lua` loads the real `lua/rex-status.lua`, fires the real autocmds with `nvim_exec_autocmds`, and feeds every string the plugin passes to `nvim_ui_send` to a model of Rex: a report sets `records[id] = state`, and `state=clear:id=X` removes `X` and every `X/...`. It explores every order breadth-first and skips states it has seen. A state is the Neovim side, the Rex records, and the plugin's module locals, which it finds by walking the upvalues of `enable()`; the run prints their names after `plugin state tracked in:`.

Neovim rules it follows, read from the Neovim 0.12.6 source (`nix build nixpkgs#neovim-unwrapped.src` at the pinned nixpkgs):

| Rule                                                                                                                                                                                                                                                               | Source                                                                                                      |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------- |
| A delivered OSC 7501 request runs `TermRequest`. Requests of one buffer may arrive in any order, because a request held while scrollback is pending is moved back to the end of the main queue.                                                                    | `src/nvim/terminal.c` `emit_termrequest`, and `multiqueue_move_events` at the end of the terminal refresh   |
| When a program exits, `TermClose` fires and the terminal stays attached to the buffer, so requests still queued can arrive after `TermClose`.                                                                                                                      | `terminal.c` `terminal_close` with `status >= 0`                                                            |
| Wiping the buffer of a running program detaches the terminal, then fires `TermClose`, then `BufWipeout`. Requests still queued are dropped. Wiping after exit fires only `BufWipeout`.                                                                             | `terminal_close` with `status == -1`, and the `buf->terminal == NULL` early return in `emit_termrequest`    |
| Starting a program in the buffer of an exited one fires `TermOpen`. A queued request is matched by buffer number only, so the old program's requests can still arrive. They precede a callback scheduled in `TermOpen`, which precedes the new program's requests. | `src/nvim/eval/funcs.c` `f_jobstart`, `terminal.c` `terminal_open` and `emit_termrequest`                   |
| Quitting fires `VimLeavePre`, then stops the UI before the event queue drains, so anything sent afterwards never reaches Rex.                                                                                                                                      | `src/nvim/main.c` `getout` (`EVENT_VIMLEAVEPRE`) and `os_exit` (`ui_call_stop()` before `event_teardown()`) |

## Bounds and assumptions

- `SCENARIO` in the file: three programs that send a query and two, two, and one reports, one report with its own `id`. Each program may exit or keep running, each buffer may be wiped or not, and Neovim may quit at any point. `RESTARTED` starts a second program in the third buffer once the first has exited. Three buffers let quit happen while buffers are in each plugin state at once.
- Requests of one buffer may arrive in any order. This includes orders Neovim produces rarely, so a violation that needs one is still a real bug.
- Rex is modeled, not run. Its rule that clearing `X` also removes `X/...` was observed with `.claude/skills/verify-rex-status` (`clear-children`).
- Not covered: `plugin/rex-status.lua` and its `REX_BLOCK` guard, whether `msg` and `title` are base64, and the TUI's delivery of `nvim_ui_send`. `.claude/skills/verify-rex-status` covers those in a real Rex pane.
- Neovim's own `nvim.terminal` and `nvim.autoread` autocmds are cleared before the search. The built-in `TermClose` handler throws on the synthetic events, which lack `data.pos`, and slows the run. Neither group handles OSC 7501.

## Does a change touch this

Run it after any change to `lua/rex-status.lua`. Also reread the rules above when `flake.lock` moves Neovim to a new minor version.

If the plugin starts keeping state outside module locals, such as `vim.b`, `vim.g`, or buffer variables, the name will be missing from `plugin state tracked in:` and states that differ would be merged. Add that state to `plugin_state` and `restore_plugin` before trusting a pass.

## Reading a violation

Each step names the program, the event, and whether a request arrived `after its TermClose`. Check the sequence against the rules table.

- Every step is allowed by the rules: the plugin has a real bug. Report the sequence. Do not weaken `violated` or the rules to make it pass.
- A step is not something Neovim can do: the model is wrong. Fix `next_events`, cite the Neovim source in the rules table, and rerun.

## Updating it for an intended change

- New autocmd in the plugin: add the event to `next_events` where Neovim fires it, with its source in the rules table.
- New promise: add it to `violated` or to the event's `apply`, then break the plugin on purpose and confirm the run reports it before you keep the change.

## Known result

At the sync point the run passes with 38400 states and `BufWipeout sent 0 sequences`: in every reachable state the `BufWipeout` handler's `clear` sends nothing, because `TermClose` always comes first and has already cleared the buffer. The handler's only effect is forgetting the buffer's entry.

## Coverage and sync point

- Covers `lua/rex-status.lua`: `M.enable` and its `TermOpen`, `TermRequest`, `TermClose`, `BufWipeout`, and `VimLeavePre` callbacks, `clear`, `nest_under_buffer`, `record_id`, and `send`.
- Last confirmed against `lua/rex-status.lua` with git blob `e7d529c43ed09cd4ab2274211f93d46dbdc427f5`. The blob identifies the file's content, so it stays valid when the commit that added it is squashed or rebased.
- Check for drift with `git rev-parse HEAD:lua/rex-status.lua`. Any other value means the file changed: read `git diff e7d529c43ed09cd4ab2274211f93d46dbdc427f5 HEAD:lua/rex-status.lua`, rerun, confirm the rules and bounds above still describe the code, and only then replace the blob above with the new one.
