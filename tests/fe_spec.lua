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

return T
