-- Keep the main module lazy-loaded until a Fe command is used.

vim.api.nvim_create_user_command("Fe", function(opts)
  local fe = require("fe")
  if #opts.fargs == 0 then
    fe.info()
    return
  end
  fe.run(opts.fargs)
end, {
  nargs = "*",
  complete = function(lead, line)
    return require("fe").complete(lead, line)
  end,
  desc = "Run Fe CLI commands or show project information",
})

for _, name in ipairs({ "build", "check", "preflight", "package", "release" }) do
  local action = name
  local command = "Fe" .. action:sub(1, 1):upper() .. action:sub(2)

  vim.api.nvim_create_user_command(command, function(opts)
    local args = { action }
    vim.list_extend(args, opts.fargs)
    require("fe").run(args)
  end, {
    nargs = "*",
    desc = "Run Fe " .. action,
  })
end

vim.api.nvim_create_user_command("FeInfo", function()
  require("fe").info()
end, {
  desc = "Show Fe project and executable information",
})

vim.api.nvim_create_user_command("FeOutput", function()
  require("fe").open_output()
end, {
  desc = "Open the latest Fe output",
})

vim.api.nvim_create_user_command("FeQuickfix", function()
  require("fe").open_quickfix()
end, {
  desc = "Open Fe diagnostics in the quickfix list",
})

vim.api.nvim_create_user_command("FeWorkflow", function(opts)
  require("fe").workflow(opts.args)
end, {
  nargs = 1,
  complete = function(lead)
    local matches = {}
    for name in pairs(require("fe").config().workflows) do
      if name:sub(1, #lead) == lead then
        table.insert(matches, name)
      end
    end
    table.sort(matches)
    return matches
  end,
  desc = "Run a configured Fe workflow",
})
