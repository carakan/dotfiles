-- plugins/matchup.lua
-- vim-matchup restored at user request (was commented in .vimrc.bundles:25
-- but user wants the % enhancement functional). Legacy had zero config —
-- defaults stand; only the nvim-recommended offscreen preview is set.

return {
  setup = function()
    pcall(function()
      vim.g.matchup_matchparen_offscreen = { method = 'popup' }
    end)
  end,
}
