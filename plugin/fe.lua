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

local builtins = {
  "build",
  "check",
  "preflight",
  "package",
  "release",
  "inspect",
  "doctor",
  "validate",
  "fix",
  "init",
  "watch",
  "sync",
  "clean",
  "pack",
  "export",
  "setup",
  "manifest",
  "changelog",
  "template",
  "add",
  "install",
  "get",
  "update",
  "tui",
  "project",
  "publish",
  "repo",
  "blender",
  "bmp",
  "godot",
  "gumroad",
  "o3de",
  "transcode",
}
for _, name in ipairs(builtins) do
  local action = name
  local command = "Fe" .. action:sub(1, 1):upper() .. action:sub(2)
  vim.api.nvim_create_user_command(command, function(opts)
    local args = { action }
    vim.list_extend(args, opts.fargs)
    require("fe").run(args)
  end, { nargs = "*", desc = "Run Fe " .. action })
end

vim.api.nvim_create_user_command("FeInfo", function()
  require("fe").info()
end, { desc = "Inspect the current Fe project" })
vim.api.nvim_create_user_command("FeOutput", function()
  require("fe").open_output()
end, { desc = "Open the latest Fe output" })
vim.api.nvim_create_user_command("FeQuickfix", function()
  require("fe").open_quickfix()
end, { desc = "Open Fe diagnostics in the quickfix list" })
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
