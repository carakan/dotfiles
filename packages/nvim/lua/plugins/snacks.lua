-- plugins/snacks.lua
-- Verbatim from legacy-lua-extracted.lua:739-766 — exact enabled modules list.
--
-- Message noise filter (ported 2026-11-25 from the legacy config): one place to
-- decide which notifications are silenced. This is snacks' own notifier filter
-- — `filter` runs when a notification is queued, and returning false hides the
-- toast (the message is still recorded in the notifier history, so nothing is
-- lost).
--
-- Note the two channels: this only covers notifications (vim.notify). C-level
-- messages (`:messages` output and errors raised by nvim's own callback layer)
-- bypass vim.notify entirely - wrapping vim.api.nvim_echo catches none of them,
-- and noice's messages view has no content filter (only view/view_error
-- routing).
--
-- NVIM_MSG_FILTER_DEBUG=1 logs what was dropped to stdpath('log')/msg-filter.log
-- instead of discarding it silently.
local MSG_NOISE = {
  'attempt to call method',      -- treesitter callback error (nvim >= 0.12 node API)
  'Decoration provider',         -- ... reported as a decoration provider
  'vim/treesitter%.lua',
}

return {
  setup = function()
    local msg_debug = vim.env.NVIM_MSG_FILTER_DEBUG == '1'

    require('snacks').setup({
      bigfile = { enabled = true },
      dashboard = { enabled = false },
      explorer = { enabled = false },
      indent = {
        enabled = true,
        char = ' ',
        hl = { 'IndentBlanklineIndent1', 'IndentBlanklineIndent2' },
      },
      image = { enabled = true },
      lazygit = {
        enabled = true,
        configure = false,
        win = {
          style = 'lazygit',
          wo = {
            winhighlight = 'NormalFloat:Normal,FloatBorder:Normal',
            winblend = 0,
          },
        },
      },
      input = { enabled = false },
      notifier = {
        enabled = true,
        filter = function(notif)
          local text = type(notif.msg) == 'string' and notif.msg or vim.inspect(notif.msg)
          for _, pat in ipairs(MSG_NOISE) do
            if text:find(pat) then
              if msg_debug then
                local f = vim.fn.stdpath('log') .. '/msg-filter.log'
                vim.fn.writefile({ os.date('%Y-%m-%d %H:%M:%S') .. ' dropped: ' .. text }, f)
              end
              return false
            end
          end
          return true
        end,
      },
      picker = { enabled = false },
      quickfile = { enabled = true },
      scope = { enabled = true },
      statuscolumn = { enabled = false }, -- RESTORED statuscol.nvim 2026-09-08
      words = { enabled = true },
      zoom = { enabled = true }, -- ZoomWinTab cover (<C-w>z), RETIRED-REPLACEMENTS.md
    })
  end,
}
