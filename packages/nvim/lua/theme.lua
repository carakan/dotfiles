-- theme.lua — layer 3
-- New lua-only colorscheme "railscasts", derived from the user's own fork at
-- ~/.vim/bundle/repos/github.com/carakan/new-railscasts-theme/colors/new-railscasts.vim
-- (R3 of MIGRATION.md). Structured oxocarbon-style: single module that
-- composes editor + syntax + treesitter captures into a spec table and applies
-- via nvim_set_hl. Also installs terminal colors.
--
-- Register via colors/railscasts.lua so `:colorscheme railscasts` works.

local M = {}

-- ─── Palette ─────────────────────────────────────────────────────────────
-- Numbers lifted directly from new-railscasts.vim:33-299 (dark variant only,
-- `set background=dark` at line 39 of that file).
M.palette = {
  -- Backgrounds / chrome
  bg            = '#202020',
  bg2           = '#2D2D2D',
  bg3           = '#444444',
  bg4           = '#2D2720',  -- CursorLine
  sep_bg        = '#353535',  -- Folded, FoldColumn
  sel_bg        = '#003f72',  -- Visual
  search_bg     = '#072f95',
  pmenu_bg      = '#444444',
  pmusel_bg     = '#A5C261',
  pmu_thumb     = '#AAAAAA',
  pmu_sbar      = '#5A647E',
  statusline_bg = '#606060',
  statuslinenc_bg = '#303030',
  line_bg       = '#2d2d2d',

  -- Greyscale
  fg            = '#FEF9E1',
  fg_cream      = '#FFF7D0',
  fg_light      = '#F6F3E8',
  fg2           = '#E9E1D7',
  fg3           = '#777777',
  fg4           = '#707070',
  fg5           = '#585858',
  cursor_fg     = '#EAE3D9',

  -- Color ramps
  blue          = '#0095CB',
  blue_bright   = '#47A3E5',
  blue_pale     = '#6D9CBE',
  cyan          = '#00A1EC',
  cyan2         = '#00869A',
  cyan3         = '#00BBEF',
  lavender      = '#8EA8FC',
  purple        = '#9F7BC3',
  teal_dark     = '#4C8077',
  purple_dark   = '#4C4452',

  -- Yellows
  yellow1       = '#FFC66D',  -- Function / Operator
  yellow2       = '#F9F871',
  yellow3       = '#C3A138',
  yellow4       = '#BC7F23',  -- Comment
  amber         = '#D38E39',
  amber2        = '#C19655',

  -- Oranges/reds
  orange1       = '#FFBD96',
  orange2       = '#FFA78D',  -- Keyword (legacy)
  orange3       = '#F47454',  -- Include / Type / Statement
  orange4       = '#FC623B',  -- Class/Module
  red_dark      = '#DA4939',
  undercurl_err = '#891900',
  undercurl_warn = '#a82103',
  undercurl_info = '#d32a00',
  undercurl_hint = '#5cbe97',

  -- Pinks
  pink1         = '#FFACC1',
  pink2         = '#FFAAE7',  -- jsFunction
  pink3         = '#DD75C9',

  -- Greens
  green1        = '#74D155',  -- String
  green2        = '#519F50',  -- Delimiter
  green3        = '#A5C261',
  green4        = '#bde04c',  -- Number
  green5        = '#15D300',
  green6        = '#87AF5F',

  -- Diff (vimrc.local greens/purples)
  diff_add      = '#213022',
  diff_change   = '#331c31',
  diff_delete   = '#332222',
  diff_text     = '#573054',
}

-- ─── Helpers ────────────────────────────────────────────────────────────
local defs = {}

local function hl(name, spec)
  if type(spec) == 'string' then
    -- implicit link via string, like `:hi link A B`
    defs[name] = { link = spec }
  else
    defs[name] = spec
  end
end

local function link(from, to)
  defs[from] = { link = to }
end

-- ─── Spec table ─────────────────────────────────────────────────────────
--
-- Legacy groups: mirrors new-railscasts.vim:41-130 (the load-bearing ones for
-- syntax; ruby/js/ts specifics elided since treesitter covers them).

