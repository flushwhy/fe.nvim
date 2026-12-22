local T = MiniTest.new_set()

T["setup"] = MiniTest.new_set()
T["setup"]["uses master config discovery order"] = function()
  local fe = require("fe")
  fe.setup({})
  local config = fe.config()
  MiniTest.expect.equality(config.project_files, { ".fe.yaml", "fe.yml" })
end
T["setup"]["accepts user options without changing unspecified defaults"] = function()
  local fe = require("fe")
  fe.setup({ executable = "custom-fe", completion = false })
  local config = fe.config()
  MiniTest.expect.equality(config.executable, "custom-fe")
  MiniTest.expect.equality(config.completion, false)
  MiniTest.expect.equality(config.output, "notify")
  fe.setup({})
end
T["setup"]["replaces project file defaults when a custom list is supplied"] = function()
  local fe = require("fe")
  fe.setup({ project_files = { "custom.yml" } })
  MiniTest.expect.equality(fe.config().project_files, { "custom.yml" })
  fe.setup({})
end

T["config discovery"] = MiniTest.new_set()
T["config discovery"]["prefers .fe.yaml when both config files exist"] = function()
  local fe = require("fe")
  fe.setup({})
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "build: {}" }, root .. "/.fe.yaml")
  vim.fn.writefile({ "build: {}" }, root .. "/fe.yml")
  local path, name = fe.config_file(root)
  vim.fn.delete(root, "rf")
  MiniTest.expect.equality(name, ".fe.yaml")
  MiniTest.expect.equality(path, root .. "/.fe.yaml")
end
T["config discovery"]["passes the legacy fallback through global --config"] = function()
  local fe = require("fe")
  fe.setup({})
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "build: {}" }, root .. "/fe.yml")
  local args = fe.command_args({ "build", "--dry-run" }, root)
  vim.fn.delete(root, "rf")
  MiniTest.expect.equality(args, { "--config", root .. "/fe.yml", "build", "--dry-run" })
end
T["config discovery"]["does not pass --config for the default .fe.yaml"] = function()
  local fe = require("fe")
  fe.setup({})
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "build: {}" }, root .. "/.fe.yaml")
  local args = fe.command_args({ "build" }, root)
  vim.fn.delete(root, "rf")
  MiniTest.expect.equality(args, { "build" })
end
T["config discovery"]["passes a discovered legacy config to actual Fe invocations"] = function()
  local fe = require("fe")
  fe.setup({ executable = "fe-test" })
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.fn.writefile({ "build: {}" }, root .. "/fe.yml")
  local original_root, original_executable, original_system = fe.project_root, vim.fn.executable, vim.system
  local received
  fe.project_root = function()
    return root
  end
  vim.fn.executable = function()
    return 1
  end
  vim.system = function(argv, opts)
    received = { argv = argv, opts = opts }
  end
  fe.run({ "build", "--dry-run" })
  fe.project_root, vim.fn.executable, vim.system = original_root, original_executable, original_system
  vim.fn.delete(root, "rf")
  fe.setup({})
  MiniTest.expect.equality(received.argv, { "fe-test", "--config", root .. "/fe.yml", "build", "--dry-run" })
  MiniTest.expect.equality(received.opts.cwd, root)
end

T["completion"] = MiniTest.new_set()
T["completion"]["offers current Fe commands by prefix"] = function()
  local fe = require("fe")
  fe.setup({})
  MiniTest.expect.equality(fe.complete("b", "Fe b"), { "build", "blender", "bmp" })
  MiniTest.expect.equality(fe.complete("ch", "Fe ch"), { "check", "changelog" })
end
T["completion"]["offers command-specific flags"] = function()
  local fe = require("fe")
  fe.setup({})
  MiniTest.expect.equality(fe.complete("--", "Fe doctor --"), { "--fix", "--dry-run", "--json" })
  MiniTest.expect.equality(fe.complete("--s", "Fe release --s"), { "--skip-build", "--skip-pack", "--skip-bmp" })
  MiniTest.expect.equality(fe.complete("--", "Fe check --"), {})
  MiniTest.expect.equality(fe.complete("", "Fe project "), { "status" })
  MiniTest.expect.equality(fe.complete("--", "Fe project status --"), { "--json" })
end
T["completion"]["can be disabled"] = function()
  local fe = require("fe")
  fe.setup({ completion = false })
  MiniTest.expect.equality(fe.complete("", "Fe "), {})
  fe.setup({})
end

T["output"] = MiniTest.new_set()
T["output"]["formats stdout and stderr with the command and exit status"] = function()
  local fe = require("fe")
  local lines = fe.format_output({ "build", "--verbose" }, { code = 1, stdout = "building", stderr = "failed" })
  MiniTest.expect.equality(
    lines,
    { "$ fe build --verbose", "Exit code: 1", "", "[stdout]", "building", "", "[stderr]", "failed" }
  )
