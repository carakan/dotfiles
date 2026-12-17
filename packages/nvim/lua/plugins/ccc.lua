-- ccc.nvim — color picker/converter (phase 2)
local M = {}
function M.setup()
  local ccc = require('ccc')
  ccc.setup({
    inputs = {
      ccc.input.cmyk,
    },
  })
end
return M