-- 1) Editor UI
hl('Normal',       { fg = M.palette.fg,        bg = M.palette.bg })
hl('Cursor',       { fg = '#000000',           bg = M.palette.cursor_fg })
hl('CursorLine',   { fg = 'NONE',              bg = M.palette.bg4 })
hl('CursorLineNr', { fg = M.palette.lavender,  bg = M.palette.bg2, bold = true })
hl('ColorColumn',  { fg = 'NONE',              bg = M.palette.bg4 })
link('CursorColumn', 'ColorColumn')
hl('LineNr',       { fg = M.palette.fg4,       bg = M.palette.line_bg })
hl('SignColumn',   { bg = M.palette.bg2 })
hl('StatusLine',   { fg = '#E4E4E4',           bg = M.palette.statusline_bg })
hl('StatusLineNC', { fg = M.palette.fg5,       bg = M.palette.statuslinenc_bg })
hl('WinSeparator', { fg = '#454545',           bg = '#333333', bold = true })
hl('VertSplit',    { fg = '#454545',           bg = '#333333' })
hl('TabLine',      { fg = '#E4E4E4',           bg = M.palette.statusline_bg })
hl('TabLineFill',  { fg = M.palette.bg4,       bg = M.palette.bg2 })
hl('TabLineSel',   { fg = '#3e4249',           bg = M.palette.green3, bold = true, italic = true })
hl('Folded',       { fg = M.palette.fg3,       bg = M.palette.sep_bg, italic = true, bold = true })
hl('FoldColumn',   { fg = M.palette.yellow4,   bg = M.palette.sep_bg })
hl('NonText',      { fg = M.palette.fg3,       bg = 'NONE', bold = true, italic = true })
hl('SpecialKey',   { fg = M.palette.fg3,       bg = 'NONE' })
hl('WinBar',       { fg = M.palette.fg_light,  bg = 'NONE' })
hl('WinBarNC',     { fg = M.palette.fg3,       bg = 'NONE' })

-- Pmenu (popup menu / cmdline completion)
hl('Pmenu',      { fg = M.palette.fg_light, bg = M.palette.pmenu_bg })
hl('PmenuSel',   { fg = '#000000',           bg = M.palette.pmusel_bg })
hl('PmenuSbar',  { bg = M.palette.pmu_sbar })
hl('PmenuThumb', { bg = M.palette.pmu_thumb })
hl('WildMenu',   { fg = '#000000',           bg = M.palette.green3, bold = true })
hl('FloatBorder', { fg = M.palette.bg3, bg = 'NONE' })

-- Search + selection
hl('Search',     { fg = M.palette.yellow1, bg = M.palette.search_bg, bold = true })
hl('IncSearch',  { fg = M.palette.fg,      bg = M.palette.orange2, bold = true })
hl('CurSearch',  { link = 'IncSearch' })
hl('Visual',     { bg = M.palette.sel_bg })
hl('VisualNOS',  { link = 'Visual' })

-- Yanked region (legacy vimrc.local: `hi HighlightedyankRegion guibg=#482d00 blend=45 gui=bold`)
hl('HighlightedyankRegion', { bg = '#482d00', blend = 45, bold = true })

-- gitsigns add (legacy vimrc.local: `hi GitSignsAdd guifg=#008700 guibg=#2d2d2d`)
hl('GitSignsAdd', { fg = '#008700', bg = '#2d2d2d' })

-- Diffs (new-railscasts.vim:325-329)
hl('DiffAdd',    { fg = 'NONE', bg = M.palette.diff_add })
hl('DiffChange', { fg = 'NONE', bg = M.palette.diff_change })
hl('DiffDelete', { fg = 'NONE', bg = M.palette.diff_delete, bold = true })
hl('DiffText',   { fg = 'NONE', bg = M.palette.diff_text, bold = true })

-- Diagnostic
hl('DiagnosticError', { fg = M.palette.orange3, sp = M.palette.undercurl_err })
hl('DiagnosticWarn',  { fg = M.palette.yellow1, sp = M.palette.undercurl_warn })
hl('DiagnosticInfo',  { fg = M.palette.pale_blue2 or M.palette.blue_pale, sp = M.palette.undercurl_info })
hl('DiagnosticHint',  { fg = M.palette.green2,  sp = M.palette.undercurl_hint })
hl('DiagnosticUnderlineError', { sp = M.palette.undercurl_err,  undercurl = true })
hl('DiagnosticUnderlineWarn',  { sp = M.palette.undercurl_warn, undercurl = true })
hl('DiagnosticUnderlineInfo',  { sp = M.palette.undercurl_info, undercurl = true })
hl('DiagnosticUnderlineHint',  { sp = M.palette.undercurl_hint, undercurl = true })

