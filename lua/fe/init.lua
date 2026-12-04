---@class Fe.Config
---@field executable string
---@field completion boolean
---@field output "notify"|"buffer"
---@field project_files string[]
---@field notifications Fe.Notifications
---@field commands table<string, string[]>
---@field workflows table<string, string[][]>

---@class Fe.Notifications
---@field enabled boolean
---@field events table<string, boolean>

---@class Fe
local M = {}

---@type Fe.Config
local defaults = {
  executable = "fe",
  completion = true,
  output = "notify",
  project_files = { "fe.yml", ".fe.yaml" },
  commands = {},
  workflows = {},
  notifications = {
    enabled = true,
    events = {
      build_started = false,
      build_success = true,
      build_failed = true,
      check_complete = true,
      command_success = false,
      command_failed = true,
    },
  },
}

---@type Fe.Config
local config = vim.deepcopy(defaults)

local output_buf ---@type integer?
local custom_commands = {}

---@param name string
---@return string
function M.custom_command_name(name)
  local parts = vim.split(name, "_", { plain = true, trimempty = true })
  for index, part in ipairs(parts) do
    parts[index] = part:sub(1, 1):upper() .. part:sub(2)
  end
  return "Fe" .. table.concat(parts)
end

---@return table<string, string[]>
function M.custom_commands()
  return vim.deepcopy(custom_commands)
end

---@param name string
---@param args string[]
function M.register_command(name, args)
  assert(
    type(name) == "string" and name:match("^[%a][%w_]*$"),
    "fe.nvim: custom command names must start with a letter and contain only letters, numbers, or underscores"
  )
  assert(type(args) == "table", "fe.nvim: custom command arguments must be a list of strings")

  for _, arg in ipairs(args) do
    assert(type(arg) == "string", "fe.nvim: custom command arguments must contain only strings")
  end

  local reserved = {
    build = true,
    check = true,
    preflight = true,
    package = true,
    release = true,
    info = true,
    output = true,
    quickfix = true,
  }
  assert(not reserved[name:lower()], "fe.nvim: custom command name is reserved: " .. name)

  local command = M.custom_command_name(name)
  assert(not vim.api.nvim_get_commands({})[command], "fe.nvim: command already exists: " .. command)

  custom_commands[name] = vim.deepcopy(args)
  vim.api.nvim_create_user_command(command, function(opts)
    local command_args = vim.deepcopy(custom_commands[name])
    vim.list_extend(command_args, opts.fargs)
    M.run(command_args)
  end, {
    nargs = "*",
    desc = "Run custom Fe command: " .. name,
  })
end

local function register_configured_commands(commands)
  assert(type(commands) == "table", "fe.nvim: commands must be a table")

  for name, args in pairs(commands) do
    if custom_commands[name] then
      local command = M.custom_command_name(name)
      pcall(vim.api.nvim_del_user_command, command)
      custom_commands[name] = nil
    end
    M.register_command(name, args)
  end
end

local function validate_workflows(workflows)
  assert(type(workflows) == "table", "fe.nvim: workflows must be a table")

  for name, steps in pairs(workflows) do
    assert(type(name) == "string" and name ~= "", "fe.nvim: workflow names must be non-empty strings")
    assert(type(steps) == "table", "fe.nvim: workflow steps must be a list")

    for _, args in ipairs(steps) do
      assert(type(args) == "table" and #args > 0, "fe.nvim: workflow steps must be non-empty argument lists")
      for _, arg in ipairs(args) do
        assert(type(arg) == "string", "fe.nvim: workflow arguments must be strings")
      end
    end
  end
end

---@param opts? table<string, any>
function M.setup(opts)
  config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})

  -- Lists replace defaults rather than merging by numeric index.
  if opts and opts.project_files then
    config.project_files = vim.deepcopy(opts.project_files)
  end

  assert(
    type(config.executable) == "string" and config.executable ~= "",
    "fe.nvim: executable must be a non-empty string"
  )
  assert(config.output == "notify" or config.output == "buffer", 'fe.nvim: output must be "notify" or "buffer"')
  assert(type(config.project_files) == "table", "fe.nvim: project_files must be a list of filenames")
  assert(type(config.notifications) == "table", "fe.nvim: notifications must be a table")
  assert(type(config.notifications.enabled) == "boolean", "fe.nvim: notifications.enabled must be a boolean")
  assert(type(config.notifications.events) == "table", "fe.nvim: notifications.events must be a table")
  validate_workflows(config.workflows)
  if opts and opts.commands then
    register_configured_commands(opts.commands)
  end
end

function M.workflow(name)
  local steps = config.workflows[name]
  if not steps then
    vim.notify("Fe: unknown workflow: " .. tostring(name), vim.log.levels.ERROR)
    return
  end
  local function next_step(index)
    if not steps[index] then
      return
    end
    M.run(steps[index], function(ok)
      if ok then
        next_step(index + 1)
      end
    end)
  end
  next_step(1)
end

function M.config()
  return vim.deepcopy(config)
end

