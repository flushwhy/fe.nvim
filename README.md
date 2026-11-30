# fe.nvim

A small Neovim interface for the [Fe](https://github.com/flushwhy/fe) CLI.

Fe remains responsible for project configuration, build steps, checks, packaging, and releases. This plugin discovers the project configuration and forwards your command-line arguments to Fe directly — it does not introduce another project format or execution layer.

Requires **Neovim 0.10+** and the **Fe CLI** on your `PATH`.

## Setup

Install with your plugin manager. For example, with lazy.nvim:

```lua
{
  "flushwhy/fe.nvim",
  opts = {},
}
```

Or configure it directly:

```lua
require("fe").setup({
  executable = "fe",
})
```

All options are optional. The defaults work when Fe is available on your `PATH`.

## Commands

Run Fe commands from a project containing a recognized Fe configuration file:

```vim
:Fe build
:Fe check
:Fe preflight
:Fe package
:Fe release
```

Shortcuts are also available:

```vim
:FeBuild
:FeCheck
:FePreflight
:FePackage
:FeRelease
```

Both forms accept additional arguments, which are passed to Fe as separate arguments. The plugin does not invoke a shell.

- `:Fe` or `:FeInfo` shows the detected project root and whether the Fe executable is available.
- `:FeOutput` opens the latest command output.
- `:FeQuickfix` opens diagnostics from the latest command in the quickfix window.
- `:FeWorkflow <name>` runs a configured sequence of Fe commands.

Fe runs asynchronously. Complete stdout and stderr are always saved in the reusable `Fe Output` buffer. Notifications are configurable and use Neovim’s native `vim.notify` (so they also work with `nvim-notify` when it replaces `vim.notify`). Set `output = "buffer"` to open the output buffer automatically after each run; notification preferences are independent of output display.

Diagnostic lines in `file:line:column: message` or `file:line: message` format are added to Neovim's quickfix list. Relative paths are resolved from the detected Fe project root. Each run replaces the previous Fe quickfix entries, including when the new run has no diagnostics.

## Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `executable` | `"fe"` | Fe executable or path to it |
| `completion` | `true` | Complete known Fe commands |
| `output` | `"notify"` | Show a notification or open the output buffer |
| `project_files` | `{ "fe.yml", ".fe.yaml" }` | Files used to locate the project root |
| `commands` | `{}` | Register additional named Fe command shortcuts |
| `workflows` | `{}` | Register named sequences of Fe commands |
| `notifications.enabled` | `true` | Enable Fe notifications |
| `notifications.events` | see below | Choose which events produce notifications |

Example:

```lua
require("fe").setup({
  executable = "/path/to/fe",
  output = "buffer",
  project_files = { "fe.yml", "custom-fe.yml" },
})
```

Options you omit keep their defaults. Supplying `project_files` replaces the default list.

Notification events default to:

| Event | Default | Description |
|-------|---------|-------------|
| `build_started` | `false` | A build has started |
| `build_success` | `true` | A build completed successfully |
| `build_failed` | `true` | A build failed |
| `check_complete` | `true` | A check finished, whether it passed or failed |
| `command_success` | `false` | Another Fe command succeeded |
| `command_failed` | `true` | Another Fe command failed |

For example, to enable a notification when a build starts and keep failures visible:

```lua
require("fe").setup({
  notifications = {
    events = {
      build_started = true,
      build_success = true,
      build_failed = true,
    },
  },
})
```

Unspecified event preferences keep their defaults. Set `notifications.enabled = false` to turn all Fe notifications off. No notification plugin is required; if you already use `nvim-notify`, Fe uses it through `vim.notify` automatically.



## Custom commands

You can add shortcuts for Fe commands without changing the plugin. Define them in `setup()`:

```lua
require("fe").setup({
  commands = {
    docs = { "check", "--docs" },
    release_preview = { "release", "--dry-run" },
  },
})
```

This creates `:FeDocs` and `:FeReleasePreview`. Any arguments you pass after the shortcut are appended to its preset arguments, so `:FeDocs --strict` runs `fe check --docs --strict`.

You can also register a shortcut later:

```lua
require("fe").register_command("docs", { "check", "--docs" })
```

Names must start with a letter and contain only letters, numbers, or underscores. Built-in names such as `build`, `check`, and `release` are reserved. Custom shortcuts are just argument presets: Fe still owns the actual command behavior.

## Workflows

Workflows run Fe commands in order and stop when a command fails:

```lua
require("fe").setup({
  workflows = {
    verify = {
      { "build" },
      { "check" },
    },
    release_preview = {
      { "preflight" },
      { "package", "--dry-run" },
    },
  },
})
```

Run one with `:FeWorkflow verify`. Workflow steps use the same argument format as `:Fe`; Fe remains responsible for each command's behavior.

## Development

The project uses the same lightweight workflow as [customrss.nvim](https://github.com/flushwhy/customrss.nvim).

| Command | Description |
|---------|-------------|
| `make test` | Run the test suite |
| `make test-one MODULE=fe` | Run `tests/fe_spec.lua` |
| `make lint` | Check Lua formatting with StyLua |
| `make format` | Format Lua files |
| `make typecheck` | Run lua-language-server diagnostics |
| `make check` | Run lint, typecheck, and tests |
| `make dev` | Start a clean reproduction environment |
| `make clean` | Remove local test and repro data |

Tests use [mini.test](https://github.com/echasnovski/mini.test), bootstrapped through [lazy.minit](https://github.com/folke/lazy.nvim). The first test run downloads the test dependencies into the ignored `.tests/` directory.

### Requirements

- Neovim 0.10+
- [StyLua](https://github.com/JohnnyMorganz/StyLua) for formatting
- [lua-language-server](https://github.com/LuaLS/lua-language-server) for type checking
- Network access on the first test run to bootstrap lazy.nvim and mini.test

## License

MIT
