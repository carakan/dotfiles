-- diffview.nvim — git diff/history UI (phase 2)
local M = {}
function M.setup()
  require('diffview').setup({
    enhanced_diff_hl = true,
  })
end
return M
