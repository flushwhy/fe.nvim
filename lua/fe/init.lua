local M = {}
local config = { executable = "fe" }

function M.setup(opts)
  config = vim.tbl_extend("force", config, opts or {})
end

function M.run(args)
  local root = vim.fs.root(0, { "fe.yml", ".fe.yaml" })
  if not root then
    vim.notify("Fe: no project configuration found", vim.log.levels.ERROR)
    return
  end
  if vim.fn.executable(config.executable) ~= 1 then
    vim.notify("Fe: executable not found: " .. config.executable, vim.log.levels.ERROR)
    return
  end
  local argv = { config.executable }
  vim.list_extend(argv, args)
  vim.system(argv, { cwd = root, text = true }, function(result)
    vim.schedule(function()
      local output = (result.stdout or "") .. (result.stderr or "")
      vim.notify(output ~= "" and output or "Fe finished",
        result.code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
    end)
  end)
end

return M
