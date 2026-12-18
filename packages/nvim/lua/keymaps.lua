-- keymaps.lua — layer 2
-- Phase-1 contract subset (BASICS + a few editing helpers).
-- Source: NEOVIM-USAGE.md "Basics" + legacy-lua-extracted.lua §1 + sparse ports
-- from packages/vim/vimrc.local.

local map = function(mode, lhs, rhs, opts)
  opts = opts or {}
  opts.silent = opts.silent ~= false
  vim.keymap.set(mode, lhs, rhs, opts)
end

-- ─── Save (vimrc.local:161-163) ─────────────────────────────────────────
map({ 'n', 'i', 'v' }, '<C-s>', '<cmd>write<CR>', { desc = 'Save file' })

-- ─── Buffer switching (vimrc.local:49) ──────────────────────────────────
map('n', '<BS>', '<c-^>', { desc = 'Alternate buffer' })

-- ─── Visual mode line moves (vimrc.local:200-201) ───────────────────────
map('v', 'J', ":m '>+1<CR>gv=gv", { desc = 'Move selection down' })
map('v', 'K', ":m '<-2<CR>gv=gv", { desc = 'Move selection up' })

-- ─── Visual indent keeps selection (spf13 .vimrc:267-268) ───────────────
map('v', '<', '<gv', { desc = 'Indent and keep selection' })
map('v', '>', '>gv', { desc = 'Dedent and keep selection' })

-- ─── Visual `.` repeats last normal change (.vimrc:272) ─────────────────
map('v', '.', ':normal .<CR>', { desc = 'Repeat last normal change' })

-- ─── Wrap-aware j/k via gj/gk (.vimrc:190-191) ──────────────────────────
map('n', 'j', 'gj', { remap = true, desc = 'Screen-line down' })
map('n', 'k', 'gk', { remap = true, desc = 'Screen-line up' })

-- ─── Y yanks to end-of-line (.vimrc:233) ────────────────────────────────
map('n', 'Y', 'y$', { desc = 'Yank to EOL' })

-- ─── Clear search highlight (.vimrc:252-255) ────────────────────────────
map('n', '<leader>/', '<cmd>nohlsearch<CR>', { desc = 'Clear search hl' })

-- ─── Git conflict marker jump (NEOVIM-USAGE.md Basics: <leader>fc) ──────
-- No dedicated plugin in phase-1; a search-based fallback is enough.
local function conflict_jump()
  local pattern = vim.fn.search('^\\(<{7}\\|={7}\\|>{7}\\)', 'W')
  if pattern == 0 then
    vim.notify('No conflict markers found', vim.log.levels.INFO)
  end
end
map('n', '<leader>fc', conflict_jump, { desc = 'Next git conflict marker' })

-- ─── Equalize windows (.vimrc:286) ──────────────────────────────────────
map('n', '<Leader>=', '<C-w>=', { desc = 'Equalize windows' })

-- ─── Horizontal scroll (zh / zl) (.vimrc:293-294) ───────────────────────
map('n', 'zh', 'zH', { desc = 'Scroll left half-screen' })
map('n', 'zl', 'zL', { desc = 'Scroll right half-screen' })

-- ─── Relative-file edits (.vimrc:280-283) ───────────────────────────────
local function expand_percent(arg)
  return function()
    local f = vim.fn.expand('%')
    local target = vim.fn.fnamemodify(arg == 'same' and f or (arg == 'this' and vim.fn.expand('<cfile>') or f), ':p')
    return target
  end
end
map('n', '<leader>ew', function()
  local target = vim.fn.input('Edit file (rel to %): ', '', 'file')
  if target ~= '' then
    vim.cmd.edit(vim.fn.fnamemodify(vim.fn.expand('%') .. ':h:h/' .. target, ':p'))
  end
end, { desc = 'Edit (current dir)' })
map('n', '<leader>es', function()
  local target = vim.fn.input('Split file (rel to %): ', '', 'file')
  if target ~= '' then
    vim.cmd.split(vim.fn.fnamemodify(vim.fn.expand('%') .. ':h:h/' .. target, ':p'))
  end
end, { desc = 'Edit (split)' })
map('n', '<leader>ev', function()
  local target = vim.fn.input('Vsplit file (rel to %): ', '', 'file')
  if target ~= '' then
    vim.cmd.vsplit(vim.fn.fnamemodify(vim.fn.expand('%') .. ':h:h/' .. target, ':p'))
  end
end, { desc = 'Edit (vsplit)' })
map('n', '<leader>et', function()
  local target = vim.fn.input('Tabedit file (rel to %): ', '', 'file')
  if target ~= '' then
    vim.cmd.tabedit(vim.fn.fnamemodify(vim.fn.expand('%') .. ':h:h/' .. target, ':p'))
  end
end, { desc = 'Edit (tab)' })

