# RETIRED-REPLACEMENTS.md

Retired legacy plugins that the user wants **functional as before**, their exact legacy state, and the cover shipped in `packages/nvim/`. Companion to MIGRATION.md §4f.

Legend: ✅ shipped+verified in sandbox · 🔜 phase 3 · ⚠️ parity gap

| Plugin | Legacy state | Cover | Status |
|---|---|---|---|
| gutentags + atags | active, 1 setting + statusline | vim-gutentags port + fzf-lua tags | ✅ |
| vim-bookmarks | deleted 11-Jul; `<leader>b` coc picker dead | tomasky/bookmarks.nvim, mm-family parity | ✅ |
| smartpairs | deleted 11-Jul | flash treesitter grow/shrink | ✅ |
| vim-matchup | commented out (.vimrc.bundles:25) but wanted | restored verbatim | ✅ |
| zoomwintab | not registered; zoom hints only | snacks.zoom `<C-w>z` | ✅ |
| direnv.vim | commented (.vimrc.bundles.local:34) | re-added verbatim | ✅ |
| fzf-preview.* (coc) | `<leader>o` Ctags, `<leader>b` Bookmarks, `F` ProjectGrep | fzf-lua tags / bookmark_list / grep_project | ✅ |
| ALE | fully active, rich config (vimrc.local:61-137) | nvim-lint + conform.nvim | 🔜 §ALE |

---

## gutentags + atags

**Legacy:** `vimrc.local:203-204` — only setting was `g:gutentags_generate_on_write = 0` (disabled on-write generation for huge monorepos; tags still build on enter). Statusline indicator from `.vimrc.bundles:55` (`statusline+=%{gutentags#statusline()}`). "atags" never had a registered plugin or mapping — the tag *picker* role was `fzf-preview.Ctags` on `<leader>o` (vimrc.local:225, coc-side).

**Cover (shipped):**
- `vim-gutentags` restored in the new manifest; `plugins/gutentags.lua` ports `generate_on_write = 0` verbatim.
- Statusline: lualine component calling `gutentags#statusline()` (shows only when loaded + non-empty).
- Picker: `<leader>o` → `fzf-lua.tags()` (project tags, replaces fzf-preview.Ctags), `<leader>O` → `fzf-lua.btags()` (buffer tags).

**Parity:** exact. Tags file location/pattern handling is gutentags-internal, unchanged. Requires `ctags` binary on PATH (already true on this machine).

## vim-bookmarks

**Legacy:** plugin deleted 11-Jul (`.vimrc.bundles.local:5`); settings left behind: `g:bookmark_sign = ''` (vimrc.local:240) and `<leader>b` = `CocCommand fzf-preview.Bookmarks` (vimrc.local:229 — dead since it routes through coc). vim-bookmarks default maps: `mm` toggle, `mi` annotate, `mn`/`mp` next/prev, `ma` list all, `mc` clear buffer, `mx` clear all.

