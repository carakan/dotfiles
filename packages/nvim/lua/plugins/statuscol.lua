-- plugins/statuscol.lua
-- Restored 2026-09-08 (snacks.statuscolumn didn't work out) — verbatim port
-- of legacy-lua-extracted.lua:653-696, with statuscol shipped _G.ScFa/ScSa/ScLa
-- dispatchers used as `click = 'v:lua.ScFa'`.

return {
  setup = function()
    local builtin = require('statuscol.builtin')
    require('statuscol').setup({
      ft_ignore = {
        'help', 'dashboard', 'noice', 'NvimTree', 'fugitive', 'git', 'fzf', 'ccc-ui',
      },
      clickhandlers = {
        Lnum = function(args)
          pcall(vim.api.nvim_win_set_cursor, args.mousepos.winid, { args.mousepos.line, 0 })
        end,
        FoldOpen = function(args)
          pcall(function()
            vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
            vim.cmd('silent! normal! zc')
          end)
        end,
        FoldClose = function(args)
          pcall(function()
            vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
            vim.cmd('silent! normal! zo')
          end)
        end,
        ['^Diagnostic'] = function(args)
          pcall(function()
            vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
            vim.diagnostic.open_float(nil, { focusable = true, border = 'rounded', source = 'if_many' })
          end)
        end,
        ['^GitSigns'] = function(args)
          pcall(function()
            vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
            require('gitsigns').preview_hunk()
          end)
        end,
      },
      segments = {
        { text = { builtin.lnumfunc }, click = 'v:lua.ScLa' },
        {
          text = { builtin.foldfunc },
          hl = 'FoldColumn',
          click = 'v:lua.ScFa',
        },
        { text = { ' ', '%s' }, condition = { builtin.not_empty, true }, click = 'v:lua.ScSa' },
      },
    })
  end,
}
