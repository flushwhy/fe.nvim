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

local M = {}
local defaults = {
  executable = "fe",
  completion = true,
  output = "notify",
  project_files = { ".fe.yaml", "fe.yml" },
  commands = {},
  workflows = {},
  notifications = {
    enabled = true,
    events = {
      build_started = false,
      build_success = true,
      build_failed = true,
      check_complete = true,
      doctor_success = false,
      doctor_failed = true,
      preflight_success = false,
      preflight_failed = true,
      validate_success = false,
      validate_failed = true,
      package_success = false,
      package_failed = true,
      release_success = false,
      release_failed = true,
      project_success = false,
      project_failed = true,
      publish_success = false,
      publish_failed = true,
      repo_success = false,
      repo_failed = true,
      command_success = false,
      command_failed = true,
    },
  },
}
local config = vim.deepcopy(defaults)
local output_buf
local custom_commands = {}

local commands = {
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
local projectless = {
  doctor = true,
  init = true,
  template = true,
  update = true,
  install = true,
  get = true,
  setup = true,
  add = true,
  repo = true,
  project = true,
  inspect = true,
  help = true,
  completion = true,
  tui = true,
  blender = true,
  bmp = true,
  godot = true,
  gumroad = true,
  o3de = true,
  transcode = true,
}
local flag_completions = {
  build = { "--target", "--platform", "--list-targets", "--dry-run", "--no-cache", "--container", "--runtime" },
  doctor = { "--fix", "--dry-run", "--json" },
  preflight = { "--fix", "--dry-run", "--json" },
  inspect = { "--no-cache", "--json" },
  package = { "--dir", "--format", "--name", "--version", "--output" },
  release = {
    "--dry-run",
    "--json",
    "--allow-dirty",
    "--allow-unpushed",
    "--gumroad",
    "--update-repo",
    "--changelog-output",
    "--package-format",
    "--package-output",
    "--userversion",
    "--channel-suffix",
    "--skip-build",
    "--skip-pack",
    "--skip-bmp",
  },
  project = { "status", "--json" },
}

function M.custom_command_name(name)
  local parts = vim.split(name, "_", { plain = true, trimempty = true })
  for i, part in ipairs(parts) do
    parts[i] = part:sub(1, 1):upper() .. part:sub(2)
  end
  return "Fe" .. table.concat(parts)
end

function M.custom_commands()
  return vim.deepcopy(custom_commands)
end

function M.register_command(name, args)
  assert(
    type(name) == "string" and name:match("^[%a][%w_]*$"),
    "fe.nvim: custom command names must start with a letter and contain only letters, numbers, or underscores"
  )
  assert(type(args) == "table", "fe.nvim: custom command arguments must be a list of strings")
  for _, arg in ipairs(args) do
    assert(type(arg) == "string", "fe.nvim: custom command arguments must contain only strings")
  end
  local reserved = {}
  for _, command in ipairs(commands) do
    reserved[command] = true
  end
  for _, name_ in ipairs({ "info", "output", "quickfix", "workflow" }) do
    reserved[name_] = true
  end
  assert(not reserved[name:lower()], "fe.nvim: custom command name is reserved: " .. name)
  local command = M.custom_command_name(name)
  assert(not vim.api.nvim_get_commands({})[command], "fe.nvim: command already exists: " .. command)
  custom_commands[name] = vim.deepcopy(args)
  vim.api.nvim_create_user_command(command, function(opts)
    local command_args = vim.deepcopy(custom_commands[name])
    vim.list_extend(command_args, opts.fargs)
    M.run(command_args)
  end, { nargs = "*", desc = "Run custom Fe command: " .. name })
end

local function register_configured_commands(items)
  assert(type(items) == "table", "fe.nvim: commands must be a table")
  for name, args in pairs(items) do
    if custom_commands[name] then
      pcall(vim.api.nvim_del_user_command, M.custom_command_name(name))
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

function M.setup(opts)
  opts = opts or {}
  config = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts)
  if opts.project_files then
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
  if opts.commands then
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

function M.project_root(bufnr)
  return vim.fs.root(bufnr or 0, config.project_files)
end

function M.config_file(root)
  if not root then
    return nil
  end
  for _, name in ipairs(config.project_files) do
    local path = vim.fs.joinpath(root, name)
    if vim.uv.fs_stat(path) then
      return path, name
    end
  end
  return nil
end

function M.command_args(args, root)
  local result = vim.deepcopy(args)
  local path, name = M.config_file(root)
  if path and name ~= ".fe.yaml" then
    table.insert(result, 1, path)
    table.insert(result, 1, "--config")
  end
  return result
