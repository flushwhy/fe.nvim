vim.opt.runtimepath:prepend(vim.fn.getcwd())
vim.cmd('runtime plugin/fe.lua')

local fe = require('fe')
assert(type(fe.run) == 'function')
assert(type(fe.setup) == 'function')
assert(vim.fn.exists(':Fe') == 2)
print('fe.nvim smoke tests passed')
