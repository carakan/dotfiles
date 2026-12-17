-- ============================================================================
-- LEGACY LUA EXTRACTION — LIVE SOURCE (loaded by the legacy config)
-- ============================================================================
-- vimrc.local no longer embeds the lua block: at the exact point where
-- `lua << EOF … EOF` used to run, it now calls:
--     lua dofile(vim.fn.expand('~/.dotfiles/packages/nvim/legacy-lua-extracted.lua'))
-- Execution order is preserved (same position in the file).
--
-- History:
--   2026-09-04 created as step-0 review artifact (all legacy Lua inventoried)
--   2026-09-04 step-0 collision fixes folded in (flash visual-S restored to nvim-surround)
--   2026-09-04 became the live source — vimrc.local's embedded block deleted
--
-- Sources: ~/.vimrc.local (= dotfiles/packages/vim/vimrc.local)
--   - SECTION 1: inline <cmd>lua keymap expressions (commented reference —
--     these stay as vimscript mappings in vimrc.local)
--   - SECTION 2: the former `lua << EOF` block, verbatim
-- Requires plugin context (fzf-lua, gitsigns, noice, snacks, ...).
-- Migration note: the treesitter block below uses the LEGACY
-- require('nvim-treesitter.configs').setup API (pre-main-branch rewrite);
-- it must be rewritten, not ported verbatim.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- SECTION 1 — inline Lua inside vimscript keymaps (verbatim, commented)
-- These become native vim.keymap.set() calls in the new config.
-- ----------------------------------------------------------------------------
-- :163  nnoremap <leader>ag  <cmd>lua require('fzf-lua').grep()<CR>
-- :215  nnoremap <c-c>       <cmd>lua require('fzf-lua').commands()<CR>
-- :216  nnoremap <c-p>       <cmd>lua require('fzf-lua').files()<CR>
-- :217  nnoremap <c-t>       <cmd>lua require('fzf-lua').buffers()<CR>
-- :218  nnoremap <silent> <leader>ss <cmd>lua require('fzf-lua').live_grep()<cr>
-- :219  vnoremap <silent> <leader>ss <cmd>lua require('fzf-lua').grep_visual()<cr>
-- :220  nnoremap <silent> <leader>sh <cmd>lua require('fzf-lua').live_grep({ rg_opts = '-u', prompt = 'Rg -u❯ ' })<cr>
-- :221  vnoremap <silent> <leader>sh <cmd>lua require('fzf-lua').grep_visual({ rg_opts = 'u', prompt = 'Rg -u❯ ' })<cr>
-- :222  nnoremap <silent> <leader>sw <cmd>lua require('fzf-lua').grep_cword()<cr>
-- :223  nnoremap <silent> <leader>sW <cmd>lua require('fzf-lua').grep_cWORD()<cr>
-- :224  nnoremap <silent> <leader>sl <cmd>lua require('fzf-lua').grep_last()<cr>
-- :232  nnoremap <leader>m   <cmd>lua require('fzf-lua').keymaps()<CR>
-- :236  nnoremap <silent> <leader>M <cmd>lua require('fzf-lua').resume()<cr>

-- ----------------------------------------------------------------------------
-- SECTION 2 — the former `lua << EOF` block, verbatim (now executed via dofile)
-- ----------------------------------------------------------------------------
vim.g.colors_name = 'new-railscasts';

-- ── Diagnostic underlines: curly (undercurl) + severity colour ───────────
-- The live theme (new-railscasts) defines DiagnosticUnderline* with
-- `gui=undercurl` + `guisp=…` ONLY. Both are GUI-only attributes: a terminal
-- ignores them, so vim fell back to a plain STRAIGHT underline drawn in the
-- default foreground colour (white-ish) — the "white straight underline"
-- symptom. nvim's `undercurl` attribute is applied to the terminal as well,
-- and `sp` becomes SGR 58 (special underline colour). kitty renders both
-- (Smulx/Setulc) and tmux 3.8 forwards them.
-- Colours are the same palette the new modular theme uses
-- (packages/nvim/lua/theme.lua → palette.undercurl_*), so the FLIP cutover
-- looks identical. Defined before the requires below so they survive even if
-- a plugin load aborts this file.
local diagnostic_underline_colors = {
  Error = "#891900",
  Warn  = "#a82103",
  Info  = "#d32a00",
  Hint  = "#5cbe97",
}
local function apply_diagnostic_underlines()
  for severity, color in pairs(diagnostic_underline_colors) do
    vim.api.nvim_set_hl(0, "DiagnosticUnderline" .. severity, {
      undercurl = true,
      sp = color,
    })
  end
