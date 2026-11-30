# Contributing to fe.nvim

Thanks for helping improve fe.nvim!

## Getting started

1. Read the [README](README.md).
2. Install Neovim 0.10 or newer, StyLua, and lua-language-server.
3. Run `make check` before opening a pull request.

The first test run bootstraps its test dependencies into `.tests/`.

## Make targets

| Target | Description |
|--------|-------------|
| `make test` | Run all tests |
| `make test-one MODULE=fe` | Run `tests/fe_spec.lua` |
| `make lint` | Check formatting with StyLua |
| `make format` | Format Lua files |
| `make typecheck` | Run lua-language-server diagnostics |
| `make check` | Run lint, typecheck, and tests |
| `make dev` | Start a clean reproduction environment |
| `make clean` | Remove local test and repro data |

## Changes

- Keep Fe as the source of truth for project configuration and execution.
- Keep the Neovim plugin small; avoid duplicating Fe CLI behavior.
- Add or update tests when behavior changes.
- Update the README when user-facing options or commands change.
- Run `make format` and `make check` before submitting.

## Pull requests

Use a focused branch and a clear commit message. Explain what changed, why it is needed, and how you tested it.

Conventional commit prefixes are welcome:

- `feat:` new functionality
- `fix:` bug fixes
- `docs:` documentation
- `test:` test changes
- `refactor:` internal improvements

Thanks!
