-- plugins/scrollbar.lua
-- Full block, with Git* marks color-tweaked to match the new palette.
--
-- MIGRATED TO v2 on 2026-10-22 (nvim-scrollbar v2 replaces v1 on `main` on
-- 2026-11-16; guide: docs/migration.md, issue #121). v2 rejects v1 option
-- names outright, so the shape changed:
--   handlers      -> top-level `providers`
--   handle        -> `scrollbar.thumb`, and its `color` became
--                    `thumb.highlight.bg`
--   marks color   -> `marks.<Type>.highlight.fg`
--   folds = 1000  -> `scrollbar.unit = "screenline"` (v2 has no line-count
--                    limit; screenline is what actually accounts for folds and
--                    wrapped lines, which is why `folds` was set before)
--   show / show_in_active_only / max_lines moved into the `scrollbar` block
-- Top level now accepts only set_highlights, exclude, providers, marks,
-- scrollbar and minimap. `cursor`, `diagnostic` and `search` providers are on
-- by default in v2, and search is native (no nvim-hlslens needed).

return {
  setup = function()
    local p = require('theme').palette

    -- Git mark colors, migrated from the v1 `hi` table (vimrc.local:280-285;
    -- v1 names ScrollbarGit*Handle). v2 renamed the overlap groups to *Thumb
    -- and the renderer draws *Thumb, so the old names colored a dead alias
    -- and the thumb segments lost their inversion. Defined BEFORE setup so
    -- the highlights fix (23ab49d) treats them as the final public
    -- definitions when it builds the derived groups; re-applied on
    -- ColorScheme (autocmd registered after setup, so it runs after the
    -- plugin's own handler) so a theme switch doesn't drop them.
    local git_mark_highlights = function()
      vim.api.nvim_set_hl(0, 'ScrollbarGitAdd',         { bg = '#008700', fg = '#b9eeb8' })
      vim.api.nvim_set_hl(0, 'ScrollbarGitAddThumb',    { bg = '#b9eeb8', fg = '#008700' })
      vim.api.nvim_set_hl(0, 'ScrollbarGitChange',      { bg = '#573054', fg = '#C643C6' })
      vim.api.nvim_set_hl(0, 'ScrollbarGitChangeThumb', { bg = '#C643C6', fg = '#573054' })
      vim.api.nvim_set_hl(0, 'ScrollbarGitDelete',      { bg = '#FF5D4F', fg = '#ff8378' })
      vim.api.nvim_set_hl(0, 'ScrollbarGitDeleteThumb', { bg = '#ff8378', fg = '#FF5D4F' })
    end
    git_mark_highlights()
    require('scrollbar').setup({
      set_highlights = true,
      providers = {
        gitsigns = true,  -- cursor/diagnostic/search are defaults in v2
      },
      marks = {
        Cursor    = { highlight = { fg = '#afafaf' }, text = '◂', priority = 3 },
        Search    = { highlight = { fg = p.blue },   text = { '-', '=' } },
        Error     = { highlight = { fg = '#FF5D4F' }, text = { '-', '=' } },
        Warn      = { highlight = { fg = '#FABD2F' }, text = { '-', '=' } },
        Info      = { highlight = { fg = '#458599' }, text = { '-', '=' } },
        Hint      = { highlight = { fg = '#689D6A' }, text = { '-', '=' } },
        Misc      = { highlight = { fg = '#B16286' }, text = { '-', '=' } },
        GitAdd    = { highlight = { fg = '#a4d2a2' }, text = '┃' },
        GitChange = { highlight = { fg = '#5b1f5b' }, text = '┃' },
        GitDelete = { highlight = { fg = '#ff8378' }, text = '┃' },
      },
      scrollbar = {
        show = true,
        visibility = 'all',   -- was show_in_active_only = false
        max_lines = false,
        unit = 'screenline',  -- was folds = 1000
        thumb = {
          text = ' ',
          highlight = { bg = '#6f6f6f' },  -- was handle.color
          hide_if_all_visible = true,
          blend = 40,
        },
      },
    })
    vim.api.nvim_create_autocmd('ColorScheme', {
      group = vim.api.nvim_create_augroup('ScrollbarGitColors', { clear = true }),
      callback = git_mark_highlights,
    })
  end,
}