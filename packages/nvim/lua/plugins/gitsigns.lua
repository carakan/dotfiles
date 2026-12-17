-- plugins/gitsigns.lua
-- Verbatim port of legacy-lua-extracted.lua:221-258.

return {
  setup = function()
    require('gitsigns').setup({
      signs = {
        add          = { text = '▍' },
        change       = { text = '▍' },
        delete       = { text = '▸' },
        topdelete    = { text = '◂' },
        changedelete = { text = '◂' },
        untracked    = { text = '│' },
      },
      signs_staged = {
        add          = { text = '▍' },
        change       = { text = '▍' },
        delete       = { text = '▸' },
        topdelete    = { text = '◂' },
        changedelete = { text = '◂' },
        untracked    = { text = '│' },
      },
      signcolumn = true,
      numhl      = false,
      linehl     = false,
      word_diff  = false,
      current_line_blame = true,
      current_line_blame_opts = {
        virt_text = true,
        virt_text_pos = 'eol',
        delay = 100,
        ignore_whitespace = false,
      },
      current_line_blame_formatter = ' <author>, <author_time:%Y-%m-%d> - <summary> <abbrev_sha>',
      preview_config = {
        border = 'single',
        style = 'minimal',
        relative = 'cursor',
        row = 1,
        col = 1,
      },
      signs_staged_enable = true,
    })
  end,
}
