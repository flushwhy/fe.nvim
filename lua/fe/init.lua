local M = {}
local defaults = {
  executable = "fe",
  completion = true,
  output = "notify",
  project_files = { "fe.yml", ".fe.yaml" },
}
local config = vim.deepcopy(defaults)

function M.setup(opts)
  config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  -- Lists replace defaults rather than merging by numeric index.
  if opts and opts.project_files then
    config.project_files = vim.deepcopy(opts.project_files)
  end
end

function M.config()
  return vim.deepcopy(config)
end

function M.complete(lead, line)
  if not config.completion then return {} end
  if line and line:match("^%s*Fe%s+%S+%s+") then return {} end
  local matches = {}
  for _, name in ipairs({ "build", "check", "preflight", "package", "release" }) do
    if name:sub(1, #lead) == lead then table.insert(matches, name) end
  end
  return matches
end

local function output(result)
  local text = (result.stdout or "") .. (result.stderr or "")
  if text == "" then text = "Fe finished" end
  if config.output == "buffer" then
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(text, "\n", { plain = true }))
    vim.bo[buf].filetype = "feoutput"
    vim.bo[buf].modifiable = false
    vim.cmd("botright split")
    vim.api.nvim_win_set_buf(0, buf)
  else
    vim.notify(text, result.code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
  end
end

function M.run(args)
  local root = vim.fs.root(0, config.project_files)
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
    vim.schedule(function() output(result) end)
  end)
end

return M
