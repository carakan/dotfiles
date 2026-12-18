-- vim-test + tslime — run tests in the current tmux pane (phase 2)
local M = {}
function M.setup()
  vim.g['test#strategy'] = 'tslime'
  vim.g['test#elixir#exunit#options'] = {
    nearest = '--trace --color',
    file = '--trace --color',
    suite = '--trace --color',
  }
  vim.g.tslime_always_current_session = 1
  vim.g.tslime_always_current_window = 1
end
return M
