local T = MiniTest.new_set()

T["setup"] = MiniTest.new_set()

T["setup"]["uses defaults when no options are provided"] = function()
  local fe = require("fe")
  fe.setup({})

  local config = fe.config()
  MiniTest.expect.equality(config.executable, "fe")
  MiniTest.expect.equality(config.completion, true)
  MiniTest.expect.equality(config.output, "notify")
  MiniTest.expect.equality(config.project_files, { "fe.yml", ".fe.yaml" })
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

T["completion"] = MiniTest.new_set()

T["completion"]["offers supported Fe commands by prefix"] = function()
  local fe = require("fe")
  fe.setup({})

  MiniTest.expect.equality(fe.complete("b", "Fe b"), { "build" })
  MiniTest.expect.equality(fe.complete("ch", "Fe ch"), { "check" })
end

T["completion"]["does not complete arguments after a command"] = function()
  local fe = require("fe")
  fe.setup({})

  MiniTest.expect.equality(fe.complete("", "Fe build "), {})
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
  local lines = fe.format_output({ "build", "--verbose" }, {
    code = 1,
    stdout = "building",
    stderr = "failed",
  })

  MiniTest.expect.equality(lines, {
    "$ fe build --verbose",
    "Exit code: 1",
    "",
    "[stdout]",
    "building",
    "",
    "[stderr]",
    "failed",
  })
end

T["output"]["formats empty output without creating an empty section"] = function()
  local fe = require("fe")
  local lines = fe.format_output({ "check" }, {
    code = 0,
    stdout = "",
    stderr = "",
  })

  MiniTest.expect.equality(lines, {
    "$ fe check",
    "Exit code: 0",
    "",
    "Fe finished with no output.",
  })
end

T["notifications"] = MiniTest.new_set()

T["notifications"]["maps build and check results to notification events"] = function()
  local fe = require("fe")
  local event, message, level = fe.notification_for({ "build" }, {
    code = 0,
    stdout = "",
    stderr = "",
  })

  MiniTest.expect.equality(event, "build_success")
  MiniTest.expect.equality(message, "Build completed successfully")
  MiniTest.expect.equality(level, vim.log.levels.INFO)

  event, message, level = fe.notification_for({ "check" }, {
    code = 1,
    stdout = "",
    stderr = "check failed",
  })

  MiniTest.expect.equality(event, "check_complete")
  MiniTest.expect.equality(message, "Fe checks failed (exit 1)")
  MiniTest.expect.equality(level, vim.log.levels.ERROR)
end

T["custom commands"] = MiniTest.new_set()

T["custom commands"]["registers a named Fe command with preset arguments"] = function()
  local fe = require("fe")
  fe.setup({})

  fe.setup({
    commands = {
      docs = { "check", "--docs" },
    },
  })

  local commands = vim.api.nvim_get_commands({})
  MiniTest.expect.no_equality(commands.FeDocs, nil)
  MiniTest.expect.equality(fe.custom_commands(), {
    docs = { "check", "--docs" },
  })

  local original_run = fe.run
  local received
  fe.run = function(args)
    received = args
  end
  vim.api.nvim_cmd({ cmd = "FeDocs", args = { "--strict" } }, {})
  fe.run = original_run

  MiniTest.expect.equality(received, { "check", "--docs", "--strict" })
end

T["custom commands"]["converts snake case names into readable command names"] = function()
  local fe = require("fe")
  MiniTest.expect.equality(fe.custom_command_name("check_docs"), "FeCheckDocs")
end

T["custom commands"]["rejects invalid names and arguments"] = function()
  local fe = require("fe")
  local ok_name = pcall(fe.register_command, "bad-name", { "check" })
  local ok_args = pcall(fe.register_command, "docs", { "check", 42 })
  MiniTest.expect.equality(ok_name, false)
  MiniTest.expect.equality(ok_args, false)
end

T["quickfix"] = MiniTest.new_set()

