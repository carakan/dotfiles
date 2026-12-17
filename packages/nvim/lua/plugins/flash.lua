-- plugins/flash.lua
-- Minimal setup: {} per legacy-lua-extracted.lua:731. The visual `S` override
-- is undone in plugins/surround.lua AFTER this loads.

return {
  setup = function()
    require('flash').setup({})
  end,
}
