-- plugins/noice.lua
-- Full block from legacy-lua-extracted.lua:698-729. Also installs the
-- diagnostic-signs bridge (icon table + nvim.diagnostic.config) so the
-- legacy bare-glyph regression on 0.12+ doesn't reappear.

return {
  setup = function()
    local n = require('noice')

    n.setup({
      lsp = {
        override = {
          ['vim.lsp.util.convert_input_to_markdown_lines'] = true,
          ['vim.lsp.util.stylize_markdown'] = true,
          ['cmp.entry.get_documentation'] = true,
        },
      },
      presets = {
        bottom_search = false,
        command_palette = false,
        long_message_to_split = true,
        inc_rename = false,
        lsp_doc_border = false,
      },
      views = {
        cmdline_popup = {
          border = {
            style = 'none',
            padding = { 2, 3 },
          },
          filter_options = {},
          win_options = {
            winhighlight = 'NormalFloat:NormalFloat,FloatBorder:FloatBorder',
          },
        },
      },
      messages = {
        view_search = false,
      },
    })

    -- Diagnostic-sign icons (legacy-sign path + nvim 0.12 vim.diagnostic.config
    -- fix — both go through the same glyph table to keep them in lockstep).
    local signs = { Error = '', Warn = '', Hint = '', Info = '' }
    for type, icon in pairs(signs) do
      local hl = 'DiagnosticSign' .. type
      local linehl = 'DiagnosticUnderline' .. type
      vim.fn.sign_define(hl, { text = icon, texthl = hl, numhl = '' })
      -- vim.sign_define knows it was an internal flag, but fill linehl for hls.
      vim.api.nvim_set_hl(0, linehl, { fg = 'NONE', underline = true })
    end

    pcall(vim.diagnostic.config, {
      signs = {
        text = {
          [vim.diagnostic.severity.ERROR] = signs.Error,
          [vim.diagnostic.severity.WARN]  = signs.Warn,
          [vim.diagnostic.severity.INFO]  = signs.Info,
          [vim.diagnostic.severity.HINT]  = signs.Hint,
        },
      },
    })
  end,
}
