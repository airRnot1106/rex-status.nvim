# rex-status.nvim

Surface program statuses from Neovim's `:terminal` into Rex.

Rex uses the Program Status Protocol (OSC 7501) to display status updates in its tabs and notifications. When a program starts, it queries the terminal via OSC 7501 and only reports its status if it receives a response. While programs like Claude Code support this protocol, Neovim's `:terminal` does not respond to these queries, preventing status reports from reaching Rex. rex-status.nvim bridges this gap by intercepting the queries, responding on Rex's behalf, and forwarding reports back to the host Rex terminal.

> [!WARNING]
> This project is under active development and not yet stable. Breaking changes may occur without notice.

## Features

- Works with any OSC 7501-compliant program (e.g., Claude Code via [nvim-aibo](https://github.com/lambdalisue/nvim-aibo))
- Tracks each terminal buffer independently, preventing multiple programs within the same Neovim instance from overwriting each other
- Automatically clears status updates when the process exits, the buffer is deleted/wiped, or Neovim quits
- No-op when running outside of Rex

## Requirements

- Neovim 0.12 (requires `nvim_ui_send()`)
- Running inside Rex (relies on the `$REX_BLOCK` environment variable)

## Installation

Using [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "airRnot1106/rex-status.nvim",
  lazy = false,
}
```

This plugin takes no configuration options. **Do not lazy-load it.** If a program starts before the plugin is loaded, it won't receive a handshake response and won't report its status.

## Usage

Simply run a program inside `:terminal` within Rex. The status will automatically appear in the active Rex pane.

Each report is assigned a record ID of `nvim<buffer_number>`. Sub-reports with their own IDs are mapped to `nvim<buffer_number>/<ID>`, which Rex displays nested under the parent buffer's record.

## Development

```sh
nix develop                               # Enter shell and install pre-commit hook (treefmt)
nix flake check                           # Run tests and formatting checks
nix fmt                                   # Format files in place
nvim --headless --clean -l tests/run.lua  # Run test suite
```
