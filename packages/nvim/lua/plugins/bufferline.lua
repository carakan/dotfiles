-- plugins/bufferline.lua
-- Full custom highlights block copied verbatim from
-- legacy-lua-extracted.lua:47-155. Phase 1 keeps the onedark-orange-leaning
-- look that pre-dates the new railscasts palette (user's current look).

return {
  setup = function()
    require('bufferline').setup({
      options = {
        numbers = 'none',
        buffer_close_icon = '',
        modified_icon = '',
        close_icon = '',
        left_trunc_marker = '',
        right_trunc_marker = '',
        max_name_length = 25,
        tab_size = 25,
        diagnostics = 'nvim_lsp',
        show_tab_indicators = true,
        show_buffer_close_icons = true,
        separator_style = 'slant',
        always_show_bufferline = true,
        sort_by = 'relative_directory',
        modified_icon = '',
        hover = {
          enabled = true,
          delay = 200,
          reveal = { 'close' },
        },
        diagnostics_indicator = function(count, level, diagnostics_dict, context)
          local icon = level:match('error') and '' or ''
          return ' ' .. icon .. count
        end,
      },
      highlights = {
        background = {
          fg = '#3e4451',
          bg = '#181621',
        },
        fill = {
          fg = '#c9a35c',
          bg = '#160a00',
        },
        buffer_selected = {
          fg = '#d6d1c7',
          bg = '#282c34',
          bold = true,
        },
        buffer_visible = {
          fg = '#564b3a',
          bg = '#181621',
          italic = true,
          bold = true,
        },
        close_button_visible = {
          fg = '#3e4451',
          bg = '#181621',
        },
        close_button = {
          fg = '#3e4451',
          bg = '#181621',
        },
        close_button_selected = {
          fg = '#a53726',
          bg = '#282c34',
        },
        separator = {
          fg = '#160a00',
          bg = '#181621',
        },
        separator_visible = {
          fg = '#160a00',
          bg = '#181621',
        },
        separator_selected = {
          fg = '#160a00',
          bg = '#282c34',
        },
        indicator_selected = {
          fg = '#ccaaff',
          bg = '#282c34',
        },
        modified_selected = {
          fg = '#ffffff',
          bg = '#282c34',
        },
        warning = {
          fb = '#4f4a3c',
          bg = '#181621',
        },
        warning_visible = {
          fb = '#4f4a3c',
          bg = '#181621',
        },
        warning_selected = {
          fg = '#d3c28f',
          bg = '#282c34',
        },
        warning_diagnostic_selected = {
          fg = '#f9b145',
          bg = '#282c34',
          italic = false,
          bold = false,
        },
        error_selected = {
          fg = '#d6b39e',
          bg = '#282c34',
        },
        error_diagnostic_selected = {
          fg = '#F47454',
          bg = '#282c34',
          italic = false,
          bold = false,
        },
      },
    })
  end,
}
