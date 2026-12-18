-- worktrees.nvim — <leader>wtc/wts/wtd (phase 2)
local M = {}
function M.setup()
  require('worktrees').setup({
    base_path = '..',
    mappings = {
      create = '<leader>wtc',
      delete = '<leader>wtd',
      switch = '<leader>wts',
    },
  })
end
return M
