-- plugins/rooter.lua
-- vim-rooter: resolve the project root ONCE at startup, then leave the
-- working directory alone for the rest of the session — no re-rooting as
-- files from other projects are opened. `:Rooter` stays available for manual
-- re-rooting when wanted.
return {
	setup = function()
		vim.g.rooter_manual_only = 1 -- no automatic re-root on BufEnter
		vim.g.rooter_cd_cmd = 'cd' -- the single startup change is session-global, not window-local
		-- Real option name. The legacy config used 'g:rooter_silent_changetocwd',
		-- which is a typo that did nothing, so rooter printed 'cwd: <dir>' on
		-- every root change.
		vim.g.rooter_silent_chdir = 1
		-- Only VCS markers and Makefile mark a root now. rooter's default list
		-- also contains 'package.json', and root detection is breadth-first, so
		-- the NEAREST ancestor wins: a nested package inside a monorepo/worktree
		-- (trm/old-changes/api) was detected as the root, rooter cd'd there, and
		-- obsession then saved the buffer list relative to the moved cwd —
		-- compounding into 'api/api/api/…' paths on every save. '.git' matches a
		-- gitfile too (worktrees have .git as a FILE, not a directory).
		vim.g.rooter_patterns = { '.git', '_darcs', '.hg', '.bzr', '.svn', 'Makefile' }
		local group = vim.api.nvim_create_augroup('rooter-once', { clear = true })
		-- root at the first loaded file (works headless too); VimEnter covers
		-- launches with no file (no-op on an empty buffer)
		vim.api.nvim_create_autocmd('BufReadPost', {
			group = group,
			once = true,
			nested = true,
			callback = function()
				vim.cmd('silent Rooter')
			end,
		})
		vim.api.nvim_create_autocmd('VimEnter', {
			group = group,
			callback = function()
				vim.cmd('silent Rooter')
			end,
		})
	end,
}
