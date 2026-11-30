-- repro/repro.lua starts a clean Neovim environment for reproducing issues.
-- Run from the repository root with: make dev

vim.env.LAZY_STDPATH = ".repro"
load(vim.fn.system("curl -s https://raw.githubusercontent.com/folke/lazy.nvim/main/bootstrap.lua"))()

local plugins = {
  {
    "flushwhy/fe.nvim",
    dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h"),
    lazy = false,
    opts = {},
  },
}

require("lazy.minit").repro({ spec = plugins })

-- Add temporary setup or reproduction steps below.
