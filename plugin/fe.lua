vim.api.nvim_create_user_command("Fe", function(opts)
  require("fe").run(opts.fargs)
end, {
  nargs = "+",
  complete = function(lead)
    local matches = {}
    for _, command in ipairs(require("fe").complete()) do
      if command:sub(1, #lead) == lead then
        table.insert(matches, command)
      end
    end
    return matches
  end,
  desc = "Run Fe CLI",
})
