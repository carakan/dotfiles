-- plugins/treesitter.lua
--
-- nvim-treesitter `main` branch (the rewrite). The legacy
-- `require('nvim-treesitter.configs').setup{...}` API is GONE on main:
--   - parsers + queries are installed by nvim-treesitter itself
--   - highlighting is Neovim's own (`vim.treesitter.start()`)
--   - indentation is the plugin's `indentexpr()`
--   - textobjects live in a separate plugin (nvim-treesitter-textobjects)
--
-- Ported 2026-11-25 from packages/nvim/legacy-lua-extracted.lua (the user's
-- own main-branch rewrite of the legacy master-branch block) + the legacy
-- vimrc.local option fixes.
--
-- install_dir: legacy (Intel) used '/usr/local/lib/nvim' so parsers lived next
-- to the ones the legacy chain had already installed. That path is root-owned
-- and absent on Apple Silicon; there, nil keeps nvim-treesitter's default
-- (stdpath('data')/site), which is writable by the user.
local INSTALL_DIR = vim.fn.isdirectory('/usr/local/lib/nvim') == 1 and '/usr/local/lib/nvim' or nil

-- Union of the legacy parser list (vimrc.local-era) and the phase-1 list.
-- 'jsonc' was dropped: nvim-treesitter reports it as an unsupported language.
local PARSERS = {
  'bash', 'comment', 'css', 'diff', 'dockerfile', 'eex', 'elixir', 'embedded_template',
  'erlang', 'git_config', 'git_rebase', 'gitattributes', 'gitcommit', 'gitignore',
  'glimmer', 'gpg', 'graphql', 'heex', 'html', 'http', 'javascript', 'json', 'json5',
  'lua', 'luadoc', 'markdown', 'markdown_inline', 'pem', 'php', 'python', 'query',
  'readline', 'regex', 'ruby', 'rust', 'scss', 'ssh_config', 'sql', 'toml', 'tsx',
  'typescript', 'vim', 'vimdoc', 'vue', 'xml', 'yaml',
}

-- Textobjects: same keys as the legacy master-branch config.
local SELECT_OBJECTS = {
  { 'ak', '@block.outer' },
  { 'ik', '@block.inner' },
  { 'ac', '@class.outer' },
  { 'ic', '@class.inner' },
  { 'af', '@function.outer' },
  { 'if', '@function.inner' },
  { 'aa', '@parameter.outer' },
  { 'ia', '@parameter.inner' },
}

local MOVE_OBJECTS = {
  { ']m', 'goto_next_start', '@function.outer' },
  { ']]', 'goto_next_start', '@class.outer' },
  { ']M', 'goto_next_end', '@function.outer' },
  { '][', 'goto_next_end', '@class.outer' },
  { '[m', 'goto_previous_start', '@function.outer' },
  { '[[', 'goto_previous_start', '@class.outer' },
  { '[M', 'goto_previous_end', '@function.outer' },
  { '[]', 'goto_previous_end', '@class.outer' },
}

local function installed_parsers()
  local ok, list = pcall(require('nvim-treesitter').get_installed)
  return ok and list or {}
end

-- ── Textobject keymaps (select / move / swap) ─────────────────────────────
local function setup_textobjects()
  local ok, tobj = pcall(require, 'nvim-treesitter-textobjects')
  if not ok then
    vim.notify('[nvim-config] nvim-treesitter-textobjects not available', vim.log.levels.WARN)
    return
  end
  tobj.setup({
    select = { lookahead = true },  -- jump forward to the textobj, like targets.vim
    move = { set_jumps = true },    -- push to the jumplist
  })

  local function select_textobject(query)
    require('nvim-treesitter-textobjects.select').select_textobject(query, 'textobjects')
  end
  for _, pair in ipairs(SELECT_OBJECTS) do
    vim.keymap.set('x', pair[1], function() select_textobject(pair[2]) end,
      { desc = 'textobject ' .. pair[2] })
  end

  local function move_textobject(dir, query)
    require('nvim-treesitter-textobjects.move')[dir](query, 'textobjects')
  end
  for _, pair in ipairs(MOVE_OBJECTS) do
    vim.keymap.set({ 'n', 'x' }, pair[1], function() move_textobject(pair[2], pair[3]) end,
      { desc = 'textobject move ' .. pair[3] })
  end

  local swap = require('nvim-treesitter-textobjects.swap')
  vim.keymap.set('n', '<leader>a', function() swap.swap_next('@parameter.inner') end,
    { desc = 'textobject swap next' })
  vim.keymap.set('n', '<leader>A', function() swap.swap_previous('@parameter.inner') end,
    { desc = 'textobject swap previous' })
end

-- ── Highlighting + indentation (Neovim's own treesitter API) ──────────────
local function setup_highlight_and_indent()
  vim.api.nvim_create_autocmd('FileType', {
    group = vim.api.nvim_create_augroup('TreesitterHighlight', { clear = true }),
    callback = function(ev)
      local ft = vim.bo[ev.buf].filetype
      local lang = vim.treesitter.language.get_lang(ft)
      if not lang then return end
      -- Only for filetypes whose parser is actually installed.
      if not vim.tbl_contains(installed_parsers(), lang) then return end
      pcall(vim.treesitter.start, ev.buf, lang)
      -- The rewrite does not set indentexpr by itself (master's `indent.enable` did).
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end,
  })
end

return {
  -- Exposed so tooling (install scripts, health checks) can reuse the exact
  -- list this module installs.
  parsers = PARSERS,
  setup = function()
    local ts = require('nvim-treesitter')
    ts.setup({ install_dir = INSTALL_DIR })

    -- Install missing parsers + queries (async; no-op when already present).
    pcall(function() ts.install(PARSERS) end)

    setup_textobjects()
    setup_highlight_and_indent()
  end,
}
