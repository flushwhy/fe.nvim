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

Run Fe commands from a configured project, or use project-independent commands such as `doctor`, `init`, `template`, and `update` from any directory:

```vim
:Fe build
:Fe check
:Fe preflight
:Fe package
:Fe release
:Fe doctor
:Fe project status --json
```

Shortcuts are available for the CLI command set:

```vim
:FeBuild
:FeCheck
:FeDoctor
:FeProject
:FeRelease
```

The wrappers pass their arguments to Fe without invoking a shell. Commands that need a project run from its detected root; project-independent commands run from the current buffer directory (or Neovim's working directory).

- `:Fe` or `:FeInfo` tries `fe project status --json`, then `fe inspect --json`, and finally plain `fe inspect`.
- `:FeOutput` opens the latest command output.
- `:FeQuickfix` opens diagnostics from the latest command in the quickfix window.
- `:FeWorkflow {name}` runs a configured workflow in order and stops after the first failed step.
- `:checkhealth fe` checks the executable, supported JSON inspection modes, project discovery, and `fe validate` when a project is configured.

The plugin prefers `.fe.yaml` and keeps `fe.yml` as a secondary discovery fallback. When it discovers a non-default config file, it passes Fe's global `--config` option and keeps the process working directory at the project root.

Fe runs asynchronously. Complete stdout and stderr are saved in the reusable `Fe Output` buffer. Notifications use Neovim's native `vim.notify`. Set `output = "buffer"` to open the output buffer automatically after each run.

JSON diagnostics are decoded into quickfix entries when a payload contains file locations. Plain `file:line:column: message` and `file:line: message` output remains supported for streaming commands such as `fe check`.

## Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `executable` | `"fe"` | Fe executable or path to it |
| `completion` | `true` | Complete known Fe commands |
| `output` | `"notify"` | Show a notification or open the output buffer |
| `project_files` | `{ ".fe.yaml", "fe.yml" }` | Files used to locate the project root, in priority order |
| `commands` | `{}` | Register additional named Fe command shortcuts |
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
| `doctor_failed`, `preflight_failed`, `validate_failed` | `true` | A diagnostic or validation command failed |
| `package_failed`, `release_failed`, `project_failed`, `publish_failed`, `repo_failed` | `true` | A packaging, release, project, publish, or repository command failed |
| Matching `*_success` events | `false` | Successful outcomes for those command groups |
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
    check_sources = { "check", "src" },
    release_preview = { "release", "--dry-run" },
  },
})
```

This creates `:FeCheckSources` and `:FeReleasePreview`. Any arguments you pass after the shortcut are appended to its preset arguments, so `:FeCheckSources tests` runs `fe check src tests`.

You can also register a shortcut later:

```lua
require("fe").register_command("check_sources", { "check", "src" })
```

Names must start with a letter and contain only letters, numbers, or underscores. Built-in Fe command names are reserved. Custom shortcuts are just argument presets: Fe still owns the actual command behavior.

## Workflows

Workflows are an optional list of Fe command argument lists. They run sequentially and stop when a command fails:

```lua
require("fe").setup({
  workflows = {
    verify = {
      { "validate" },
      { "doctor" },
      { "check" },
      { "build", "--dry-run" },
    },
  },
})
```

Run the sequence with `:FeWorkflow verify`. Each step uses the same project-root discovery and configuration-file handling as a normal command. Workflows are orchestration only; Fe remains responsible for each command.

## YAML schema validation

Fe master includes `schemas/fe.schema.json`. If you use `yaml-language-server`, add this optional modeline to the top of `.fe.yaml`:

```yaml
# yaml-language-server: $schema=https://raw.githubusercontent.com/flushwhy/fe/master/schemas/fe.schema.json
```

This enables editor-side YAML validation and completion when the language server is installed. It is not required by fe.nvim or by the Fe CLI.

## Fe CLI compatibility

| Capability | Fe v0.9.2 | Fe master |
|---|---|---|
| Plain `fe inspect` project information | Yes | Yes |
| `fe project status --json` | Fallback | Yes |
| `fe inspect --json` | Fallback | Yes |
| Structured JSON output for `doctor --json`, `preflight --json`, `build --dry-run --json`, and `release --dry-run --json` | Not assumed | Yes |

The plugin tries the master JSON inspection interfaces and falls back to plain `fe inspect` when the installed CLI is v0.9.2 or JSON output is unsupported. The health check reports the Fe version when the CLI exposes it through project-status JSON; older builds without a local version-reporting interface are reported as unknown rather than guessed.

Command wrappers and completion cover the combined v0.9.2 and master command set. They do not guarantee that every command exists in every installed Fe version; Fe's own help output remains authoritative. The `--config` flag is a persistent Fe CLI flag and is used only for a discovered non-default config file.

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
