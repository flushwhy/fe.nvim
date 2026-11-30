# fe.nvim

Neovim integration for the `fe` CLI. Fe owns project configuration and execution; this plugin only forwards commands.

## Setup

```lua
require('fe').setup({ executable = 'fe' })
```

Use `:Fe build`, `:Fe check`, or `:Fe preflight`. Arguments are forwarded without a shell. Requires Neovim 0.10+ and Fe on PATH.

Template: https://github.com/greggh/neovim-plugin-template
