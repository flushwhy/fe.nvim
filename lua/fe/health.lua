local M = {}

local function run(executable, args, cwd)
  local result = vim.system(vim.list_extend({ executable }, args), { cwd = cwd, text = true }):wait()
  return result
end

function M.check()
  local health = vim.health or require("vim.health")
  local start = health.start or health.report_start
  local ok = health.ok or health.report_ok
  local warn = health.warn or health.report_warn
  local error = health.error or health.report_error
  start("Fe CLI")
  local config = require("fe").config()
  if vim.fn.executable(config.executable) ~= 1 then
    error("Fe executable not found: " .. config.executable)
    return
  end
  ok("Fe executable found: " .. config.executable)

  local version = run(config.executable, { "help" }, vim.fn.getcwd())
  local help = (version.stdout or "") .. (version.stderr or "")
  if help:match("Fe is a local CLI") then
    ok("Fe responds to help (this CLI does not expose a --version flag)")
  else
    warn("Fe help output did not match the expected CLI signature")
  end

  local fe = require("fe")
  local root = fe.project_root()
  local config_args = {}
  if root then
    ok("Project root: " .. root)
    local path, name = fe.config_file(root)
    if path then
      ok("Project config detected: " .. name)
      if name ~= ".fe.yaml" then
        config_args = { "--config", path }
      end
    else
      warn("Project root found without a readable config file")
    end
  else
    warn("No Fe project configuration found in the current buffer ancestry")
  end

  local function with_project_config(args)
    local result = vim.deepcopy(config_args)
    vim.list_extend(result, args)
    return result
  end
  local cwd = root or vim.fn.getcwd()
  local status = run(config.executable, with_project_config({ "project", "status", "--json" }), cwd)
  local status_json, status_data = false, nil
  if status.code == 0 then
    status_json, status_data = pcall(vim.json.decode, status.stdout or "")
  end
  if status_json then
    ok("JSON project status is supported")
    if type(status_data) == "table" and type(status_data.fe_version) == "string" and status_data.fe_version ~= "" then
      ok("Fe version: " .. status_data.fe_version)
    else
      warn("Fe version was not included in project status output")
    end
  else
    warn("JSON project status is unavailable; Fe v0.9.2 plain-text inspection fallback will be used")
    local version = help:match("[Ff]e [vV]ersion:?%s*([%w%.%-]+)")
    if version then
      ok("Fe version: " .. version)
    else
      warn("This CLI does not expose its version in help or project status output")
    end
  end
  local inspect = run(config.executable, with_project_config({ "inspect", "--json", cwd }), cwd)
  local inspect_json = inspect.code == 0 and pcall(vim.json.decode, inspect.stdout or "")
  if inspect_json then
    ok("JSON inspect is supported")
  else
    warn("JSON inspect is unavailable")
  end

  if root then
    local validation = run(config.executable, with_project_config({ "validate" }), root)
    if validation.code == 0 then
      ok("fe validate passed")
    else
      warn("fe validate failed: " .. vim.trim(validation.stderr or validation.stdout or "unknown error"))
    end
  else
    local report_info = health.info
    if report_info then
      report_info("fe validate skipped (not inside a configured project)")
    end
  end
end

return M
