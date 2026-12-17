-- plugins/notify.lua
-- rcarriga/nvim-notify — noice compat layer for vim.notify. The repo's lua
-- module is named `notify` (NOT `nvim-notify`); the dotbot bundle dir carries
-- the disambiguating prefix.

return {
  setup = function()
    local ok, notify = pcall(require, 'notify')
    if not ok then return end
    notify.setup({
      timeout = 3000,
      max_width = 80,
      max_height = 16,
      fps = 30,
    })
  end,
}
