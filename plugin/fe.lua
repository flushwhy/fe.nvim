vim.api.nvim_create_user_command("Fe", function(opts)
  require("fe").run(opts.fargs)
end, { nargs = "+", desc = "Run Fe CLI" })
