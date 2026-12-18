-- cmds.lua — layer 2b
-- User commands. Phase 1 only needs the legacy `Find` grep wrapper.

vim.api.nvim_create_user_command('Find', function(opts)
  local q = opts.args or ''
  require('fzf-lua').live_grep({ rg_opts = '--column --line-number --no-heading --fixed-strings --follow --hidden --glob "!{.git/*,*.lock}" --color always ' .. (q ~= '' and ('-- ' .. vim.fn.shellescape(q)) or '') })
end, { bang = true, nargs = '*', desc = 'Grep via fzf-lua (replaces legacy :Find)' })
