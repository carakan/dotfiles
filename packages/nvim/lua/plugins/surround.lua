-- plugins/surround.lua
-- nvim-surround setup + the visual-S fix from
-- legacy-lua-extracted.lua:731-734. Order matters: flash.nvim is loaded
-- before surround in plugins.lua, so flash takes `S` first; we delete and
-- re-bind here.

return {
  setup = function()
    require('nvim-surround').setup({})

    -- Phase-1 §B.2 of KEYMAP-COLLISIONS.md: flash.nvim stole visual `S` for
    -- its 2-char jump. Restore it to nvim-surround's wrap-selection Plug.
    pcall(vim.keymap.del, 'x', 'S')
    vim.keymap.set('x', 'S', '<Plug>(nvim-surround-visual)',
      { remap = true, silent = true, desc = 'Surround wrap selection' })
  end,
}
