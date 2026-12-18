# Phase 1 — manual flip to the new config

> **Status (2026-09-08):** the config inside `packages/nvim/` is built and
> passes all isolated verification. **The flip has NOT been executed.**
> Until you run the steps in this file, `~/.config/nvim` still points at
> `~/.vim` (the legacy chain).

Phase 1 is the first time your dotfiles replace the legacy chain. Do each
step in order. Every step has a rollback.

---

## 0. Pre-flight (read)

Before flipping, confirm these hold true:

- `git status` in `~/.dotfiles` shows **only** `packages/nvim/` changed.
  `packages/vim/`, `~/.supra-vim/`, `~/.vim/`, `packages/coc/` are
  untouched (RUN this as the very last verification; see step 3).
- You have a backup target for sessions (just in case — prosession state
  arrives in phase 2, so today's save files stop loading on first flip):
  ```sh
  cp -R ~/.vim/session ~/.vim/session.bak-$(date +%F)
  ```

If either doesn't hold, **stop** and read `packages/nvim/MIGRATION.md` §8
risks before proceeding.

---

## 1. Edit `install.conf.yaml`

In the **vim / neovim** block (currently lines 35-43), replace the four
entries that point at the legacy config with one entry pointing at the
new directory:

```yaml
    # ── vim / neovim (phase-1) ───────────────────────────────
    ~/.config/nvim:
        create: true
        path: packages/nvim
```

The block currently reads:

```yaml
    ~/.vimrc.before.local: packages/vim/vimrc.before.local
    ~/.vimrc.bundles.local: packages/vim/vimrc.bundles.local
    ~/.vimrc.local: packages/vim/vimrc.local
    ~/.config/nvim:
        create: true
        path: ~/.vim
    ~/.config/nvim/init.vim: ~/.vimrc
    ~/.config/nvim/coc-settings.json: packages/coc/coc.json
```

Delete the three `vimrc.*.local` lines **plus** the `~/.config/nvim` block
**plus** the two nested entries (`init.vim`, `coc-settings.json`). The
`packages/vim/*.local` and `packages/coc/coc.json` source files stay in
the repo (rollback relies on them) — only the symlinks die.

The new block is a single dotbot link with `create: true` so first-time
creation works.

---

## 2. Run `./install`

```sh
cd ~/.dotfiles && ./install
```

Dotbot sweeps the old `~/.config/nvim` symlink (which was a symlink to
`~/.vim`) and replaces it with a directory backed by `packages/nvim/`.
Your first launch of nvim will hit `:colorscheme railscasts` and pull
plugins via `vim.pack`. Treesitter parsers install on first activation.
**Let it run** — first boot is slow (network).

> Bundle-load crash? Run `nvim --headless +qa` to error early.

---

## 3. Verify

```sh
nvim +checkhealth
```

Expected: no ERROR rows for `vim.pack`, `provider`, `clipboard`,
`treesitter`, `lsp`, `fzf`, `gitsigns`. (LSP itself lands in phase 3.)

Spot-check the contract:

```vim
:lua print(vim.inspect(vim.api.nvim_get_hl(0, {name='@keyword'})))
:lua print(vim.g.colors_name)             " railscasts
:verbose nmap <leader>ss                  " fzf-lua live_grep
:verbose nmap <C-h>                       " TMUXNavigatorLeft
:verbose nmap <leader>gg                  " snacks.lazygit.open
:verbose nmap s                           " flash jump
```

Last verification — confirm the legacy files are untouched:

```sh
git -C ~/.dotfiles diff --stat packages/vim packages/coc packages/nvim/MIGRATION.md legacy-lua-extracted.lua KEYMAP-COLLISIONS.md
# Expect: only packages/nvim/* has changes.
```

---

## 4. What's live in phase 1

- `:colorscheme railscasts` — new lua colorscheme derived from your own
  `new-railscasts` fork (R3 mitigation).
- `vim.pack` (D2: dein → vim.pack) with the UI/fuzzy/git/editing/syntax
  set from `lua/plugins.lua`.
- fzf-lua 13-keymap contract (NEOVIM-USAGE.md "Fuzzy finding") +
  gitsigns `<leader>pd` / `<leader>pr` + `<leader>gg` (snacks.lazygit).
- vim-tmux-navigator <C-h/j/k/l> cross-pane nav (FIX A.1 from
  KEYMAP-COLLISIONS.md).
- nvim-surround `S`/visual restored (FIX B.2).
- native 0.13 multicursor keys Q/{Visual}Q/gQ/]C (no plugin).

## What intentionally waits

- **Phase 2** — fzf-lua registers, worktrees, sessions, gitsigns hunk nav,
  mini.ai / autopairs decisions, native multicursor final owner.
- **Phase 3** — coc.nvim + ALE + 25 node extensions out, native LSP +
  blink.cmp + nvim-lint + conform.nvim in; keymap-collsion §E/F
  remaining verdicts.
- **Phase 4** — opencode.nvim + omp review-mode + local autocomplete
  against `http://127.0.0.1:8080/v1`.
- **Phase 5** — teardown (`packages/vim/`, `packages/coc/`, dein
  bundles, `~/.supra-vim/`).

**Sessions**: prosession/obsession are KEEP (§4c) but wiring them is
phase 2. First flip = fresh buffers; legacy sessions stay on disk under
`~/.vim/session/` until phase 5 deletes them.

---

## 5. Rollback

Step 5.a — surgical (just the dotbot side):

```sh
git -C ~/.dotfiles checkout install.conf.yaml && cd ~/.dotfiles && ./install
```

Dotbot restores the four legacy `vimrc.*.local` + `~/.config/nvim →
~/.vim` symlinks. Old config boots on next `nvim`.

Step 5.b — runtime kill-switch (don't touch dotbot state):

```sh
nvim -u ~/.vimrc
```

`-u` makes nvim source `~/.vimrc` directly, bypassing
`~/.config/nvim/init.lua` entirely. The legacy chain — `init.vim →
~/.vimrc → ~/.supra-vim/.vimrc → vimrc.local → legacy-lua-extracted.lua`
— fires. Dein bundles stay on disk.

The kill-switch is faster (no `./install`) and useful for "I broke
something, I need nvim RIGHT NOW". The dotbot revert is the clean rollback
for "I'm not going back to phase 1 for a while".

---

## 6. After the flip

- Open a buffer, hit `<leader>gg` → LazyGit opens in a themed float.
  Theme comes from `packages/lazygit/config.yml`, not from nvim (per
  `snacks.lazygit = { configure = false }`).
- Treesitter downloads ~24 parsers on first activation — keep that terminal
  warm for ~1-2 min depending on bandwidth.
- Any error from `vim.pack` reports back to nvim via `:messages`; check it
  if startup feels slow on subsequent days.
- Report issues to `packages/nvim/MIGRATION.md` §9 (open items) — do NOT
  edit this file (FLIP.md) without a phase number.
