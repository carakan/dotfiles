-- octo.nvim — GitHub PRs/issues in nvim (phase 2)
local M = {}
function M.setup()
  require('octo').setup({
    picker = 'fzf-lua',
    picker_config = {
      use_emojis = true,
    },
    suppress_missing_scope = {
      projects_v2 = true,
    },
  })
end
return M