end
T["output"]["formats empty output"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.format_output({ "check" }, { code = 0, stdout = "", stderr = "" }), {
    "$ fe check",
    "Exit code: 0",
    "",
    "Fe finished with no output.",
  })
end

T["notifications"] = MiniTest.new_set()
T["notifications"]["maps build and check results to their established events"] = function()
  local fe = require("fe")
  local event, message, level = fe.notification_for({ "build" }, { code = 0 })
  MiniTest.expect.equality(event, "build_success")
  MiniTest.expect.equality(message, "Build completed successfully")
  MiniTest.expect.equality(level, vim.log.levels.INFO)
  event, message, level = fe.notification_for({ "check" }, { code = 1 })
  MiniTest.expect.equality(event, "check_complete")
  MiniTest.expect.equality(message, "Fe checks failed (exit 1)")
  MiniTest.expect.equality(level, vim.log.levels.ERROR)
end
T["notifications"]["classifies all workflow commands separately"] = function()
  local fe = require("fe")
  for _, command in ipairs({ "doctor", "preflight", "validate", "package", "release", "project", "publish", "repo" }) do
    local event = fe.notification_for({ command }, { code = 0 })
    MiniTest.expect.equality(event, command .. "_success")
    event = fe.notification_for({ command }, { code = 1 })
    MiniTest.expect.equality(event, command .. "_failed")
  end
end

T["custom commands"] = MiniTest.new_set()
T["custom commands"]["registers a command with preset arguments"] = function()
  local fe = require("fe")
  fe.setup({})
  fe.setup({ commands = { docs = { "check" } } })
  local original_run, received = fe.run
  fe.run = function(args)
    received = args
  end
  vim.api.nvim_cmd({ cmd = "FeDocs", args = { "src" } }, {})
  fe.run = original_run
  MiniTest.expect.equality(received, { "check", "src" })
