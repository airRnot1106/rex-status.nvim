---
name: verify-rex-status
description: Verify rex-status.nvim end to end in a real Rex pane. Runs a clean Neovim that loads this checkout inside a dedicated Rex session, drives OSC 7501 programs in :terminal, and asserts what Rex recorded with `rex block call program_status`. Use after changing lua/ or plugin/, or when asked to prove the plugin works in Rex.
---

# Verify rex-status.nvim

Run from the repository root:

```sh
.claude/skills/verify-rex-status/scripts/verify-rex-status check            # every feature
.claude/skills/verify-rex-status/scripts/verify-rex-status check clear-on-end
.claude/skills/verify-rex-status/scripts/verify-rex-status check --claude   # also start the real Claude Code
```

`check` launches a fresh run per feature, prints `PASS` or `FAIL` per sub-feature ID from [`features/`](features/README.md), cleans up, and exits non-zero on any failure. Evidence stays in `.verify/evidence/<run id>/`. Run the script with no arguments for the manual subcommands.

- `tests/run.lua` replaces `nvim_ui_send`, so it never proves what Rex receives. Only `check` does.
- `emit-status` stands in for Claude Code. When a change touches the query answer, run `check forward-status --claude` once. Claude Code spends tokens only after a prompt; the check sends none.
- Never kill Rex or Neovim by process name. The user runs both. `cleanup` kills only the session its run created.