end
apply_diagnostic_underlines()
-- The theme redefines these groups on every colourscheme change, so re-apply
-- them afterwards (same pattern as the Scrollbar* groups below).
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("DiagnosticUnderline", { clear = true }),
  callback = apply_diagnostic_underlines,
})

require("nvim-surround").setup({});
require("bufferline").setup({
        options = {
          numbers = "none",
          buffer_close_icon = "",
          modified_icon = "",
          close_icon = "󱎘",
          left_trunc_marker = "",
          right_trunc_marker = "",
          max_name_length = 25,
          tab_size = 25,
          diagnostics = "nvim_lsp",
          show_tab_indicators = true,
          show_buffer_close_icons = true,
          separator_style = "slant",
          always_show_bufferline = true,
          sort_by = 'relative_directory',
          modified_icon = "",
          hover = {
            enabled = true,
            delay = 200,
            reveal = { 'close' }
          },
          diagnostics_indicator = function(count, level, diagnostics_dict, context)
            local icon = level:match("error") and "" or ""
            return " " .. icon .. count
          end
        },
        highlights = {
          background = {
            fg = "#3e4451",
            bg = "#181621",
          },
          fill = {
            fg = "#c9a35c",
            bg = "#160a00",
          },
          buffer_selected = {
            fg = "#d6d1c7",
            bg = "#282c34",
            bold = true,
          },
          buffer_visible = {
            fg = "#564b3a",
            bg = "#181621",
            italic = true,
            bold = true,
          },
          close_button_visible = {
            fg = "#3e4451",
            bg = "#181621",
          },
          close_button = {
            fg = "#3e4451",
            bg = "#181621",
          },
          close_button_selected = {
            fg = "#a53726",
            bg = "#282c34",
          },
          separator = {
            fg = "#160a00",
            bg = "#181621",
          }, 
          separator_visible = {
            fg = "#160a00",
            bg = "#181621",
          },
          separator_selected = {
            fg = "#160a00",
            bg = "#282c34",
          },
          indicator_selected = {
            fg = "#ccaaff",
            bg = "#282c34",
          },
          modified_selected = {
            fg = "#ffffff",
            bg = "#282c34",
          },
          warning = {
            fb = "#4f4a3c",
            bg = "#181621",
          },
          warning_visible = {
            fb = "#4f4a3c",
            bg = "#181621",
          },
          warning_selected = {
            fg = "#d3c28f",
            bg = "#282c34",
          },
          warning_diagnostic_selected = {
            fg = "#f9b145",
            bg = "#282c34",
            italic = false,
            bold = false,
          },
          error_selected = {
            fg = "#d6b39e",
            bg = "#282c34",
          },
          error_diagnostic_selected = {
            fg = "#F47454",
            bg = "#282c34",
            italic = false,
            bold = false,
          },
        }
})
require('hlslens').setup({
  calm_down = true,
  virt_priority = 2,
  nearest_only = true,
  override_lens = function(render, posList, nearest, idx, relIdx)
    local sfw = vim.v.searchforward == 1
    local indicator, text, chunks
    local absRelIdx = math.abs(relIdx)
    if absRelIdx > 1 then
      indicator = ('%d%s'):format(absRelIdx, sfw ~= (relIdx > 1) and ' ▲' or '▼')
    elseif absRelIdx == 1 then
      indicator = sfw ~= (relIdx == 1) and ' ▲' or '▼'
    else
      indicator = ''
    end
    local lnum, col = unpack(posList[idx])
    if nearest then
      local cnt = #posList
      if indicator ~= '' then
        text = ('[%s %d/%d]'):format(indicator, idx, cnt)
      else
        text = ('[%d/%d]'):format(idx, cnt)
      end
      chunks = {{' ', 'Ignore'}, {text, 'HlSearchLensNear'}}
    else
      text = ('[%s %d]'):format(indicator, idx)
      chunks = {{' ', 'Ignore'}, {text, 'HlSearchLens'}}
    end
    render.setVirt(0, lnum - 1, col - 1, chunks, nearest)
  end
})
vim.cmd [[highlight IndentBlanklineIndent1 guibg=#332717 gui=nocombine]]
vim.cmd [[highlight IndentBlanklineIndent2 guibg=#332b36 gui=nocombine]]
-- indent-blankline REMOVED 2026-09-04 — snacks.indent replaces it (keeps these
-- IndentBlanklineIndent1/2 highlight groups, see the snacks.setup indent block below)

require("smartcolumn").setup(
  {
    colorcolumn = { "80", "120", "150" },
    disabled_filetypes = { 
      'help', 'dashboard', 'noice', 'NvimTree', 'fugitive', 'git', 'fzf', 'ccc-ui'
    },
    scope = "window",
  }
)
require('bqf').setup({
    auto_enable = true,
    preview = {
        win_height = 12,
        win_vheight = 12,
        delay_syntax = 80,
        border_chars = {'│', '│', '─', '─', '╭', '╮', '╰', '╯', '█'}
    },
    func_map = {
        vsplit = '',
        ptogglemode = 'z,',
        stoggleup = ''
    },
    filter = {
        fzf = {
            action_for = {['ctrl-s'] = 'split'},
            extra_opts = {'--bind', 'ctrl-o:toggle-all', '--prompt', '> '}
        }
    }
})
require('gitsigns').setup({
  signs = {
    add          = { text = '▍' },
    change       = { text = '▍' },
    delete       = { text = '▸' },
    topdelete    = { text = '◂' },
    changedelete = { text = '◂' },
    untracked    = { text = '│' },
  },
  signs_staged = {
    add          = { text = '▍' },
    change       = { text = '▍' },
    delete       = { text = '▸' },
    topdelete    = { text = '◂' },
    changedelete = { text = '◂' },
    untracked    = { text = '│' },
  },
  signcolumn = true,  -- Toggle with `:Gitsigns toggle_signs`
  numhl      = false, -- Toggle with `:Gitsigns toggle_numhl`
  linehl     = false, -- Toggle with `:Gitsigns toggle_linehl`
  word_diff  = false, -- Toggle with `:Gitsigns toggle_word_diff`
  current_line_blame = true,
  current_line_blame_opts = {
    virt_text = true,
    virt_text_pos = 'eol',
    delay = 100,
    ignore_whitespace = false,
  },
  current_line_blame_formatter = ' <author>, <author_time:%Y-%m-%d> - <summary> <abbrev_sha>',
  preview_config = {
    border = 'single',
    style = 'minimal',
    relative = 'cursor',
    row = 1,
    col = 1
  },
  signs_staged_enable = true,
})
local custom_onedark = require'lualine.themes.onedark'
custom_onedark.normal.b.bg = '#444444'
custom_onedark.normal.c.bg = '#444444'
custom_onedark.normal.c.fg = '#bfbbae'
custom_onedark.normal.c.gui = 'bold'
custom_onedark.inactive.b.bg = '#353535'
custom_onedark.inactive.c.bg = '#353535'
custom_onedark.inactive.c.fg = '#a8a494'

-- fzf-lua — single source of truth: lua/plugins/fzf-lua.lua (enhanced 2026-09
-- against upstream doc/fzf-lua-opts.txt; git icons, stash delta preview, bat
-- theme, chafa/snacks previews all preserved there). The block that lived here
-- was removed: it carried a duplicate `winopts` key whose second table silently
-- discarded the window geometry (height/width/row/col). Loading instead of
-- duplicating keeps the legacy config and the FLIP plugin dir in lockstep:
dofile(vim.fn.expand('~/.dotfiles/packages/nvim/lua/plugins/fzf-lua.lua')).setup()

require("gx").setup({
  handlers = {
    plugin = true, -- open plugin links in lua (e.g. packer, lazy, ..)
    github = true, -- open github issues
    brewfile = true, -- open Homebrew formulaes and casks
    package_json = true, -- open dependencies from package.json
    search = true, -- search the web/selection on the web if nothing else is found
  },
  handler_options = {
    search_engine = "google", -- you can select between google, bing, duckduckgo, and ecosia
  },
})

require("diffview").setup({
  enhanced_diff_hl = true,
})
-- neogit REMOVED 2026-09-08 — replaced by snacks.lazygit (see <leader>gg + Git section in NEOVIM-USAGE.md)
vim.keymap.set('n', '<leader>gg', function() Snacks.lazygit.open() end, { silent = true, desc = 'LazyGit' })
-- multicursor-nvim REMOVED 2026-09-04 — native 0.13 multicursor (see trial block at bottom)
-- require("force-cul").setup();

-- require('multicursors').setup {
--     hint_config = {
--         float_opts = {
--             border = 'rounded',
--         },
--         position = 'bottom-right',
--     },
--     generate_hints = {
--         normal = true,
--         insert = true,
--         extend = true,
--         config = {
--             column_count = 1,
--         },
--     },
-- }
require("markview").setup({});

require('lualine').setup({
  options = {
    icons_enabled = true,
    theme = custom_onedark,
    disabled_filetypes = {},
    always_divide_middle = true,
    globalstatus = false,
  },
  sections = {
    lualine_a = {'mode', 'searchcount'},
    lualine_b = {'branch', 'diff', 'diagnostics'},
    lualine_c = {{'filename', path = 1, shorting_target = 80}, {'filetype', icon_only = true}},
    lualine_x = {'encoding', 'fileformat', 'filetype'},
    lualine_y = {'progress', 'tabs'},
    lualine_z = {'location'}
  },
  inactive_sections = {
    lualine_a = {},
    lualine_b = {},
    lualine_c = {"%=", 'diff', {'filename', path = 1, color = { gui = 'italic,bold' }}},
    lualine_x = {'location'},
    lualine_y = {},
    lualine_z = {}
  },
  tabline = {},
  extensions = {'fzf', 'fugitive', 'nvim-tree', 'quickfix'},
})
-- nvim-treesitter `main` (the rewrite) dropped the per-language `configs` module
-- and the `matchup`/`autotag`/`playground`/`incremental_selection`/`folding`
-- options that lived in it. What remains: parsers + queries + indent (plugin),
-- highlighting (Neovim's own), textobjects (their own plugin).
-- `ensure_installed` is now `languages`; `highlight` is Neovim's, so it is not
-- configured here (nvim's built-in highlighter runs it, as before).
require('nvim-treesitter').setup({
  -- Where the parsers already live (master's default install dir; nvim also
  -- has this on its runtimepath). The rewrite defaults to stdpath('data')/site,
  -- which would re-download every parser into a second location.
  install_dir = '/usr/local/lib/nvim',
  languages = {
    'bash', 'css', 'comment', 'diff', 'dockerfile', 'eex', 'elixir', 'embedded_template', 'erlang',
    'git_rebase', 'git_config', 'gitattributes', 'gitcommit', 'gitignore', 'glimmer', 'gpg',
    'graphql', 'html', 'http', 'heex', 'javascript', 'json', 'json5', 'jsonc', 'lua',
    'markdown', 'markdown_inline', 'pem', 'php', 'python', 'readline', 'regex', 'ruby', 'rust',
    'scss', 'ssh_config', 'sql', 'toml', 'tsx', 'typescript', 'vim', 'vue', 'xml', 'yaml'
  },
})
require('nvim-treesitter-textobjects').setup({
  select = {
    lookahead = true, -- Automatically jump forward to textobj, similar to targets.vim
  },
  move = {
    set_jumps = true, -- whether to set jumps in the jumplist
  },
})
-- The rewrite no longer registers the keymaps itself; they are defined here.
-- Same bindings as the old nvim-treesitter master config.
local ts_select = function(query)
  require('nvim-treesitter-textobjects.select').select_textobject(query, 'textobjects')
end
for _, pair in ipairs({
  { 'ak', '@block.outer' },
  { 'ik', '@block.inner' },
  { 'ac', '@class.outer' },
  { 'ic', '@class.inner' },
  { 'af', '@function.outer' },
  { 'if', '@function.inner' },
  { 'aa', '@parameter.outer' },
  { 'ia', '@parameter.inner' },
}) do
  vim.keymap.set({ 'x' }, pair[1], function() ts_select(pair[2]) end, { desc = 'textobject ' .. pair[2] })
end
local ts_move = function(dir, query)
  require('nvim-treesitter-textobjects.move')[dir](query, 'textobjects')
end
for _, pair in ipairs({
  { ']m', 'goto_next_start', '@function.outer' },
  { ']]', 'goto_next_start', '@class.outer' },
  { ']M', 'goto_next_end', '@function.outer' },
  { '][', 'goto_next_end', '@class.outer' },
  { '[m', 'goto_previous_start', '@function.outer' },
  { '[[', 'goto_previous_start', '@class.outer' },
  { '[M', 'goto_previous_end', '@function.outer' },
  { '[]', 'goto_previous_end', '@class.outer' },
}) do
  vim.keymap.set({ 'n', 'x' }, pair[1], function() ts_move(pair[2], pair[3]) end, { desc = 'textobject move ' .. pair[3] })
end
vim.keymap.set('n', '<leader>a', function()
  require('nvim-treesitter-textobjects.swap').swap_next('@parameter.inner')
end, { desc = 'textobject swap next' })
vim.keymap.set('n', '<leader>A', function()
  require('nvim-treesitter-textobjects.swap').swap_previous('@parameter.inner')
end, { desc = 'textobject swap previous' })
-- The rewrite does not set indentexpr by itself (master's `indent.enable` did).
-- Only for filetypes that actually have a parser installed.
vim.api.nvim_create_autocmd('FileType', {
  callback = function(ev)
    local installed = require('nvim-treesitter').get_installed()
    if vim.tbl_contains(installed, vim.bo[ev.buf].filetype) then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
  end,
})
-- NOTE: `incremental_selection` (gnn/grn/grc/grm) has no equivalent in the
-- rewrite: nvim-treesitter main dropped it and Neovim 0.12 only ships the
-- internal vim.treesitter._select helper. Re-add via a maintained plugin if
-- those keymaps are wanted back.
require("nvim-web-devicons").set_icon({
  ["config.ru"] = {
    icon = "",
    color = "#e84e4e",
    name = "ConfigRu"
  };
  erb = {
    icon = "ﴜ",
    color = "#e84e4e",
    name = "Erb",
  };
  ["Gemfile$"] = {
    icon = "",
    color = "#e84e4e",
    name = "Gemfile"
  };
  haml = {
    icon = "",
    color = "#e84e4e",
    name = "Haml",
  };
  md = {
    icon = "",
    color = "#519aba",
    name = "Md",
  };
  rake = {
    icon = "",
    color = "#e84e4e",
    name = "Rake"
  };
  rakefile = {
    icon = "",
    color = "#e84e4e",
    name = "Rakefile"
  };
  rb = {
    icon = "",
    color = "#e84e4e",
    name = "Rb"
  };
})
require('nvim-web-devicons').setup({
  -- globally enable different highlight colors per icon (default to true)
  -- if set to false all icons will have the default icon's color
  color_icons = true;
  -- globally enable default icons (default to false)
  -- will get overriden by `get_icons` option
  default = true;
})
require('nvim-tree').setup({
  view = {
    width = 35,
  },
  update_focused_file = {
    enable = true
  },
  renderer = {
    highlight_opened_files = 'all',
    indent_markers = {
      enable = true,
    },
  },
  filters = {
		custom = { ".bundle",
                 ".elixir_ls",
                 ".git",
                 ".beam",
                 ".swo$",
                 ".swp$",
                 ".vim$",
                 "^ctags$",
                 "^tmp",
                 "_build",
                 "deps",
                 "node_modules",
                 "tags",
               },
	}
})

local ccc = require("ccc")
require('ccc').setup({
  inputs = {
    ccc.input.cmyk,
  }
})
-- config = function()
--   vim.o.winwidth = 20
--   vim.o.winminwidth = 20
--   vim.o.equalalways = false
--   require('windows').setup(  { autowidth = {
--       enable = true,
--       winwidth = 5,	
--       filetype = {
--          help = 2,
--       },
--    }})
-- end
-- nvim-scrollbar v2 (migrated 2026-10-22; v1 options are rejected outright):
-- handlers -> providers, handle -> scrollbar.thumb (color -> highlight.bg),
-- marks.color -> marks.<Type>.highlight.fg, folds = 1000 -> unit = "screenline".
-- Top level only accepts set_highlights/exclude/providers/marks/scrollbar/minimap.
-- This file IS live: packages/vim/vimrc.local dofile()s it (the chain is
-- ~/.vimrc -> ~/.vimrc.local -> here). Keep the block in sync with
-- packages/nvim/lua/plugins/scrollbar.lua, the copy the future FLIP config
-- (plugins.lua) will load.
--
-- Git mark colors, migrated from the v1 `hi` table at vimrc.local:280-285.
-- v1 names were ScrollbarGit*Handle; v2 renamed the overlap groups to
-- *Thumb and the renderer draws *Thumb, so the old names colored a dead
-- alias and the thumb segments lost their inversion. Defined BEFORE setup so
-- the2026-10-24 highlights fix (23ab49d) treats them as the final public
-- definitions when it builds the derived groups. The ColorScheme autocmd is
-- registered AFTER setup, so it runs after the plugin's own handler and
-- restores the pairs after `hi clear` / a theme switch.
local git_mark_highlights = function()
  vim.api.nvim_set_hl(0, 'ScrollbarGitAdd',         { bg = '#008700', fg = '#b9eeb8' })
  vim.api.nvim_set_hl(0, 'ScrollbarGitAddThumb',    { bg = '#b9eeb8', fg = '#008700' })
  vim.api.nvim_set_hl(0, 'ScrollbarGitChange',      { bg = '#573054', fg = '#C643C6' })
  vim.api.nvim_set_hl(0, 'ScrollbarGitChangeThumb', { bg = '#C643C6', fg = '#573054' })
  vim.api.nvim_set_hl(0, 'ScrollbarGitDelete',      { bg = '#FF5D4F', fg = '#ff8378' })
  vim.api.nvim_set_hl(0, 'ScrollbarGitDeleteThumb', { bg = '#ff8378', fg = '#FF5D4F' })
end
git_mark_highlights()
require('scrollbar').setup({
  set_highlights = true,
  providers = { gitsigns = true },  -- cursor/diagnostic/search default on in v2
  marks = {
    Cursor = { highlight = { fg = '#afafaf' }, text = '◂', priority = 3 },
    Search = { highlight = { fg = '#0095CB' }, text = { "-", "=" } },
    Error = { highlight = { fg = '#FF5D4F' }, text = { "-", "=" } },
    Warn = { highlight = { fg = '#FABD2F' }, text = { "-", "=" } },
    Info = { highlight = { fg = '#458599' }, text = { "-", "=" } },
    Hint = { highlight = { fg = '#689D6A' }, text = { "-", "=" } },
    Misc = { highlight = { fg = '#B16286' }, text = { "-", "=" } },
    GitAdd = { highlight = { fg = '#a4d2a2' }, text = '┃' },
    GitChange = { highlight = { fg = '#5b1f5b' }, text = '┃' },
    GitDelete = { highlight = { fg = '#ff8378' }, text = '┃' },
  },
  scrollbar = {
    show = true,
    visibility = 'all',   -- was show_in_active_only = false
    max_lines = false,
    unit = 'screenline',  -- was folds = 1000
    thumb = {
      text = ' ',
      highlight = { bg = '#6f6f6f' },  -- was handle.color
      hide_if_all_visible = true,
      blend = 40,
    },
    track = { highlight = { bg = "#1f1f1f", blend = 0 }},
  },
})
vim.api.nvim_create_autocmd('ColorScheme', {
  group = vim.api.nvim_create_augroup('ScrollbarGitColors', { clear = true }),
  callback = git_mark_highlights,
})
require("gitlinker").setup({});
require("octo").setup({
  picker = 'fzf-lua',
  picker_config = {
    use_emojis = true,
  },
  suppress_missing_scope = {
    projects_v2 = true,
  }
});
-- require("recorder").setup({});
-- require('dressing').setup({})
-- require('nvim-treeclimber').setup()

-- statuscol.nvim REMOVED 2026-09-04 — snacks.statuscolumn replaces it
-- (snacks.setup below has statuscolumn = { enabled = true }). Revert path:
-- uncomment the manifest line + restore this block if the custom segments
-- (lnum + fold + sign with click handlers) are missed.

-- statuscol.nvim RESTORED 2026-09-08 (snacks.statuscolumn didn't work out)
-- Click handlers finally wired 2026-09-08: statuscol ships _G.ScFa/ScSa/ScLa dispatchers
-- but clickhandlers = {} by default, so clicks did nothing. Sign clicks route by SIGN NAME
-- (patterns allowed); fold/lnum by exact key.
local builtin = require("statuscol.builtin")
require("statuscol").setup({
  ft_ignore = {
    'help', 'dashboard', 'noice', 'NvimTree', 'fugitive', 'git', 'fzf', 'ccc-ui'
  },
  clickhandlers = {
    Lnum = function(args)
      pcall(vim.api.nvim_win_set_cursor, args.mousepos.winid, { args.mousepos.line, 0 })
    end,
    FoldOpen = function(args)  -- clicked an OPEN fold marker → close it
      pcall(function()
        vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
        vim.cmd('silent! normal! zc')
      end)
    end,
    FoldClose = function(args) -- clicked a CLOSED fold marker → open it
      pcall(function()
        vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
        vim.cmd('silent! normal! zo')
      end)
    end,
    ["^Diagnostic"] = function(args) -- clicked a diagnostic sign → float the message
      pcall(function()
        vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
        vim.diagnostic.open_float(nil, { focusable = true, border = 'rounded', source = 'if_many' })
      end)
    end,
    ["^GitSigns"] = function(args) -- clicked a gitsign → preview the hunk
      pcall(function()
        vim.api.nvim_win_set_cursor(args.mousepos.winid, { args.mousepos.line, 0 })
        require('gitsigns').preview_hunk()
      end)
    end,
  },
  segments = {
    { text = { builtin.lnumfunc }, click = "v:lua.ScLa", },
    {
      text = { builtin.foldfunc },
      hl = "FoldColumn",
      click = "v:lua.ScFa",
    },
    { text = { ' ', "%s" }, condition = { builtin.not_empty, true }, click = "v:lua.ScSa" },
  }
});

require("noice").setup({
  lsp = {
    -- override markdown rendering so that **cmp** and other plugins use **Treesitter**
    override = {
      ["vim.lsp.util.convert_input_to_markdown_lines"] = true,
      ["vim.lsp.util.stylize_markdown"] = true,
      ["cmp.entry.get_documentation"] = true,
    },
  },
  presets = {
    bottom_search = false, -- use a classic bottom cmdline for search
    command_palette = false,
    long_message_to_split = true, -- long messages will be sent to a split
    inc_rename = false, -- enables an input dialog for inc-rename.nvim
    lsp_doc_border = false, -- add a border to hover docs and signature help
  },
  views = {
    cmdline_popup = {
      border = {
        style = "none",
        padding = { 2, 3 },
      },
      filter_options = {},
      win_options = {
        winhighlight = "NormalFloat:NormalFloat,FloatBorder:FloatBorder",
      },
    },
  },
  messages = {
    view_search = false, -- view for search count messages. Set to `false` to disable
  },
})

require('flash').setup({})
-- restore nvim-surround's visual-mode S (flash is sourced later and stole it)
pcall(vim.keymap.del, "x", "S")
vim.keymap.set("x", "S", "<Plug>(nvim-surround-visual)", { remap = true, silent = true })
require("tailwind-tools").setup({
  -- your configuration
})

-- Message noise filter (2026-10-22): one place to decide which notifications
-- are silenced. This is snacks' own notifier filter - `filter` runs when a
-- notification is queued, and returning false hides the toast (the message is
-- still recorded in the notifier history, so nothing is lost).
--
-- Add a Lua pattern to MSG_NOISE and every notification matching it is
-- silenced. Nothing here is treesitter-specific.
--
-- Note the two channels: this only covers notifications (vim.notify). C-level
-- messages (`:messages` output and errors raised by nvim's own callback layer)
-- bypass vim.notify entirely - measured: wrapping vim.api.nvim_echo catches
-- none of them, and noice's messages view has no content filter (only
-- view/view_error routing).
--
-- NVIM_MSG_FILTER_DEBUG=1 logs what was dropped to
-- stdpath('log')/msg-filter.log instead of discarding it silently.
local MSG_NOISE = {
  'attempt to call method',      -- treesitter callback error (nvim >= 0.12 node API)
  'Decoration provider',         -- ... reported as a decoration provider
  'vim/treesitter%.lua',
}
local msg_debug = vim.env.NVIM_MSG_FILTER_DEBUG == '1'

require("snacks").setup({
  bigfile = { enabled = true },
  dashboard = { enabled = false },
  explorer = { enabled = false },
  indent = { 
    enabled = true,    
    char = ' ',  -- ibl mimic: space char + background stripes (was '█' — loud blocks, not the old look)
    hl = { "IndentBlanklineIndent1", "IndentBlanklineIndent2"}, 
  },
  image = { enabled = true },
  lazygit = {
    enabled = true,
    configure = false, -- theme comes from dotfiles packages/lazygit/config.yml (Solarized Osaka Dark);
    -- snacks' auto-colorscheme theme would override it — keep false until phase-1 theme lands
    -- flat integration look (chrome only — lazygit's own theme stays in config.yml)
    -- winblend=0: opaque float — the global set winblend=15 washes TUI floats out
    win = {
      style = "lazygit",
      wo = { winhighlight = "NormalFloat:Normal,FloatBorder:Normal", winblend = 0 },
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
  statuscolumn = { enabled = false }, -- RESTORED statuscol.nvim 2026-09-08 (snacks version didn't work out)
  words = { enabled = true },
})

require("worktrees").setup({
  base_path = "..",
  mappings = {
    create = "<leader>wtc",
    delete = "<leader>wtd",
    switch = "<leader>wts",
  },
})

local signs = { Error = "", Warn = "", Hint = "", Info = "" }
for type, icon in pairs(signs) do
  local hl = "DiagnosticSign" .. type
  local linehl = "DiagnosticUnderline" .. type
  vim.fn.sign_define(hl, { text = icon, texthl = hl, numhl = '' })
end

-- nvim 0.12 fix: diagnostic signs are extmark-based and sign_define no longer
-- feeds their text (hence the bare "W"/"E" letters). ALE runs with
-- g:ale_use_neovim_diagnostics_api=1, so its signs flow through here too.
-- Icons are reused from the `signs` table above, byte-for-byte.
vim.diagnostic.config({
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = signs.Error,
      [vim.diagnostic.severity.WARN] = signs.Warn,
      [vim.diagnostic.severity.INFO] = signs.Info,
      [vim.diagnostic.severity.HINT] = signs.Hint,
    },
  },
})


-- sort.nvim (sQVe) — modern replacement for the deleted vim-sort-motion.
-- Reuses its gs operator (gsip / gsii / gs2j / gsi( / visual gs) plus :Sort.
-- Defaults are sane; custom delimiters/presets via setup opts (see :h sort.nvim).
require("sort").setup({})

-- [TRIAL · nvim 0.13] native multicursor is CORE — no plugin needed.
-- Commands: Q (place/remove; [count]Q = at each search match), {Visual}Q,
-- ]C (jump to next cursor), g CTRL-A (counter), <C-LeftMouse> (toggle), CTRL-L clears.
-- Plain Q stays owned by close-buffers (keymap contract) — use {Visual}Q / gQ / ]C.
-- Old multicursor.nvim remains loaded but NEVER bound keys (<C-M-n> was never real).
-- <leader>e → native 0.13 directory browser (nvim-dir, netrw replacement) — trial
-- vs :NvimTreeToggle (nvim-tree stays available for comparison; phase-2 decision).
vim.keymap.set('n', '<leader>e', '<cmd>edit .<CR>', { silent = true, desc = 'Native dir browser (0.13)' })