---@param bufnr? integer
---@return string?
function M.project_root(bufnr)
  return vim.fs.root(bufnr or 0, config.project_files)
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
  local command = vim.list_extend({ config.executable }, vim.deepcopy(args))
  local lines = {
    "$ " .. table.concat(command, " "),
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
---@param title string
---@param root? string
local function set_quickfix(lines, title, root)
  local items = M.parse_quickfix(lines)

  for _, item in ipairs(items) do
    if root and not vim.fs.is_absolute(item.filename) then
      item.filename = vim.fs.joinpath(root, item.filename)
    end
  end

  -- Always replace the list so diagnostics from an older run cannot linger.
  vim.fn.setqflist({}, "r", {
    title = title,
    items = items,
  })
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
  vim.api.nvim_buf_set_lines(output_buf, 0, -1, false, {
    "No Fe output yet.",
    "Run :Fe build (or another Fe command) to get started.",
  })

  return output_buf
end

---@param buf integer
local function open_buffer(buf)
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_set_current_win(win)
      return
    end
  end

  vim.cmd("botright split")
  vim.api.nvim_win_set_buf(0, buf)
end

---@param event string
---@param message string
---@param level integer
local function notify_event(event, message, level)
  local notifications = config.notifications
  if not notifications.enabled or notifications.events[event] ~= true then
    return
  end

  -- nvim-notify works automatically when it replaces vim.notify.
  vim.notify(message, level, { title = "Fe", timeout = 3000 })
end

---@param args string[]
---@param result vim.SystemCompleted
---@return string, string, integer
function M.notification_for(args, result)
  local command = args[1] or "command"
  local succeeded = result.code == 0

  if command == "build" then
    if succeeded then
      return "build_success", "Build completed successfully", vim.log.levels.INFO
    end
    return "build_failed", "Build failed (exit " .. tostring(result.code) .. ")", vim.log.levels.ERROR
  end

  if command == "check" then
    local status = succeeded and "passed" or "failed"
    local level = succeeded and vim.log.levels.INFO or vim.log.levels.ERROR
    return "check_complete", "Fe checks " .. status .. " (exit " .. tostring(result.code) .. ")", level
  end

  if succeeded then
    return "command_success", "Fe " .. command .. " completed", vim.log.levels.INFO
  end
  return "command_failed", "Fe " .. command .. " failed (exit " .. tostring(result.code) .. ")", vim.log.levels.ERROR
end

---@param args string[]
---@param result vim.SystemCompleted
---@param root? string
function M.show_output(args, result, root)
  local lines = M.format_output(args, result)
  local buf = get_output_buffer()

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false

  local title = "Fe " .. table.concat(args, " ")
  local diagnostic_lines = vim.split((result.stdout or "") .. "\n" .. (result.stderr or ""), "\n", { plain = true })
  set_quickfix(diagnostic_lines, title, root)

  if config.output == "buffer" then
    open_buffer(buf)
  end

  local event, message, level = M.notification_for(args, result)
  if config.output == "notify" then
    message = message .. ". Full output: :FeOutput"
  end
  notify_event(event, message, level)
end

---@param args string[]
function M.run(args, done)
  local root = M.project_root()
  if not root then
    vim.notify("Fe: no project configuration found", vim.log.levels.ERROR)
    if done then
      done(false)
    end
    return
  end

  if vim.fn.executable(config.executable) ~= 1 then
    vim.notify("Fe: executable not found: " .. config.executable, vim.log.levels.ERROR)
    if done then
      done(false)
    end
    return
  end

  if args[1] == "build" then
    notify_event("build_started", "Build started", vim.log.levels.INFO)
  end

  local argv = { config.executable }
  vim.list_extend(argv, args)

  local ok, err = pcall(vim.system, argv, { cwd = root, text = true }, function(result)
    vim.schedule(function()
      M.show_output(args, result, root)
      if done then
        done(result.code == 0)
      end
    end)
  end)

  if not ok then
    vim.notify("Fe: could not start process: " .. tostring(err), vim.log.levels.ERROR)
    if done then
      done(false)
    end
  end
end

function M.open_output()
  open_buffer(get_output_buffer())
end

function M.open_quickfix()
  vim.cmd("copen")
end

function M.info()
  local root = M.project_root() or vim.fn.getcwd()
  local argv = { config.executable, "project", "status", "--json" }

  local ok, err = pcall(vim.system, argv, { cwd = root, text = true }, function(result)
    vim.schedule(function()
      if result.code ~= 0 then
        local message = vim.trim(result.stderr or "")
        if message == "" then
          message = "project status failed (exit " .. tostring(result.code) .. ")"
        end
        vim.notify("Fe: " .. message, vim.log.levels.ERROR)
        return
      end

      local status, parse_err = M.parse_project_status(result.stdout or "")
      if not status then
        vim.notify("Fe: " .. parse_err, vim.log.levels.ERROR)
        return
      end

      local project = status.project
      local lines = {
        "Fe version: " .. status.fe_version,
        "Fe project: " .. (project.configured and project.root or "not found"),
      }
      if project.config_file ~= "" then
        table.insert(lines, "Config: " .. project.config_file)
      end

      local level = project.configured and vim.log.levels.INFO or vim.log.levels.WARN
      vim.notify(table.concat(lines, "\n"), level)
    end)
  end)

  if not ok then
    vim.notify("Fe: could not start project status: " .. tostring(err), vim.log.levels.ERROR)
  end
end

---@param output string
---@return table?, string?
function M.parse_project_status(output)
  local ok, status = pcall(vim.json.decode, output)
  if not ok then
    return nil, "Fe returned invalid project status JSON: " .. tostring(status)
  end

  if type(status) ~= "table" or status.schema_version ~= 1 then
    return nil, "Fe returned an unsupported project status schema"
  end

  if type(status.fe_version) ~= "string" or type(status.project) ~= "table" then
    return nil, "Fe returned an incomplete project status"
  end

  local project = status.project
  if
    type(project.configured) ~= "boolean"
    or type(project.root) ~= "string"
    or type(project.config_file) ~= "string"
  then
    return nil, "Fe returned an invalid project status"
  end

  return status
end

return M
