-- plugins/web-devicons.lua
-- Custom icon block (legacy-lua-extracted.lua:499-540) + setup defaults
-- (line 541-548).

return {
  setup = function()
    local di = require('nvim-web-devicons')
    if di.set_icon then
      pcall(di.set_icon, {
        ['config.ru'] = { icon = '', color = '#e84e4e', name = 'ConfigRu' },
        erb           = { icon = '',      color = '#e84e4e', name = 'Erb' },
        ['Gemfile$']  = { icon = '',      color = '#e84e4e', name = 'Gemfile' },
        haml          = { icon = '',      color = '#e84e4e', name = 'Haml' },
        md            = { icon = '',      color = '#519aba', name = 'Md' },
        rake          = { icon = '',      color = '#e84e4e', name = 'Rake' },
        rakefile      = { icon = '',      color = '#e84e4e', name = 'Rakefile' },
        rb            = { icon = '',      color = '#e84e4e', name = 'Rb' },
      })
    end
    if di.setup then
      di.setup({
        color_icons = true,
        default = true,
      })
    end
  end,
}
