# `packages/nvim/lua/local/`

This directory hosts **optional, per-machine override files**. Each named
file is `dofile`'d by `init.lua` if present — and silently skipped when
absent. Treat them like the legacy `vimrc.local` escape-hatch: a place
where you (or your dotfiles fork) diverge from the managed layers
without touching git-tracked files.

## The 5 files

| File | Loaded after | Purpose |
|---|---|---|
| `options.local.lua` | `vim-options`     | Per-host editor settings (`opt.*`, `vim.g.*`). |
| `keymaps.local.lua` | `keymaps`         | Extra/override keymaps after the contract is wired. |
| `cmds.local.lua`    | `cmds`            | Extra `:command` definitions. |
| `autocmds.local.lua`| `autocmds`        | Extra autocmd groups. |
| `plugins.local.lua` | `plugins`         | One-off plugin tweaks (e.g. add a path-arg here instead of editing `plugins.lua`). |

## Style

- Lua only — no vimscript heredocs.
- Don't repeat the whole contract; only the deltas. Examples:
  ```lua
  -- options.local.lua
  opt.numberwidth = 5
  vim.g.tmux_navigator_disable_when_zoomed = 0   -- back to default
  ```
  ```lua
  -- keymaps.local.lua
  map('n', '<F2>', '<cmd>tabnext<CR>', { desc = 'Next tab' })
  ```
- Loading order = managed first, then local — so a local override always
  wins for the same key/option. There is no precedence tag; the LOCAL file
  being loaded later is the contract.

## Sourcing mechanics

`init.lua` does:

```lua
for _, n in ipairs({ 'options','keymaps','cmds','autocmds','plugins' }) do
  local path = vim.fn.stdpath('config') .. '/lua/local/' .. n .. '.local.lua'
  if vim.fn.filereadable(path) == 1 then
    pcall(dofile, path)
  end
end
```

A failing local file is logged via `vim.notify` at ERROR level — nvim keeps
running. Wrap risky code in `pcall` if you can.

## Gitignore recipe

```gitignore
# dotfiles/packages/nvim/lua/local/*.local.lua
```

`README.md` and any checked-in stub files stay tracked.
