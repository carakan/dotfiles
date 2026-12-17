-- plugins/bookmarks.lua
-- vim-bookmarks cover (RETIRED-REPLACEMENTS.md). tomasky/bookmarks.nvim,
-- mapped to the vim-bookmarks default key family. Legacy sign glyph from
-- vimrc.local:240 (g:bookmark_sign = '').
-- API verified empirically: exports are metatable-backed; bookmark_toggle /
-- _ann / _next / _prev / _list / _clean / _clear_all all callable directly.

return {
  setup = function()
    pcall(function()
      require('bookmarks').setup({
        save_file = vim.fn.stdpath('data') .. '/bookmarks',
        sign_priority = 8,
        signs = {
          add = { text = '' },
        },
      })
      local bm = require('bookmarks')
      local map = vim.keymap.set
      map('n', 'mm', bm.bookmark_toggle, { desc = 'Bookmark toggle line' })
      map('n', 'mi', bm.bookmark_ann, { desc = 'Bookmark annotate' })
      map('n', 'mn', bm.bookmark_next, { desc = 'Bookmark next' })
      map('n', 'mp', bm.bookmark_prev, { desc = 'Bookmark previous' })
      map('n', 'ma', bm.bookmark_list, { desc = 'Bookmark list -> quickfix' })
      map('n', 'mc', bm.bookmark_clean, { desc = 'Bookmark clear buffer' })
      map('n', 'mx', bm.bookmark_clear_all, { desc = 'Bookmark clear all' })
      -- legacy <leader>b (fzf-preview.Bookmarks via coc) -> all-bookmarks quickfix
      map('n', '<leader>b', bm.bookmark_list, { desc = 'Bookmarks' })
    end)
  end,
}
