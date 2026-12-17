-- init.lua — phase 1 bootstrapper
-- Layer order matters. Each layer is a module under lua/<name>.lua
-- that mutates nvim's state as a side-effect (setup-like).

local layers = {
  'vim-options',
  'keymaps',
  'cmds',
  'autocmds',
  'theme',
  'plugins',
}

for _, name in ipairs(layers) do
  local ok, err = pcall(require, name)
  if not ok then
    vim.notify(string.format('[nvim-config] failed to load layer "%s": %s', name, err), vim.log.levels.ERROR)
  end
end

-- local/*.local.lua — optional per-machine override files (gitignore-able).
-- Created by the maintainer when something needs to differ on one box; absent
-- on a fresh checkout. Sourced AFTER the managed layers so overrides win.
for _, name in ipairs({ 'options', 'keymaps', 'cmds', 'autocmds', 'plugins' }) do
  local path = vim.fn.stdpath('config') .. '/lua/local/' .. name .. '.local.lua'
  if vim.fn.filereadable(path) == 1 then
    local ok, err = pcall(dofile, path)
    if not ok then
      vim.notify(string.format('[nvim-config] local override "%s" failed: %s', name .. '.local.lua', err), vim.log.levels.ERROR)
    end
  end
end
