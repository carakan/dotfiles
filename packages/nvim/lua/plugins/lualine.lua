-- plugins/lualine.lua
-- Section structure preserved from legacy-lua-extracted.lua:259-411.
-- Theme table swapped: derived from the new railscasts palette via the
-- require'd theme module (theme.lua). Stripes onedark scaffolding.

return {
  setup = function()
    local onedark = require('lualine.themes.onedark')
    local p = require('theme').palette

    -- Section structure mirrors the legacy block exactly; only the colors
    -- shift to a railscasts-friendly ramp.
    onedark.normal.b.bg   = p.bg4
    onedark.normal.c.bg   = p.bg4
    onedark.normal.c.fg   = p.fg_cream
    onedark.normal.c.gui  = 'bold'
    onedark.inactive.b.bg = p.bg2
    onedark.inactive.c.bg = p.bg2
    onedark.inactive.c.fg = '#a8a494'

    require('lualine').setup({
      options = {
        icons_enabled = true,
        theme = onedark,
        disabled_filetypes = {},
        always_divide_middle = true,
        globalstatus = false,
      },
      sections = {
        lualine_a = { 'mode', 'searchcount' },
        lualine_b = { 'branch', 'diff', 'diagnostics' },
        lualine_c = {
          { 'filename', path = 1, shorting_target = 80 },
          { 'filetype', icon_only = true },
        },
        lualine_x = {
          'encoding',
          'fileformat',
          'filetype',
          -- gutentags statusline (legacy .vimrc.bundles:55 statusline+=%{gutentags#statusline()})
          {
            function() return vim.fn['gutentags#statusline']() end,
            cond = function() return vim.g.loaded_gutentags ~= nil end,
          },
        },
        lualine_y = { 'progress', 'tabs' },
        lualine_z = { 'location' },
      },
      inactive_sections = {
        lualine_a = {},
        lualine_b = {},
        lualine_c = { '%=', 'diff', { 'filename', path = 1, color = { gui = 'italic,bold' } } },
        lualine_x = { 'location' },
        lualine_y = {},
        lualine_z = {},
      },
      tabline = {},
      extensions = { 'fzf', 'fugitive', 'nvim-tree', 'quickfix' },
    })
  end,
}
