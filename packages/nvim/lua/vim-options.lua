-- vim-options.lua — layer 1
-- Behavioral options (the old .vimrc.before role). Ported from
-- packages/vim/vimrc.local lines 1-35. Mapleader/maplocalleader replicate the
-- spf13 values: <leader> = space (g:spf13_leader = ' '), <localleader> = '_'.

local opt = vim.opt

opt.backup = false
opt.cursorcolumn = true           -- vimrc.local:2 (`set cursorcolumn` ON)
opt.laststatus = 2                -- always-on statusline
opt.pumblend = 15                 -- popup menu blend (legacy value)
opt.winblend = 12                 -- floating window blend (legacy value)
opt.hidden = true                 -- keep buffers open when hidden
opt.undofile = true               -- persistent undo across sessions (legacy `set undofile`)
opt.timeout = false               -- equivalent to `set notimeout`; tslime double-tap OK
opt.timeoutlen = 1000             -- default; explicit for clarity
opt.swapfile = false
opt.writebackup = false
opt.wrap = false
opt.foldenable = false
opt.number = true
opt.expandtab = true              -- spaces, not tabs
opt.ignorecase = true
opt.smartcase = true
opt.showmode = false
opt.modeline = true
opt.modelines = 5
opt.spell = false
opt.autoread = true               -- 0.13 improved file-watch (no plugin)
opt.splitbelow = true
opt.splitright = true
opt.autoindent = true
opt.shiftround = true
opt.smarttab = true
opt.pumheight = 15
opt.encoding = 'utf-8'
opt.fileencoding = 'utf-8'
opt.wildoptions = { 'pum', 'tagfile' }
-- Share the system clipboard: yanks/deletes go to macOS (pbcopy) and `p`
-- reads what other apps copied (pbpaste). Neovim 0.12 has +clipboard and
-- builds the macunix provider itself; no g:clipboard table is needed.
opt.clipboard = 'unnamedplus'

-- spf13 inherits: <leader> = ' ', <localleader> = '_'
vim.g.mapleader = ' '
vim.g.maplocalleader = '_'

-- Block arrow keys in all modes (vimrc.local:43-46)
for _, key in ipairs({ '<Up>', '<Down>', '<Left>', '<Right>' }) do
  for _, mode in ipairs({ 'n', 'i', 'v' }) do
    vim.keymap.set(mode, key, '<Nop>', { remap = false, silent = true })
  end
end

-- Cursor: block in normal/visual, vertical bar in insert/cmd-line,
-- horizontal bar in replace/operator-pending. (vimrc.local:193-197)
-- Slightly tightened hl so the user sees something in any term.
local has_blink, blink = pcall(vim.api.nvim_get_hl, 0, { name = 'Cursor', create = false })
if has_blink then
  opt.guicursor = {
    'n-v-c-sm:block-blinkon0-blinkoff0',
    'i-c-ci-ve:ver25-blinkwait1000-blinkon500-blinkoff500',
    'r-cr-o:hor20-blinkwait1000-blinkon500-blinkoff500',
  }
else
  opt.guicursor = {
    'n-v-c-sm:block-blinkwait0-blinkon0-blinkoff0',
    'i-c-ci-ve:ver25-blinkwait1000-blinkon500-blinkoff500',
    'r-cr-o:hor20-blinkwait1000-blinkon500-blinkoff500',
  }
end

-- vim-tmux-navigator globals (vimrc.local:57-58). Plugin needs no setup.
vim.g.tmux_navigator_save_on_switch = 1
vim.g.tmux_navigator_disable_when_zoomed = 1

-- vim-elixir: render @doc/@moduledoc as markdown (legacy vimrc.local). Must be
-- set before the ftplugin reads it — layer 1 runs before plugins load.
vim.g.elixir_use_markdown_for_docs = 1

-- Pmenu cursor styling (vimrc.local:17)
vim.cmd([[ hi PmenuSel blend=5 ]])

-- Force background=dark; colorschemes MAY override.
opt.background = 'dark'

-- Load the bundled railscasts colorscheme so `:colorscheme railscasts` works
-- without first sourcing init (used by FLIP.md and future startup paths).
vim.cmd.colorscheme('railscasts')