-- Title / message
hl('Title',        { fg = M.palette.fg2, bg = 'NONE' })
hl('MoreMsg',      { fg = M.palette.fg,  bg = 'NONE' })
hl('ModeMsg',      { fg = M.palette.fg,  bg = 'NONE' })
hl('Question',     { fg = M.palette.amber2, bg = 'NONE', bold = true, italic = true })
hl('Directory',    { fg = M.palette.green3, bg = 'NONE' })
hl('MatchParen',   { fg = M.palette.yellow1, bg = M.palette.search_bg, bold = true })
hl('EndOfBuffer',  { fg = M.palette.bg2, bg = 'NONE' })

-- Spelling
hl('SpellBad',     { sp = M.palette.undercurl_err,   undercurl = true })
hl('SpellCap',     { sp = M.palette.undercurl_warn,  undercurl = true })
hl('SpellLocal',   { sp = M.palette.undercurl_info,  undercurl = true })
hl('SpellRare',    { sp = M.palette.undercurl_hint,  undercurl = true })

-- Error
hl('Error',        { sp = M.palette.undercurl_err, undercurl = true })
hl('Todo',         { fg = M.palette.amber, bold = true, italic = true, underline = true })

-- 2) Legacy syntax groups — full inventory requested
hl('Comment',      { fg = M.palette.yellow4, italic = true })
hl('Constant',     { fg = M.palette.blue })
hl('String',       { fg = M.palette.green1 })
hl('Character',    { fg = M.palette.green1 })
hl('Number',       { fg = M.palette.green4 })
hl('Boolean',      { fg = M.palette.lavender, italic = true, bold = true })
hl('Float',        { fg = M.palette.green4 })
hl('Identifier',   { fg = M.palette.lavender })
hl('Function',     { fg = M.palette.yellow1 })
hl('Statement',    { fg = M.palette.orange3 })
hl('Keyword',      { fg = M.palette.orange2 })
hl('Operator',     { fg = M.palette.yellow1 })
hl('PreProc',      { fg = M.palette.orange2 })
hl('Type',         { fg = M.palette.orange3 })
hl('Special',      { fg = M.palette.orange2 })
hl('Underlined',   { underline = true })
hl('Tag',          { fg = M.palette.yellow1 })
hl('Delimiter',    { fg = M.palette.green2 })
hl('SpecialChar',  { fg = M.palette.green1 })
hl('Define',       { fg = M.palette.orange2 })
hl('Include',      { fg = M.palette.orange3 })
hl('Label',        { fg = M.palette.blue_pale, bold = true })
hl('Macro',        { fg = M.palette.orange3 })
hl('PreCondit',    { fg = M.palette.orange3 })
hl('Repeat',       { fg = M.palette.orange3 })
hl('Conditional',  { fg = M.palette.orange3 })
hl('Exception',    { fg = M.palette.orange3 })
hl('StorageClass', { fg = M.palette.pink2, italic = true })
hl('Structure',    { fg = M.palette.orange2 })

-- 3) Treesitter @captures — explicit table of mappings. Keep semantic intent:
--    comment → muted yellow/amber, function → yellow, keyword → orange,
--    type → orange, string → green, number → green, constant → blue,
--    attribute → yellow, tag → yellow, tag.attribute → htmlArg orange.
hl('@comment',                { fg = M.palette.yellow4, italic = true })
hl('@comment.documentation',  { fg = M.palette.fg_cream, italic = true, bold = true })
hl('@string',                 { fg = M.palette.green1 })
hl('@string.escape',          { fg = M.palette.undercurl_hint })
hl('@string.regexp',          { fg = M.palette.green1 })
hl('@string.special',         { fg = M.palette.undercurl_hint })
hl('@character',              { fg = M.palette.green1 })
hl('@character.special',      { fg = M.palette.undercurl_hint })
hl('@boolean',                { fg = M.palette.lavender, italic = true, bold = true })
hl('@number',                 { fg = M.palette.green4 })
hl('@number.float',           { fg = M.palette.green4 })
hl('@float',                  { fg = M.palette.green4 })
hl('@operator',               { fg = M.palette.yellow1 })

hl('@keyword',                { fg = M.palette.orange2 })
hl('@keyword.function',       { fg = M.palette.yellow1 })
hl('@keyword.return',         { fg = M.palette.orange3 })
hl('@keyword.operator',       { fg = M.palette.pink2, italic = true })
hl('@conditional',            { fg = M.palette.orange3 })
hl('@repeat',                 { fg = M.palette.orange3 })
hl('@exception',              { fg = M.palette.orange3 })