-- ─── Native 0.13 dir browser trial ──────────────────────────────────────
map('n', '<leader>e', '<cmd>edit .<CR>', { desc = 'Native dir browser (trial)' })

-- ─── Scrollbar / bufferline integration handled by those plugin files ──
-- ─── Treesitter textobject keys + ]m/]]/<leader>a/<leader>A live in
--     lua/plugins/treesitter.lua (phase-1 contract).
-- ─── The flash/surround `S` visual-mode fix lives in lua/plugins/surround.lua.

-- ─── vim-tmux-navigator: explicit Plug maps (FIX from §A.1 of the
-- collision audit). With these, <C-h/j/k/l> cross tmux panes + splits when
-- the plugin is loaded.
local function plug(name)
  return '<Plug>(TMUXNavigator' .. name .. ')'
end
map('n', '<C-h>', plug('Left'),   { remap = true, desc = 'Nav: left' })
map('n', '<C-j>', plug('Down'),   { remap = true, desc = 'Nav: down' })
map('n', '<C-k>', plug('Up'),     { remap = true, desc = 'Nav: up' })
map('n', '<C-l>', plug('Right'),  { remap = true, desc = 'Nav: right' })

-- ─── gitsigns (vimrc.local:139-140) ─────────────────────────────────────
map('n', '<leader>pd', '<cmd>Gitsigns preview_hunk<CR>', { desc = 'Preview hunk' })
map('n', '<leader>pr', '<cmd>Gitsigns reset_hunk<CR>',   { desc = 'Reset hunk' })

-- ─── Snacks.lazygit (legacy-lua-extracted.lua:363) ─────────────────────
map('n', '<leader>gg', function() require('snacks').lazygit.open() end,
  { desc = 'LazyGit' })

-- ─── fzf-lua — 13 maps from legacy-lua-extracted.lua §1 ────────────────
local fzf = function() return require('fzf-lua') end
map('n', '<C-p>', function() fzf().files() end,                          { desc = '[fzf] files' })
map('n', '<C-t>', function() fzf().buffers() end,                        { desc = '[fzf] buffers' })
map('n', '<C-c>', function() fzf().commands() end,                       { desc = '[fzf] commands' })

map('n', '<leader>ss', function() fzf().live_grep() end,                 { desc = '[fzf] live grep' })
map('v', '<leader>ss', function() fzf().grep_visual() end,               { desc = '[fzf] grep visual' })

map('n', '<leader>sh',
  function() fzf().live_grep({ rg_opts = '-u', prompt = 'Rg -u❯ ' }) end, { desc = '[fzf] live grep hidden' })
map('v', '<leader>sh',
  function() fzf().grep_visual({ rg_opts = '-u', prompt = 'Rg -u❯ ' }) end,
  { desc = '[fzf] grep visual hidden' })

map('n', '<leader>sw', function() fzf().grep_cword() end,                { desc = '[fzf] grep cword' })
map('n', '<leader>sW', function() fzf().grep_cWORD() end,                { desc = '[fzf] grep cWORD' })
map('n', '<leader>sl', function() fzf().grep_last() end,                 { desc = '[fzf] grep last' })

map('n', '<leader>ag', function() fzf().grep() end,                      { desc = '[fzf] grep' })
map('v', '<leader>ag', function() fzf().grep_visual() end,               { desc = '[fzf] grep visual' })

map('n', '<leader>m',  function() fzf().keymaps() end,                   { desc = '[fzf] keymaps' })
map('n', '<leader>M',  function() fzf().resume() end,                    { desc = '[fzf] resume' })

-- Phase-3: registers (coc-yank → fzf-lua registers) intentionally deferred.

