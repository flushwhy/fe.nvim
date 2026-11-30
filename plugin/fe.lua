-- Keep the main module lazy-loaded until the command is used.

vim.api.nvim_create_user_command("Fe", function(opts)
  require("fe").run(opts.fargs)
end, {
  nargs = "+",
  complete = function(lead, line)
    return require("fe").complete(lead, line)
  end,
  desc = "Run Fe CLI commands",
})