end
T["custom commands"]["converts snake case names"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.custom_command_name("check_docs"), "FeCheckDocs")
end
T["custom commands"]["rejects invalid names and arguments"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(pcall(fe.register_command, "bad-name", { "check" }), false)
  MiniTest.expect.equality(pcall(fe.register_command, "docs", { "check", 42 }), false)
end

T["quickfix"] = MiniTest.new_set()
T["quickfix"]["parses file line and column diagnostics"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.parse_quickfix({ "src/main.lua:12:4: attempt to call a nil value" }), {
    { filename = "src/main.lua", lnum = 12, col = 4, text = "attempt to call a nil value" },
  })
end
T["quickfix"]["parses file line diagnostics without a column"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.parse_quickfix({ "src/main.lua:12: build failed" }), {
    { filename = "src/main.lua", lnum = 12, col = 1, text = "build failed" },
  })
end
T["quickfix"]["ignores lines without file locations"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.parse_quickfix({ "Building project...", "error: something went wrong" }), {})
end
T["quickfix"]["extracts structured JSON file diagnostics"] = function()
  local fe = require("fe")
  local items =
    fe.parse_json_diagnostics([[{"checks":[{"file":"src/main.go","line":9,"column":2,"message":"invalid type"}]}]])
  MiniTest.expect.equality(items, {
    { filename = "src/main.go", lnum = 9, col = 2, text = "invalid type" },
  })
end
T["quickfix"]["rejects non-JSON output so v0.9.2 text parsing remains available"] = function()
  local fe = require("fe")
  local items = fe.parse_json_diagnostics("src/main.go:9:2: invalid type")
  MiniTest.expect.equality(items, nil)
  MiniTest.expect.equality(fe.parse_quickfix({ "src/main.go:9:2: invalid type" })[1].text, "invalid type")
end
T["quickfix"]["summarizes structured check and build plans for notifications"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.json_summary([[{"checks":[{"ok":true},{"ok":false}]}]]), "2 check(s), 1 failed")
  MiniTest.expect.equality(fe.json_summary([[{"targets":[{"name":"app"},{"name":"test"}]}]]), "build plan: 2 target(s)")
end

T["project-less commands"] = MiniTest.new_set()
T["project-less commands"]["runs doctor from the current buffer directory without a project"] = function()
  local fe = require("fe")
  fe.setup({ executable = "fe-test" })
  local original_root, original_executable, original_system = fe.project_root, vim.fn.executable, vim.system
  local received
  fe.project_root = function()
    return nil
  end
  vim.fn.executable = function()
    return 1
  end
  vim.system = function(argv, opts)
    received = { argv = argv, opts = opts }
  end
  fe.run({ "doctor" })
  fe.project_root, vim.fn.executable, vim.system = original_root, original_executable, original_system
  fe.setup({})
  MiniTest.expect.equality(received.argv[1], "fe-test")
  MiniTest.expect.equality(received.argv[2], "doctor")
  MiniTest.expect.no_equality(received.opts.cwd, nil)
end

T["workflows"] = MiniTest.new_set()
T["workflows"]["runs steps in order"] = function()
  local fe = require("fe")
  fe.setup({ workflows = { verify = { { "build" }, { "check" } } } })
  local original, seen = fe.run, {}
  fe.run = function(args, done)
    table.insert(seen, args)
    done(true)
  end
  fe.workflow("verify")
  fe.run = original
  MiniTest.expect.equality(seen, { { "build" }, { "check" } })
end
T["workflows"]["stops after a failed step"] = function()
  local fe = require("fe")
  fe.setup({ workflows = { verify = { { "build" }, { "check" } } } })
  local original, seen = fe.run, {}
  fe.run = function(args, done)
    table.insert(seen, args)
    done(false)
  end
  fe.workflow("verify")
  fe.run = original
  MiniTest.expect.equality(seen, { { "build" } })
end
T["workflows"]["rejects invalid steps"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(pcall(fe.setup, { workflows = { verify = { {} } } }), false)
  MiniTest.expect.equality(pcall(fe.setup, { workflows = { verify = { { "build", 42 } } } }), false)
  fe.setup({})
end

T["project info"] = MiniTest.new_set()
T["project info"]["tries JSON project status then JSON inspect then plain inspect"] = function()
  local fe = require("fe")
  fe.setup({ executable = "fe-test" })
  local original_system, original_root, original_schedule = vim.system, fe.project_root, vim.schedule
  local calls = {}
  local root = vim.fn.tempname()
  vim.fn.mkdir(root, "p")
  vim.system = function(argv, opts, callback)
    table.insert(calls, argv)
    if callback then
      local index = #calls
      callback({
        code = index == 3 and 0 or 1,
        stdout = index == 3 and "plain inspection" or "unsupported",
        stderr = "",
      })
    end
  end
  vim.schedule = function(callback)
    callback()
  end
  fe.project_root = function()
    return root
  end
  fe.info()
  vim.system, vim.schedule, fe.project_root = original_system, original_schedule, original_root
  vim.fn.delete(root, "rf")
  fe.setup({})
  MiniTest.expect.equality(#calls, 3)
  MiniTest.expect.equality(calls[1], { "fe-test", "project", "status", "--json" })
  MiniTest.expect.equality(calls[2], { "fe-test", "inspect", "--json", root })
  MiniTest.expect.equality(calls[3], { "fe-test", "inspect", root })
end

T["health"] = MiniTest.new_set()
T["health"]["exposes a checkhealth entry point"] = function()
  local health = require("fe.health")
  MiniTest.expect.equality(type(health.check), "function")
end
T["health"]["runs CLI checks and reports v0.9.2 JSON fallbacks"] = function()
  local fe = require("fe")
  local health = require("fe.health")
  local original_health, original_executable, original_system = vim.health, vim.fn.executable, vim.system
  local original_root, original_config_file = fe.project_root, fe.config_file
  local reports, calls = {}, {}
  vim.health = {
    start = function(message)
      table.insert(reports, message)
    end,
    ok = function(message)
      table.insert(reports, message)
    end,
    warn = function(message)
      table.insert(reports, message)
    end,
    error = function(message)
      table.insert(reports, message)
    end,
  }
  vim.fn.executable = function()
    return 1
  end
  vim.system = function(argv)
    table.insert(calls, argv)
    local output = { code = 0, stdout = "Fe is a local CLI", stderr = "" }
    local command = argv[4] or argv[2]
    if command == "project" or (command == "inspect" and (argv[5] or argv[3]) == "--json") then
      output = { code = 1, stdout = "", stderr = "unsupported" }
    end
    return {
      wait = function()
        return output
      end,
    }
  end
  fe.setup({ executable = "fe-test" })
  fe.project_root = function()
    return "/project"
  end
  fe.config_file = function()
    return "/project/fe.yml", "fe.yml"
  end
  health.check()
  vim.health, vim.fn.executable, vim.system = original_health, original_executable, original_system
  fe.project_root, fe.config_file = original_root, original_config_file
  fe.setup({})
  MiniTest.expect.equality(vim.tbl_contains(reports, "Fe CLI"), true)
  MiniTest.expect.equality(vim.tbl_contains(reports, "Fe executable found: fe-test"), true)
  MiniTest.expect.equality(vim.tbl_contains(reports, "Project config detected: fe.yml"), true)
  MiniTest.expect.equality(
    vim.tbl_contains(
      reports,
      "JSON project status is unavailable; Fe v0.9.2 plain-text inspection fallback will be used"
    ),
    true
  )
  MiniTest.expect.equality(vim.tbl_contains(reports, "JSON inspect is unavailable"), true)
  MiniTest.expect.equality(calls[2], { "fe-test", "--config", "/project/fe.yml", "project", "status", "--json" })
  MiniTest.expect.equality(calls[#calls], { "fe-test", "--config", "/project/fe.yml", "validate" })
end

return T
