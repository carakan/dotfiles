-- plugins/tmux-navigator.lua
-- Needs no setup; the plugin autocmds handle forwarding once loaded.
-- The two globals from vimrc.local:57-58 are set in vim-options.lua.

return {
  setup = function()
    -- no-op: vim-tmux-navigator.will-handle-this-via-autocmds
  end,
}