-- ─── :Find command lives in cmds.lua (replaces legacy fzf#vim#grep) ──────

-- ============================================================================
-- PHASE 2 — git UI + editing + sessions + test runner
-- ============================================================================

-- close-buffers: Q returns to the contract (native multicursor Q shadowed again —
-- accepted tradeoff; multicursor keeps {Visual}Q / gQ / ]C — see NEOVIM-USAGE.md)
vim.keymap.set('n', 'Q', ':Bdelete menu<CR>', { silent = true, desc = 'Close buffer (menu)' })

-- vim-test + tslime: run tests in the current tmux pane
vim.keymap.set('n', '<leader>tn', ':TestNearest<CR>', { silent = true, desc = 'Test nearest' })
vim.keymap.set('n', '<leader>tf', ':TestFile<CR>', { silent = true, desc = 'Test file' })
vim.keymap.set('n', '<leader>ta', ':TestSuite<CR>', { silent = true, desc = 'Test suite' })
vim.keymap.set('n', '<leader>tl', ':TestLast<CR>', { silent = true, desc = 'Test last' })
vim.keymap.set('n', '<leader>tv', ':TestVisit<CR>', { silent = true, desc = 'Visit last test' })
vim.keymap.set('v', '<C-c><C-c>', '<Plug>SendSelectionToTmux', { desc = 'Send selection to tmux' })
vim.keymap.set('n', '<C-c><C-c>', '<Plug>NormalModeSendToTmux', { desc = 'Send line to tmux' })
vim.keymap.set('n', '<C-c>r', '<Plug>SetTmuxVars', { desc = 'Reset tslime pane' })

-- dash.vim docs lookup
vim.keymap.set('n', '<leader>d', '<Plug>DashSearch', { silent = true, desc = 'Dash search' })

-- yank history successor (coc-yank <space>y/<space>h — MIGRATION §4d)
vim.keymap.set('n', '<leader>y', function() require('fzf-lua').registers() end, { silent = true, desc = 'Yank history (registers)' })

-- fzf-preview.ProjectGrep parity (vimrc.local:226-227; F + visual F)
vim.keymap.set('n', 'F', function() require('fzf-lua').grep_project() end, { silent = true, desc = 'Project grep' })
vim.keymap.set('x', 'F', function() require('fzf-lua').grep_visual() end, { silent = true, desc = 'Grep selection' })

-- gitsigns hunk nav on ]h/[h (explicit; [c/]c stay reserved for phase-3 diagnostics)
vim.keymap.set('n', ']h', '<Cmd>Gitsigns next_hunk<CR>', { silent = true, desc = 'Next hunk' })
vim.keymap.set('n', '[h', '<Cmd>Gitsigns prev_hunk<CR>', { silent = true, desc = 'Previous hunk' })

-- RETIRED-REPLACEMENTS.md covers (legacy parity):
-- ZoomWinTab -> snacks.zoom (<C-w>z + legacy command alias)
vim.keymap.set('n', '<C-w>z', function() require('snacks').zoom() end, { silent = true, desc = 'Zoom window' })
vim.api.nvim_create_user_command('ZoomWinTabToggle', function() require('snacks').zoom() end, { desc = 'Zoom window (ZoomWinTab parity)' })

-- atags / fzf-preview.Ctags -> fzf-lua project tags (<leader>o, vimrc.local:225)
vim.keymap.set('n', '<leader>o', function() require('fzf-lua').tags() end, { silent = true, desc = 'Project tags' })
vim.keymap.set('n', '<leader>O', function() require('fzf-lua').btags() end, { silent = true, desc = 'Buffer tags' })

-- smartpairs -> flash treesitter incremental selection (grow/shrink)
vim.keymap.set('x', '<leader>v', function() require('flash').treesitter({ action = 'increase' }) end, { desc = 'Expand selection (TS node)' })
vim.keymap.set('x', '<leader>V', function() require('flash').treesitter({ action = 'decrease' }) end, { desc = 'Shrink selection (TS node)' })

-- ALE nav parity now (vimrc.local:93-94): ]a/[a wrap diagnostics. No
-- providers exist until phase 3; maps are inert until then.
vim.keymap.set('n', ']a', function() vim.diagnostic.goto_next({ wrap = true }) end, { silent = true, desc = 'Next diagnostic' })
vim.keymap.set('n', '[a', function() vim.diagnostic.goto_prev({ wrap = true }) end, { silent = true, desc = 'Previous diagnostic' })
