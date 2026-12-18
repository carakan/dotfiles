-- colors/railscasts.lua — `:colorscheme railscasts` registration.
-- Theme module is lua/theme.lua; this shim declares g:colors_name so nvim's
-- :hiNormal reset cycle picks the right :hi-clear sequence, then loads the
-- theme module which mutates highlight groups.

require('theme')

vim.g.colors_name = 'railscasts'