**Cover (shipped):** `tomasky/bookmarks.nvim` (no deps, lua, extmark signs).
- `plugins/bookmarks.lua` binds the identical mm-family to its verified API (`bookmark_toggle/_ann/_next/_prev/_list/_clean/_clear_all` — metatable-backed exports, confirmed in sandbox).
- Sign glyph `signs.add.text = ''` ports `g:bookmark_sign`.
- `<leader>b` → `bookmark_list` (all bookmarks → quickfix; closest equivalent to the coc fzf-preview picker, works without coc).
- Storage: `stdpath('data')/bookmarks` (global file, replaces vim-bookmarks' per-project `.vim-bookmarks`).

**Parity:** ⚠️ annotations via `mi` use tomasky's keyword table (`@t/@w/@f/@n` → icons) instead of vim-bookmarks free-text annotations; same quickfix workflow otherwise.

## smartpairs

**Legacy:** deleted 11-Jul (`.vimrc.bundles.local:15`). UX: grow the visual selection through successive text objects.

**Cover (shipped):** flash treesitter incremental node selection — visual `<leader>v` grows to the enclosing treesitter node, visual `<leader>V` shrinks. Treesitter-based, so it's *smarter* than smartpairs' regex heuristics. The existing textobjects (`aa/ia/af/if/ak/ik/ac/ic`) remain the precise-entry alternative.

**Parity:** different trigger keys (v-repeat shadowing `v` is not viable), same job.

## vim-matchup

**Legacy:** `andymass/vim-matchup` was commented out in `.vimrc.bundles:25` — the `%` enhancement was NOT active in the final legacy state. User: "it was deactivated but it's functional" → wanted it working.

**Cover (shipped):** restored verbatim, zero config (matching legacy intent) plus the nvim-recommended `matchup_matchparen_offscreen = { method = 'popup' }`. `%`/`g%`/`[%`/`]%` arm per-filetype (matchit protocol); enhanced matchparen included.

## zoomwintab

**Legacy:** no plugin registration found in any manifest (removed earlier); `g:tmux_navigator_disable_when_zoomed = 1` (vimrc.local:58) proves the zoom-window workflow was real.

**Cover (shipped):** `snacks.zoom` — `<C-w>z` toggles zoom; legacy command alias `:ZoomWinTabToggle` also works. tmux-navigator already disables while zoomed (snacks sets the same zoomed w:var the old plugin did).

## direnv.vim

**Legacy:** commented in `.vimrc.bundles.local:34`.

**Cover (shipped):** re-added verbatim. ⚠️ **No maintained lua equivalent exists** — evaluated and rejected: no active fork/rewrite provides the `DirenvExport`/`EditDirenvrc`/`EditEnvrc` commands + env-reload-on-save. The vimscript plugin is self-registering and cheap; commands confirmed in sandbox.

## fzf-preview.* roles (die with coc — covered now)

| Legacy (vimrc.local:225-229) | New |
|---|---|
| `<leader>o` fzf-preview.Ctags | `<leader>o` fzf-lua `tags()` |
| `<leader>b` fzf-preview.Bookmarks | `<leader>b` bookmark_list → quickfix |
| `F` fzf-preview.ProjectGrep `.` | `F` fzf-lua `grep_project()` |
| visual `F` (query from selection) | visual `F` fzf-lua `grep_visual()` |

Note: `F` normal-mode was already shadowed in legacy — built-in char-search-backward stays unavailable (use `T`/`f` or `;`-based motion).

---

# ALE → nvim-lint + conform.nvim (phase 3 implementation spec)

ALE's entire legacy config was recovered from `vimrc.local:61-137`. It is fully replaced in phase 3 by native diagnostics (`vim.diagnostic`), `nvim-lint` (linting), `conform.nvim` (formatting), and LSP (coc successor). **Implementation order: land this WITH phase 3 (LSP), not before** — several linters (tsserver) only make sense once LSP exists.

## 1. Recovered legacy state (exactly what must keep working)

**Behavior (vimrc.local:61-88):**
| Setting | Value | Meaning |
|---|---|---|
| `ale_lint_on_save` | 1 | lint on BufWritePost |
| `ale_lint_on_enter` | 1 | lint on open |
| `ale_lint_on_text_changed` | `'never'` | no typing linting |
| `ale_lint_delay` | 300 | (irrelevant — never lint on change) |
| `ale_set_highlights` | 1 | highlight problem lines |
| `ale_virtualtext_cursor` | 0 | no virtual text |
| `ale_echo_cursor` | 0 | no echo under cursor |
| `ale_sign_column_always` | 0 | signcol auto |
| `ale_completion_enabled` | 0 | coc owned completion |
| `ale_use_neovim_diagnostics_api` | 1 | already native — zero-cost swap |
| `ale_detail_to_floating_preview` | 1 | detail → float |
| signs | `` E · `` W · `` I (+style variants) | glyph set below |
| statusline_format | `[' E %d',' W %d',' I %d']` | never wired into statusline (dead setting) |

**Fix style:** `<leader>f` = `:ALEFix` (vimrc.local:95). **No `ale_fix_on_save`** — fixing was manual-only. Keep that contract.
**Navigation:** `]a` next wrap, `[a` prev wrap (vimrc.local:93-94) — **already wired** in `keymaps.lua` via `vim.diagnostic.goto_next/prev({wrap=true})`; inert until providers exist.

**Linters (vimrc.local:96-112):**
| FT | ALE | Phase-3 replacement |
|---|---|---|
| css/scss | stylelint, prettier | `nvim-lint`: `stylelint` |
| elixir | credo | `nvim-lint`: `credo` |
| eruby | erblint | custom linter def (below) or `erblint` if shipped by then |
| haml | hamllint | custom linter def (below) |
| handlebars | ember-template-lint | custom linter def (below) |
| html | *(none)* | — |
| javascript | eslint, tsserver | `nvim-lint`: `eslint_d`; tsserver → LSP |
| json | prettier | — (prettier-as-linter was noise; drop) |
| lua | luac, luacheck | `nvim-lint`: `luacheck` (drop `luac` — duplicate syntax check) |
| ruby | rubocop | `nvim-lint`: `rubocop` |
| typescript | tslint, typecheck, tsserver | ⚠️ `tslint` is dead upstream → drop. `typecheck` → `nvim-lint` custom `tsc --noEmit` or accept LSP-only. tsserver → LSP |
| vim | vint | `nvim-lint`: `vint` |
| vue | vls, eslint | vls → LSP (volar); eslint → `eslint_d` |

**Fixers (vimrc.local:113-131):** `*` → remove_trailing_lines + trim_whitespace; css/scss → stylelint,prettier; elixir → mix_format; javascript → prettier,eslint; json/markdown/yaml/html/haml/vue → prettier; lua → lua-format; ruby → **syntax_tree** + rubocop; typescript → prettier,tslint(dead→drop); eruby → erblint.

**syntax_tree specifics (vimrc.local:90-92):**
- executable: `~/.asdf/installs/ruby/2.7.8/bin/stree` (⚠️ update to current asdf ruby at implementation time — 2.7.8 is EOL; flag to user)
- ruby args: `--print-width=100 --plugins=plugin/disable_auto_ternary,plugin/single_quotes`
- haml args: `--print-width=90 --plugins=haml`

## 2. Implementation steps

**Step 1 — manifest:** add to `plugins.lua`:
```lua
{ src = 'https://github.com/mfussenegger/nvim-lint' },
{ src = 'https://github.com/stevearc/conform.nvim' },
```
plus `safe('lint')` / `safe('conform')` and `plugins/lint.lua`, `plugins/conform.lua`.

**Step 2 — `plugins/lint.lua`** (behavior parity: enter+save only, never on change):
```lua
return {
  setup = function()
    local lint = require('lint')
    lint.linters_by_ft = {
      css = { 'stylelint' }, scss = { 'stylelint' },
      elixir = { 'credo' }, ruby = { 'rubocop' },
      javascript = { 'eslint_d' }, vim = { 'vint' },
      lua = { 'luacheck' },
      -- eruby/haml/handlebars: register custom defs before use (Step 6)
    }
    -- enter + save only — mirrors ale_lint_on_* = enter:1 save:1 changed:never
    vim.api.nvim_create_autocmd({ 'BufReadPost', 'BufNewFile', 'BufWritePost' }, {
      callback = function() pcall(lint.try_lint) end,
    })
  end,
}
```

**Step 3 — `plugins/conform.lua`** (fixer parity; manual-only `<leader>f`, no format_on_save):
```lua
return {
  setup = function()
    require('conform').setup({
      formatters_by_ft = {
        ['*'] = { 'trim_whitespace', 'trim_newlines' }, -- ALE's remove_trailing_lines+trim_whitespace
        css = { 'stylelint', 'prettier' }, scss = { 'stylelint' },
        elixir = { 'mix' }, javascript = { 'prettier', 'eslint_d' },
        json = { 'prettier' }, markdown = { 'prettier' },
        yaml = { 'prettier' }, html = { 'prettier' },
        haml = { 'prettier' }, vue = { 'prettier' },
        lua = { 'lua_format' },
        ruby = { 'syntax_tree', 'rubocop' },
        typescript = { 'prettier' },
        eruby = { 'erblint' }, -- verify availability at impl time
      },
      formatters = {
        syntax_tree = {
          command = vim.fn.expand('~/.asdf/installs/ruby/2.7.8/bin/stree'), -- ⚠️ re-point to current ruby
          args = { 'format', '--print-width=100',
                   '--plugins=plugin/disable_auto_ternary,plugin/single_quotes', '-' },
        },
      },
    })
    vim.keymap.set('n', '<leader>f', function()
      require('conform').format({ async = false, lsp_fallback = false })
    end, { desc = 'Fix (ALEFix parity)' })
    -- haml variant: per-project override or extra formatter def (stree --plugins=haml, width 90)
  end,
}
```
Note: conform has no `['*']` catch-all pre-1.0-style — if the installed version rejects it, register `trim_whitespace`/`trim_newlines` via a `BufWritePre`-time explicit call or `format_after_save` wrapper replicating ALE's manual-only contract (`<leader>f` first, then extend if user asks). ⚠️ verify at implementation.

**Step 4 — diagnostic presentation** (signs/highlights parity, no virtual text, no echo):
```lua
-- in plugins/lint.lua or a diagnostics block:
local glyphs = { [vim.diagnostic.severity.ERROR] = '', [vim.diagnostic.severity.WARN] = '',
                 [vim.diagnostic.severity.INFO] = '', [vim.diagnostic.severity.HINT] = '' }
vim.diagnostic.config({
  virtual_text = false,          -- ale_virtualtext_cursor=0
  underline = true,              -- ale_set_highlights=1
  signs = { text = glyphs },     -- legacy glyph set
  float = { border = 'rounded', source = true }, -- ale_detail_to_floating_preview
})
```

**Step 5 — statusline:** lualine already ships `'diagnostics'` (lualine_b). Optional legacy-format component:
```lua
{
  function()
    local d = vim.diagnostic.count(0)
    return (' E %d W %d I %d'):format(d[vim.diagnostic.severity.ERROR] or 0,
      d[vim.diagnostic.severity.WARN] or 0, d[vim.diagnostic.severity.INFO] or 0)
  end,
  cond = function() return #vim.diagnostic.get(0) > 0 end,
}
```

**Step 6 — custom linters** for anything nvim-lint lacks (defensive — check `require('lint').linters` first; erblint/hamllint/ember-template-lint may exist upstream by now). Template:
```lua
lint.linters.hamllint = {
  name = 'hamllint', cmd = 'haml-lint', stdin = false,
  args = { '--no-color' },
  stream = 'stdout',
  ignore_exitcode = true,
  parser = require('lint.parser').from_pattern(
    '^[^:]+:(%d+)%s*:%s*[CW]:?%s*(.*)$', { 'lnum', 'message' }),
  severity = vim.diagnostic.severity.WARNING,
}
```

**Step 7 — verify checklist** (run after phase 3 lands):
- [ ] ruby file w/ rubocop offense: sign glyph + underline + `]a`/`[a` navigate with wrap
- [ ] `<leader>f` on messy ruby → stree formats at width 100 w/ single quotes, rubocop second pass
- [ ] haml file → stree width 90 haml plugin (if wired) or prettier fallback
- [ ] no lint on InsertChange (type garbage, no flicker), lint fires on `:w`
- [ ] no virtual text, no cursor echo
- [ ] elixir credo, js eslint_d, vim vint fire
- [ ] lualine shows counts in legacy format

**Step 8 — teardown (with coc):** remove `ale` from `.vimrc.bundles` + the vimrc.local:61-137 block + `]a/[a/<leader>f` nmaps there. Rollback = `nvim -u ~/.vimrc`.

## 3. Accepted losses (surfaced, not silent)

- `tslint` (dead upstream since 2019) — drop; prettier+LSP cover.
- `luac` duplicate — drop in favor of luacheck.
- prettier-as-*linter* (css/scss/json) — formatting-only; redundant with fixers.
- Free-text bookmark annotations → keyword annotations (tomasky).
- smartpairs v-repeat trigger → `<leader>v`/`<leader>V`.
