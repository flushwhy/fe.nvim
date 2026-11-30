local M = {}
local config = { executable = "fe" }

function M.setup(opts)
  config = vim.tbl_extend("force", config, opts or {})
end

function M.run(args)
  local argv = { config.executable }
  vim.list_extend(argv, args)
  vim.system(argv, { text = true }, function(result)
    vim.schedule(function()
      local output = result.stdout or ""
      if result.stderr and result.stderr ~= "" then
        output = output .. "\n" .. result.stderr
      end
      vim.notify(output ~= "" and output or "Fe finished",
        result.code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
    end)
  end)
end

return M
