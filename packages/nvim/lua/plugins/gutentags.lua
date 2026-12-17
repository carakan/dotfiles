-- plugins/gutentags.lua
-- Port of the only gutentags setting the legacy config had
-- (vimrc.local:203-204). Tag generation on write disabled for huge
-- monorepos; tags still generate on enter/project detect.
-- Statusline indicator lives in lualine.lua (legacy .vimrc.bundles:55).
-- Tag PICKER is fzf-lua tags on <leader>o (legacy fzf-preview.Ctags).

return {
  setup = function()
    vim.g.gutentags_generate_on_write = 0
  end,
}