T["quickfix"]["parses file line and column diagnostics"] = function()
  local fe = require("fe")
  local items = fe.parse_quickfix({
    "src/main.lua:12:4: attempt to call a nil value",
  })

  MiniTest.expect.equality(items, {
    {
      filename = "src/main.lua",
      lnum = 12,
      col = 4,
      text = "attempt to call a nil value",
    },
  })
end

T["quickfix"]["parses file line diagnostics without a column"] = function()
  local fe = require("fe")
  local items = fe.parse_quickfix({
    "src/main.lua:12: build failed",
  })

  MiniTest.expect.equality(items, {
    {
      filename = "src/main.lua",
      lnum = 12,
      col = 1,
      text = "build failed",
    },
  })
end

T["quickfix"]["ignores lines without a file location"] = function()
  local fe = require("fe")
  local items = fe.parse_quickfix({
    "Building project...",
    "error: something went wrong",
  })

  MiniTest.expect.equality(items, {})
end

T["workflows"] = MiniTest.new_set()

T["workflows"]["runs steps in order"] = function()
  local fe = require("fe")
  fe.setup({ workflows = { verify = { { "build" }, { "check" } } } })
  local original = fe.run
  local seen = {}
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
  local original = fe.run
  local seen = {}
  fe.run = function(args, done)
    table.insert(seen, args)
    done(false)
  end
  fe.workflow("verify")
  fe.run = original
  MiniTest.expect.equality(seen, { { "build" } })
end

T["workflows"]["rejects empty steps and non-string arguments"] = function()
  local fe = require("fe")
  local empty_step = pcall(fe.setup, { workflows = { verify = { {} } } })
  local invalid_argument = pcall(fe.setup, { workflows = { verify = { { "build", 42 } } } })
  fe.setup({})
  MiniTest.expect.equality(empty_step, false)
  MiniTest.expect.equality(invalid_argument, false)
end

T["project status"] = MiniTest.new_set()

T["project status"]["parses the Fe CLI status contract"] = function()
  local fe = require("fe")
  local status, err = fe.parse_project_status([[{
    "schema_version": 1,
    "fe_version": "1.2.3",
    "project": {
      "configured": true,
      "root": "/work/game",
      "config_file": "/work/game/.fe.yaml"
    }
  }]])

  MiniTest.expect.equality(err, nil)
  MiniTest.expect.equality(status, {
    schema_version = 1,
    fe_version = "1.2.3",
    project = {
      configured = true,
      root = "/work/game",
      config_file = "/work/game/.fe.yaml",
    },
  })
end

T["project status"]["rejects unsupported schema versions"] = function()
  local fe = require("fe")
  local status, err = fe.parse_project_status([[{
    "schema_version": 2,
    "fe_version": "1.2.3",
    "project": { "configured": false, "root": "", "config_file": "" }
  }]])

  MiniTest.expect.equality(status, nil)
  MiniTest.expect.no_equality(err, nil)
end

T["project status"]["info asks Fe for machine-readable project status"] = function()
  local fe = require("fe")
  fe.setup({ executable = "fe-test" })

  local original_system = vim.system
  local original_project_root = fe.project_root
  local received
  vim.system = function(argv, opts)
    received = { argv = argv, opts = opts }
  end
  fe.project_root = function()
    return "/work/game"
  end

  fe.info()

  vim.system = original_system
  fe.project_root = original_project_root
  fe.setup({})

  MiniTest.expect.equality(received.argv, { "fe-test", "project", "status", "--json" })
  MiniTest.expect.equality(received.opts.cwd, "/work/game")
  MiniTest.expect.equality(received.opts.text, true)
end

T["project status"]["rejects malformed JSON"] = function()
  local fe = require("fe")
  local status, err = fe.parse_project_status("{not json")

  MiniTest.expect.equality(status, nil)
  MiniTest.expect.no_equality(err, nil)
end

return T
