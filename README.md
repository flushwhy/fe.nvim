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

Fe runs asynchronously. Complete stdout and stderr are always saved in the reusable `Fe Output` buffer. By default, a short notification reports success or failure; set `output = "buffer"` to open the output buffer automatically after each run.

Diagnostic lines in `file:line:column: message` or `file:line: message` format are added to Neovim's quickfix list. Relative paths are resolved from the detected Fe project root. Each run replaces the previous Fe quickfix entries, including when the new run has no diagnostics.

## Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `executable` | `"fe"` | Fe executable or path to it |
| `completion` | `true` | Complete known Fe commands |
| `output` | `"notify"` | Show a notification or open the output buffer |
| `project_files` | `{ "fe.yml", ".fe.yaml" }` | Files used to locate the project root |

Example:

```lua
require("fe").setup({
  executable = "/path/to/fe",
  output = "buffer",
  project_files = { "fe.yml", "custom-fe.yml" },
})
```

Options you omit keep their defaults. Supplying `project_files` replaces the default list.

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