end

function M.complete(lead, line)
  if not config.completion then
    return {}
  end
  line = line or ""
  local command = line:match("^%s*Fe%s+(%S+)")
  local after_command = line:match("^%s*Fe%s+%S+%s+")
  if not after_command then
    local matches = {}
    for _, name in ipairs(commands) do
      if name:sub(1, #lead) == lead then
        table.insert(matches, name)
      end
    end
    return matches
  end
  local flags = flag_completions[command]
  if command == "project" then
    if line:match("^%s*Fe%s+project%s*$") then
      flags = { "status" }
    elseif line:match("^%s*Fe%s+project%s+status%s+") then
      flags = { "--json" }
    else
      return {}
    end
  end
  if not flags then
    return {}
  end
  local matches = {}
  for _, flag in ipairs(flags) do
    if flag:sub(1, #lead) == lead then
      table.insert(matches, flag)
    end
  end
  return matches
end

function M.format_output(args, result)
  local command = vim.list_extend({ config.executable }, vim.deepcopy(args))
  local lines = { "$ " .. table.concat(command, " "), "Exit code: " .. tostring(result.code or "unknown"), "" }
  local stdout, stderr = result.stdout or "", result.stderr or ""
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

local function json_location_items(value, items)
  if type(value) ~= "table" then
    return
  end
  local file = value.file or value.filename or value.path
  local line = tonumber(value.line or value.lnum or value.line_number)
  local col = tonumber(value.column or value.col or value.column_number) or 1
  local message = value.message or value.text or value.error
  if type(file) == "string" and file ~= "" and line and type(message) == "string" and message ~= "" then
    table.insert(items, { filename = file, lnum = line, col = col, text = message })
  end
  for _, child in pairs(value) do
    if type(child) == "table" then
      json_location_items(child, items)
    end
  end
end

function M.parse_json_diagnostics(output)
  local ok, decoded = pcall(vim.json.decode, output)
  if not ok or type(decoded) ~= "table" then
    return nil
  end
  local items = {}
  json_location_items(decoded, items)
  return items, decoded
end

function M.json_summary(output)
  local items, decoded = M.parse_json_diagnostics(output)
  if not items or type(decoded) ~= "table" then
    return nil
  end
  ---@cast decoded table<string, any>
  local checks, failed = 0, 0
  local function visit(value)
    if type(value) ~= "table" then
      return
    end
    if type(value.ok) == "boolean" then
      checks = checks + 1
      if not value.ok then
        failed = failed + 1
      end
    end
    for _, child in pairs(value) do
      if type(child) == "table" then
        visit(child)
      end
    end
  end
  visit(decoded)
  if checks > 0 then
    return string.format("%d check(s), %d failed", checks, failed)
  end
  if type(decoded.targets) == "table" then
    return string.format("build plan: %d target(s)", #decoded.targets)
  end
  if type(decoded.steps) == "table" then
    return string.format("release plan: %d step(s)", #decoded.steps)
  end
  return "structured JSON output received"
end

function M.parse_quickfix(lines)
  local items = {}
  for _, line in ipairs(lines) do
    local filename, lnum, col, message = line:match("^(.-):(%d+):(%d+):%s*(.*)$")
    if not filename then
      filename, lnum, message = line:match("^(.-):(%d+):%s*(.*)$")
      col = "1"
    end
    if filename and filename ~= "" and message and message ~= "" then
      table.insert(items, { filename = filename, lnum = tonumber(lnum), col = tonumber(col), text = message })
    end
  end
  return items
end

local function set_quickfix(lines, title, root, json_output, json_source)
  local items
  if json_output then
    items = M.parse_json_diagnostics(json_source or table.concat(lines, "\n"))
  end
  if not items then
    items = M.parse_quickfix(lines)
  end
  for _, item in ipairs(items) do
    if root and not vim.fs.is_absolute(item.filename) then
      item.filename = vim.fs.joinpath(root, item.filename)
    end
  end
  vim.fn.setqflist({}, "r", { title = title, items = items })
end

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
  vim.bo[output_buf].buftype, vim.bo[output_buf].bufhidden = "nofile", "hide"
  vim.bo[output_buf].swapfile, vim.bo[output_buf].filetype = false, "feoutput"
  vim.api.nvim_buf_set_lines(
    output_buf,
    0,
    -1,
    false,
    { "No Fe output yet.", "Run :Fe build (or another Fe command) to get started." }
  )
  return output_buf
end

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

local function notify_event(event, message, level)
  if not config.notifications.enabled or config.notifications.events[event] ~= true then
    return
  end
  vim.notify(message, level, { title = "Fe", timeout = 3000 })
end

function M.notification_for(args, result)
  local command, succeeded = args[1] or "command", result.code == 0
  if command == "build" then
    if succeeded then
      return "build_success", "Build completed successfully", vim.log.levels.INFO
    end
    return "build_failed", "Build failed (exit " .. tostring(result.code) .. ")", vim.log.levels.ERROR
  end
  if command == "check" then
    local status = succeeded and "passed" or "failed"
    return "check_complete",
      "Fe checks " .. status .. " (exit " .. tostring(result.code) .. ")",
      succeeded and vim.log.levels.INFO or vim.log.levels.ERROR
  end
  local classified = {
    doctor = "doctor",
    preflight = "preflight",
    validate = "validate",
    package = "package",
    release = "release",
    project = "project",
    publish = "publish",
    repo = "repo",
    bmp = "publish",
    gumroad = "publish",
  }
  local event_name = classified[command]
  if event_name then
    local status = succeeded and "success" or "failed"
    return event_name .. "_" .. status,
      "Fe " .. command .. (succeeded and " completed" or " failed (exit " .. tostring(result.code) .. ")"),
      succeeded and vim.log.levels.INFO or vim.log.levels.ERROR
  end
  if succeeded then
    return "command_success", "Fe " .. command .. " completed", vim.log.levels.INFO
  end
  return "command_failed", "Fe " .. command .. " failed (exit " .. tostring(result.code) .. ")", vim.log.levels.ERROR
end

local function is_json_command(args)
  for _, arg in ipairs(args) do
    if arg == "--json" then
      return true
    end
  end
  return false
end

function M.show_output(args, result, root)
  local lines, buf = M.format_output(args, result), get_output_buffer()
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  local title = "Fe " .. table.concat(args, " ")
  local raw = (result.stdout or "") .. "\n" .. (result.stderr or "")
  set_quickfix(vim.split(raw, "\n", { plain = true }), title, root, is_json_command(args), result.stdout or "")
  if config.output == "buffer" then
    open_buffer(buf)
  end
  local event, message, level = M.notification_for(args, result)
  local summary = is_json_command(args) and M.json_summary(result.stdout or "")
  if summary then
    message = message .. " — " .. summary
  end
  if config.output == "notify" then
    message = message .. ". Full output: :FeOutput"
  end
  notify_event(event, message, level)
end

local function current_buffer_dir()
  local name = vim.api.nvim_buf_get_name(0)
  if name ~= "" then
    return vim.fs.dirname(name)
  end
  return vim.fn.getcwd()
end

function M.run(args, done)
  local root = M.project_root()
  if not root and not projectless[args[1]] then
    vim.notify("Fe: no project configuration found", vim.log.levels.ERROR)
    if done then
      done(false)
    end
    return
  end
  root = root or current_buffer_dir() or vim.fn.getcwd()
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
  vim.list_extend(argv, M.command_args(args, root))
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

local function notify_inspection(result, title)
  local output = vim.trim(result.stdout or "")
  if output == "" then
    output = "Fe inspection returned no project information."
  end
  vim.notify(output, vim.log.levels.INFO, { title = title })
end

function M.info()
  local root = M.project_root() or vim.fn.getcwd()
  local config_path, config_name = M.config_file(root)
  local prefix = { config.executable }
  if config_path and config_name ~= ".fe.yaml" then
    vim.list_extend(prefix, { "--config", config_path })
  end
  local attempts = {
    vim.list_extend(vim.deepcopy(prefix), { "project", "status", "--json" }),
    vim.list_extend(vim.deepcopy(prefix), { "inspect", "--json", root }),
    vim.list_extend(vim.deepcopy(prefix), { "inspect", root }),
  }
  local function attempt(index)
    local argv = attempts[index]
    if not argv then
      vim.notify(
        "Fe: project inspection failed for all supported command formats",
        vim.log.levels.ERROR,
        { title = "Fe project" }
      )
      return
    end
    local ok, err = pcall(vim.system, argv, { cwd = root, text = true }, function(result)
      vim.schedule(function()
        local output = vim.trim(result.stdout or "")
        local wants_json = index < 3
        local decoded = wants_json and M.parse_json_diagnostics(output)
        if result.code == 0 and (not wants_json or decoded ~= nil) then
          notify_inspection(result, "Fe project")
        else
          attempt(index + 1)
        end
      end)
    end)
    if not ok then
      if index < #attempts then
        attempt(index + 1)
      else
        vim.notify("Fe: could not start project inspection: " .. tostring(err), vim.log.levels.ERROR)
      end
    end
  end
  attempt(1)
end

return M
