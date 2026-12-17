-- plugins.lua — layer 4
-- vim.pack manifest. Replaces dein.vim (per MIGRATION.md D2 amendment).
-- Phase 1 deliberately excludes plugins that arrive in phases 2-4.

-- 1) Register sources. Each plugin gets one entry with { src = 'url' }.
local packs = {
  { src = 'https://github.com/folke/snacks.nvim' },                                -- snacks
  { src = 'https://github.com/akinsho/bufferline.nvim' },                          -- bufferline
  { src = 'https://github.com/nvim-tree/nvim-web-devicons' },                      -- devicons
  { src = 'https://github.com/nvim-lualine/lualine.nvim' },                        -- lualine
  { src = 'https://github.com/luukvbaal/statuscol.nvim' },                         -- statuscol
  { src = 'https://github.com/petertriho/nvim-scrollbar' },                        -- scrollbar
  { src = 'https://github.com/folke/noice.nvim' },                                 -- noice
  { src = 'https://github.com/MunifTanjim/nui.nvim' },                             -- nui (noice dep)
  { src = 'https://github.com/rcarriga/nvim-notify' },                             -- notify (noice dep)
  { src = 'https://github.com/lewis6991/gitsigns.nvim' },                          -- gitsigns
  { src = 'https://github.com/ibhagwan/fzf-lua' },                                 -- fzf-lua
  { src = 'https://github.com/folke/flash.nvim' },                                 -- flash
  { src = 'https://github.com/kylechui/nvim-surround' },                           -- nvim-surround
  { src = 'https://github.com/christoomey/vim-tmux-navigator' },                   -- tmux-nav
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter' },                  -- treesitter (main)
  -- Textobjects live in their own plugin since the treesitter rewrite (2026-11-25
  -- port of the legacy main-branch block). Pinned to `main`: the rewrite only
  -- lives there, `master` is archived.
  { src = 'https://github.com/nvim-treesitter/nvim-treesitter-textobjects', version = 'main' }, -- treesitter-textobjects
  { src = 'https://github.com/andymass/vim-matchup' },                             -- matchup (retired→restored: % enhancement, RETIRED-REPLACEMENTS.md)
  { src = 'https://github.com/ludovicchabant/vim-gutentags' },                     -- gutentags (port: generate_on_write=0)
  { src = 'https://github.com/tomasky/bookmarks.nvim' },                           -- bookmarks (vim-bookmarks cover)
  { src = 'https://github.com/direnv/direnv.vim' },                                -- direnv (re-added verbatim; no lua cover exists)
  -- phase 2 — git UI + editing + sessions + lang/test
  { src = 'https://github.com/sindrets/diffview.nvim' },                           -- diffview
  { src = 'https://github.com/pwntester/octo.nvim' },                              -- octo
  { src = 'https://github.com/nvim-lua/plenary.nvim' },                            -- plenary (octo dep)
  { src = 'https://github.com/ruifm/gitlinker.nvim' },                             -- gitlinker
  { src = 'https://github.com/dhruvasagar/vim-prosession' },                       -- prosession (BEFORE obsession: vim.pack prepends rtp, obsession must source first)
  { src = 'https://github.com/tpope/vim-obsession' },                              -- obsession
  { src = 'https://github.com/AndrewRadev/splitjoin.vim' },                        -- splitjoin
  { src = 'https://github.com/Asheq/close-buffers.vim' },                          -- close-buffers
  { src = 'https://github.com/airblade/vim-rooter' },                              -- rooter
  { src = 'https://github.com/benizi/vim-automkdir' },                             -- automkdir
  { src = 'https://github.com/uga-rosa/ccc.nvim' },                                -- ccc
  { src = 'https://github.com/afonsofrancof/worktrees.nvim' },                     -- worktrees
  { src = 'https://github.com/vim-test/vim-test' },                                -- vim-test
  { src = 'https://github.com/jgdavey/tslime.vim' },                               -- tslime
  { src = 'https://github.com/tpope/vim-projectionist' },                          -- projectionist
  { src = 'https://github.com/tpope/vim-rails' },                                  -- vim-rails
  { src = 'https://github.com/vim-ruby/vim-ruby' },                                -- vim-ruby (canonical; tpope/vim-ruby conflicts on basename)
  { src = 'https://github.com/tpope/vim-rhubarb' },                                -- rhubarb
  { src = 'https://github.com/elixir-editors/vim-elixir' },                        -- vim-elixir
  { src = 'https://github.com/rizzatti/dash.vim' },                                -- dash
}

vim.pack.add(packs)

-- 2) Wire each plugin's phase-1 setup. Wrapped in pcall so a missing/dead
-- plugin never breaks the whole startup (others still load). Each plugin's
-- module is expected to return a table with a `setup` function.
local function safe(name)
  local ok, mod = pcall(require, 'plugins.' .. name)
  if not ok then
    vim.notify(string.format('[nvim-config] plugins/%s require failed: %s', name, tostring(mod)), vim.log.levels.ERROR)
    return
  end
  if type(mod) ~= 'table' or type(mod.setup) ~= 'function' then
    vim.notify(string.format('[nvim-config] plugins/%s has no setup()', name), vim.log.levels.ERROR)
    return
  end
  local rok, err = pcall(mod.setup)
  if not rok then
    vim.notify(string.format('[nvim-config] plugins/%s setup failed: %s', name, err), vim.log.levels.ERROR)
  end
end

safe('bufferline')
safe('fzf-lua')
safe('flash')
safe('surround')
safe('gitsigns')
safe('lualine')
safe('noice')
safe('scrollbar')
safe('snacks')
safe('statuscol')
safe('tmux-navigator')
safe('treesitter')
safe('web-devicons')
safe('notify')
-- phase 2
safe('diffview')
safe('octo')
safe('gitlinker')
safe('ccc')
safe('worktrees')
safe('test-tslime')
safe('projectionist')
safe('matchup')
safe('gutentags')
safe('bookmarks')
safe('direnv')
safe('rooter')
