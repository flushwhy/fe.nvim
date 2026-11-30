---@class Fe.Config
---@field executable string
---@field completion boolean
---@field output "notify"|"buffer"
---@field project_files string[]

---@class Fe
local M = {}

---@type Fe.Config
local defaults = {
  executable = "fe",
  completion = true,
  output = "notify",
  project_files = { "fe.yml", ".fe.yaml" },
}

---@type Fe.Config
local config = vim.deepcopy(defaults)

local output_buf ---@type integer?

---@param opts? table<string, any>
function M.setup(opts)
  config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})

  -- Lists replace defaults rather than merging by numeric index.
  if opts and opts.project_files then
    config.project_files = vim.deepcopy(opts.project_files)
  end
end

---@return Fe.Config
function M.config()
  return vim.deepcopy(config)
end

---@param lead string
---@param line? string
---@return string[]
function M.complete(lead, line)
  if not config.completion then
    return {}
  end

  if line and line:match("^%s*Fe%s+%S+%s+") then
    return {}
  end

  local matches = {}
  for _, name in ipairs({ "build", "check", "preflight", "package", "release" }) do
    if name:sub(1, #lead) == lead then
      table.insert(matches, name)
    end
  end

  return matches
end

---@param args string[]
---@param result vim.SystemCompleted
---@return string[]
function M.format_output(args, result)
  local lines = {
    "$ " .. table.concat(vim.list_extend({ config.executable }, args), " "),
    "Exit code: " .. tostring(result.code or "unknown"),
    "",
  }

  local stdout = result.stdout or ""
  local stderr = result.stderr or ""

  if stdout ~= "" then
    table.insert(lines, "[stdout]")
    vim.list_extend(lines, vim.split(stdout, "\n", { plain = true, trimempty = true }))
  end

  if stderr ~= "" then
    if stdout ~= "" then
      table.insert(lines, "")
    end
    table.insert(lines, "[stderr]")
    vim.list_extend(lines, vim.split(stderr, "\n", { plain = true, trimempty = true }))
  end

  if stdout == "" and stderr == "" then
    table.insert(lines, "Fe finished with no output.")
  end

  return lines
end

---@param lines string[]
---@return table[]
function M.parse_quickfix(lines)
  local items = {}

  for _, line in ipairs(lines) do
    local filename, lnum, col, message = line:match("^(.-):(%d+):(%d+):%s*(.*)$")

    if not filename then
      filename, lnum, message = line:match("^(.-):(%d+):%s*(.*)$")
      col = "1"
    end

    if filename and filename ~= "" and message and message ~= "" then
      table.insert(items, {
        filename = filename,
        lnum = tonumber(lnum),
        col = tonumber(col),
        text = message,
      })
    end
  end

  return items
end

---@param lines string[]
local function set_quickfix(lines, title, root)
  local items = M.parse_quickfix(lines)

  if #items > 0 then
    for _, item in ipairs(items) do
      if root and not vim.fs.is_absolute(item.filename) then
        item.filename = vim.fs.joinpath(root, item.filename)
      end
    end

    vim.fn.setqflist({}, "r", {
      title = title,
      items = items,
    })
  end
end

---@return integer
local function get_output_buffer()
  if output_buf and vim.api.nvim_buf_is_valid(output_buf) then
    return output_buf
  end

  local existing = vim.fn.bufnr("Fe Output")
  if existing ~= -1 then
    output_buf = existing
    return output_buf
  end

  output_buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(output_buf, "Fe Output")
  vim.bo[output_buf].buftype = "nofile"
  vim.bo[output_buf].bufhidden = "hide"
  vim.bo[output_buf].swapfile = false
  vim.bo[output_buf].filetype = "feoutput"

  return output_buf
end

---@param args string[]
---@param result vim.SystemCompleted
---@param root? string
function M.show_output(args, result, root)
  local lines = M.format_output(args, result)

  if config.output == "buffer" then
    local buf = get_output_buffer()
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.bo[buf].modifiable = false
    vim.cmd("botright split")
    vim.api.nvim_win_set_buf(0, buf)
  else
    local message = table.concat(lines, "\n")
    vim.notify(message, result.code == 0 and vim.log.levels.INFO or vim.log.levels.ERROR)
  end

  local diagnostic_lines = vim.split(
    (result.stdout or "") .. "\n" .. (result.stderr or ""),
    "\n",
    { plain = true }
  )
  set_quickfix(diagnostic_lines, "Fe " .. table.concat(args, " "), root)
end

---@param args string[]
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
    vim.schedule(function()
      M.show_output(args, result, root)
    end)
  end)
end

function M.open_output()
  local buf = get_output_buffer()
  vim.cmd("botright split")
  vim.api.nvim_win_set_buf(0, buf)
end

function M.open_quickfix()
  vim.cmd("copen")
end

return M
