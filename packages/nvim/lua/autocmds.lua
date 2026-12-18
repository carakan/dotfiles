-- autocmds.lua — layer 2c
-- File-type associations from vimrc.local:36-40. Diag/highlight-group name
-- resolution happens elsewhere (noice.lua owns the diagnostic-sign loop).

local function on_filetype_for(patterns, ft)
  vim.api.nvim_create_autocmd({ 'BufRead', 'BufNewFile' }, {
    pattern = patterns,
    callback = function(args)
      vim.bo[args.buf].filetype = ft
    end,
  })
end

on_filetype_for({ '*.html.erb' },          'eruby.html')
on_filetype_for({ '*.html.eex' },          'eelixir.html')
on_filetype_for({ '*.eex', '*.heex', '*.leex', '*.sface', '*.lexs' }, 'eelixir.html')
on_filetype_for({ 'mix.lock' },            'elixir')
on_filetype_for({ '*.scss' },              'scss.css')

-- ColorScheme guard: paints the IndentBlankline* groups so any new
-- colorscheme keeps the indent-stripe look. Done here (not in theme.lua)
-- to avoid forcing a recolor order across layers.
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('RailsCastsIndentGuides', { clear = true }),
  callback = function()
    local ok, hl = pcall(vim.api.nvim_set_hl, 0, 'IndentBlanklineIndent1',
      { bg = '#332717', blend = 0, nocombine = true })
    if not ok then vim.api.nvim_set_hl(0, 'IndentBlanklineIndent1', { bg = '#332717' }) end
    vim.api.nvim_set_hl(0, 'IndentBlanklineIndent2', { bg = '#332b36' })
  end,
  desc = 'Keep indent stripes after colorscheme switch',
})

-- High-contrast MatchParen (vimrc.local:282)
vim.api.nvim_set_hl(0, 'MatchParen', { bg = '#422200', fg = 'NONE', bold = true, italic = true, blend = 25 })