hl('@include',                { fg = M.palette.orange3 })
hl('@preproc',                { fg = M.palette.orange2 })

hl('@function',               { fg = M.palette.yellow1 })
hl('@function.call',          { fg = M.palette.yellow1 })
hl('@function.builtin',       { fg = M.palette.yellow1, bold = true, italic = true })
hl('@function.macro',         { fg = M.palette.yellow1 })
hl('@method',                 { fg = M.palette.yellow1, bold = true, italic = true })

hl('@constructor',            { fg = M.palette.orange4, bold = true, italic = true })
hl('@namespace',              { fg = M.palette.orange4 })

hl('@parameter',              { fg = M.palette.lavender })
hl('@field',                  { fg = M.palette.lavender })
hl('@property',               { fg = M.palette.lavender })

hl('@variable',               { fg = M.palette.fg })
hl('@variable.builtin',       { fg = M.palette.pink3, italic = true, bold = true })

hl('@type',                   { fg = M.palette.orange3 })
hl('@type.builtin',           { fg = M.palette.orange3, italic = true })
hl('@type.definition',        { fg = M.palette.orange3, bold = true })

hl('@punctuation.delimiter',  { fg = M.palette.green2 })
hl('@punctuation.bracket',    { fg = M.palette.amber, bold = true })
hl('@punctuation.special',    { fg = M.palette.amber, bold = true })

hl('@label',                  { fg = M.palette.blue_pale, bold = true })

hl('@attribute',              { fg = M.palette.yellow1 })

hl('@constant',               { fg = M.palette.blue })
hl('@constant.builtin',       { fg = M.palette.orange4, bold = true })
hl('@constant.macro',         { fg = M.palette.pink3, bold = true })

hl('@symbol',                 { fg = M.palette.blue_pale, bold = true })

hl('@text',                   { fg = M.palette.fg })
hl('@text.strong',            { bold = true })
hl('@text.emphasis',          { italic = true })
hl('@text.underline',         { underline = true })
hl('@text.strike',            { strikethrough = true })
hl('@text.title',             { fg = M.palette.amber, bold = true })
hl('@text.literal',           { fg = M.palette.green1 })
hl('@text.uri',               { fg = M.palette.blue_bright, underline = true })
hl('@text.todo',              { fg = M.palette.amber, bold = true, italic = true, underline = true })
hl('@text.note',              { fg = M.palette.lavender, bold = true })
hl('@text.warning',           { fg = M.palette.orange3, bold = true })
hl('@text.danger',            { fg = M.palette.red_dark, bold = true })

hl('@tag',                    { fg = M.palette.yellow1 })
hl('@tag.attribute',          { fg = '#FF8700', italic = true })
hl('@tag.delimiter',          { fg = M.palette.amber, bold = true })

-- ─── Apply ──────────────────────────────────────────────────────────────
function M.apply()
  for name, spec in pairs(defs) do
    if spec.link then
      pcall(vim.api.nvim_set_hl, 0, name, { link = spec.link, default = false })
    else
      spec.default = false
      pcall(vim.api.nvim_set_hl, 0, name, spec)
    end
  end

  -- Terminal colors — g:terminal_color_0..15 picked from the railscasts palette
  -- for OSC 4 in :terminal / fzf-lua inline TUI.
  local term = {
    [0]  = M.palette.bg,           -- black
    [1]  = M.palette.orange3,       -- red
    [2]  = M.palette.green1,       -- green
    [3]  = M.palette.yellow1,      -- yellow
    [4]  = M.palette.blue,         -- blue
    [5]  = M.palette.lavender,     -- magenta
    [6]  = M.palette.yellow4,      -- cyan (railscasts reuses Comment hue)
    [7]  = M.palette.fg,           -- white
    [8]  = M.palette.fg5,          -- bright black
    [9]  = M.palette.orange4,      -- bright red
    [10] = M.palette.green3,       -- bright green
    [11] = M.palette.yellow2,      -- bright yellow
    [12] = M.palette.blue_bright,  -- bright blue
    [13] = M.palette.pink2,        -- bright magenta
    [14] = M.palette.lavender,     -- bright cyan
    [15] = M.palette.fg_cream,     -- bright white
  }
  for i = 0, 15 do
    vim.g['terminal_color_' .. i] = term[i]
  end

  -- Enforced dark background (new-railscasts.vim:39)
  vim.opt.background = 'dark'
end

-- Auto-apply if loaded via :colorscheme (handled by colors/railscasts.lua)
M.apply()

return M
