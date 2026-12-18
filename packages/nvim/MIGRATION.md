# Neovim Migration — living plan & tracker

> **Contract:** this file is the single source of truth for the migration.
> The user updates checkboxes/notes anytime; the agent MUST re-read this file
> before doing any migration work. Nothing gets built that isn't a checkbox
> here. Companion artifacts:
> [`legacy-lua-extracted.lua`](./legacy-lua-extracted.lua) (all current Lua,
> syntax-checked) · [`NEOVIM-USAGE.md`](../../NEOVIM-USAGE.md) (repo root —
> keymap contract: plugins may be swapped, keys must keep working).

**Status:** 📋 planned — phase 0 done · **Last updated:** 2026-09-04

---

## 0. Goals (priority order, user's words)

1. All-Lua config, easy to tweak
2. Delete outdated/useless addons **first** — AI era: user won't write much code,
   will **review/debug AI-generated code**
3. Migrate to a better package manager (dein.vim → lazy.nvim)
4. AI-first setup: code completion, **local models**, integration with
   **opencode** and **omp** (oh-my-pi) review mode

---

## 1. Decisions log (user answers recorded here)

| Date | Topic | Decision |
|------|-------|----------|
| 2026-09-04 | OMP meaning | **oh-my-pi** — the coding agent at omp.sh (`omp` CLI v18.1.10 already installed). Goal: integrate its **review mode** with nvim (docs at <https://omp.sh/docs> are JS-rendered — read during phase 4) |
| 2026-09-04 | `carakan/pmv.vim`, `carakan/lens.vim` | Find modern lua alternatives; lua port only if nothing exists |
| 2026-09-04 | dash.vim | **KEEP** |
| 2026-09-04 | Legacy vimscript plugins | Q: will migration keep ancient vimscript plugins working in neovim? **A: YES** — nvim 0.12 runs legacy vimscript plugins natively (only `vim9script` is unsupported). Deletion is a choice, never forced. See §4 note |
| 2026-09-04 | Typing-assist plugins | **DELETE** (emmet, closetag, endwise, …). Where a maintained lua replacement exists, swap it in; otherwise just delete. Purge list in §4c |
| 2026-09-04 | Usage doc | `USAGE.md` renamed → **`NEOVIM-USAGE.md`** (repo root), refreshed with all current plugins + keymaps. It doubles as the keymap contract: swapping a plugin is fine, its shortcuts are not |
| 2026-09-04 | Local AI models | **NO research, NO benchmark** (user directive). A server already runs at **`http://127.0.0.1:8080/v1`** (toshLLM + llama.cpp, OpenAI-compatible). Migration connects THAT for **autocomplete** (FIM) |
| 2026-09-04 | Keymap collision audit | Dispatched to M3 agent → artifact: [`KEYMAP-COLLISIONS.md`](./KEYMAP-COLLISIONS.md). Scope: ALL global mappings across the 4 vimscript files + plugin defaults; each collision gets a verdict tied to §4 disposition (plugin kept → fix, plugin deleted → auto-resolves) |
| 2026-09-04 | Collision resolution rule | **coc.nvim always loses.** Until phase 3 removes it, coc is demoted: any kept plugin wins a contested key. Applied as step-0 (§6) |
| 2026-09-04 | Directory hierarchy | Phase-1 scaffold mirrors **[gh0stzk/dotfiles `config/nvim`](https://github.com/gh0stzk/dotfiles/tree/master/config/nvim)**: `init.lua` + `lua/{vim-options,keymaps,cmds,theme,plugins}.lua` + `lua/plugins/*.lua` (one file per plugin). Addition: `lua/autocmds.lua` if the port needs it |
| 2026-09-04 | Plugin-config rule | Config blocks are deleted **ONLY** for plugins absent/commented-out in the dein manifests. ACTIVE plugins keep their config until their §4 disposition executes (hexokinase briefly deleted in step-0, restored same day per user) |
| 2026-09-04 | Lua externalized | `vimrc.local` no longer embeds Lua: the `lua <<EOF…EOF` block was replaced by one call — `lua dofile('~/.dotfiles/packages/nvim/legacy-lua-extracted.lua')` — at the same position (order preserved). `legacy-lua-extracted.lua` is now the live single source (744 lines, headless nvim verified, exit 0). Future lua edits happen THERE, not in vimrc.local |
| 2026-09-04 | Manager → vim.pack | User override: target manager is **`vim.pack`** (nvim 0.12 built-in), NOT lazy.nvim. Phase-1 `lua/plugins.lua` becomes the vim.pack spec/bootstrap; hierarchy (gh0stzk layout) unchanged. Sort plugin also swapped: sQVe/sort.nvim added (explicit URL), christoomey/vim-sort-motion commented out — it was STILL ACTIVE at manifest line 13, silently owning `gs` after being declared deleted |
| 2026-09-04 | 0.12 diagnostic-signs fix | ALE signs showed bare `W`/`E`: nvim 0.11 made diagnostic signs extmark-based (`vim.diagnostic.config().signs.text`) and 0.12 dropped the legacy `sign_define` path — with `g:ale_use_neovim_diagnostics_api=1` ALE flows through it. Fixed in `legacy-lua-extracted.lua` by wiring the existing icon table into `vim.diagnostic.config` (byte-identical glyphs, verified len=3/0xEF). Same config serves phase-3 native LSP diagnostics — keep it in the port |

---

## 2. Current state (verified 2026-09-04)

```
nvim binary:      v0.12.5 (modern — only the config is ancient)
~/.config/nvim →  ~/.vim                    (REAL dir: dein bundles + sessions)
~/.config/nvim/init.vim → ~/.vimrc → ~/.supra-vim/.vimrc   (spf13 fork, vimscript)
~/.vimrc          → ~/.supra-vim/.vimrc     (519 lines + .before/.bundles scaffolding)
~/.vimrc.local    → dotfiles:packages/vim/vimrc.local      (1341 lines, ALL the Lua)
~/.vimrc.bundles.local → packages/vim/vimrc.bundles.local (dein manifest, ~70 plugins)
~/.vimrc.before.local  → packages/vim/vimrc.before.local
coc-settings.json → packages/coc/coc.json   (bun runtime, 25 coc extensions)
omp CLI:          /usr/local/bin/omp  (v18.1.10)
opencode CLI:     asdf shim → npm -g @opencode/cli  (v2.0.22, not brew)
ollama:           NOT installed (phase 4 gate)
```

**Findings that shaped the plan:**
- Package manager is **dein.vim** (spf13 scaffolding), plugins under `~/.vim/bundle/repos/`
- ~30 plugins are already modern Lua (snacks, flash, noice, fzf-lua, gitsigns,
  neogit, octo, bufferline w/ heavy custom colors, lualine, statuscol, …) — the
  plan ports them, doesn't replace them
- treesitter configured with ~45 parsers but `highlight = false` — legacy syntax
  plugins are doing the highlighting today
- coc.nvim + ALE run simultaneously (double completion/lint stack)
- `<leader>a` is double-bound (treesitter swap-parameter + coc-codeaction) — decide once
- `vimrc.local:90` hardcodes `stree` to ruby 2.7.8 asdf path — use shims
- All Lua extracted to [`legacy-lua-extracted.lua`](./legacy-lua-extracted.lua) (731 lines)

---

## 3. Architecture decisions

- [x] **D1 Framework: hand-rolled modular** (`init.lua` + `lua/config/` + `lua/plugins/`, one file per plugin). Rejected LazyVim/kickstart: user's heavy customizations (own colorscheme fork, custom bufferline/lualine, fzf-lua everywhere) would fight any distro
- [x] ~~**D2 Manager: dein.vim → lazy.nvim**~~ **AMENDED 2026-09-04 (user): dein.vim → `vim.pack`** — Neovim 0.12's built-in plugin manager, zero third-party deps on an already-installed 0.12.5. Tradeoff accepted: no lazy-loading (vim.pack.add is eager; per-plugin deferred `add()` calls can be introduced later if startup feels slow)
- [x] **D3 LSP: nvim 0.12 native** `vim.lsp.config` / `lsp.enable`; servers via **Homebrew** (dotfiles philosophy) — EXCEPT `ruby-lsp`/`lexical`: per-project via Bundler (7 asdf rubies; a brew-pinned ruby-lsp mis-serves all but one)
- [x] **D4 Completion: coc.nvim → blink.cmp** (+ friendly-snippets; test a Ruby block snippet end-to-end)
- [x] **D5 Lint/format: ALE → nvim-lint + conform.nvim**, porting existing linter/fixer tables. ALE's `tsserver`/`typecheck`/`vls` entries move to LSP diagnostics, NOT nvim-lint
- [x] **D6 AI stack: opencode.nvim primary** (existing workflow, in-editor accept/reject); **omp review-mode integration**; **local autocomplete via existing toshLLM+llama.cpp server at `http://127.0.0.1:8080/v1`** (user directive: no research, no benchmark). codecompanion.nvim optional via same endpoint. llama.vim & mcphub: cut
- [x] **D7 Treesitter: enable highlight** + migrate to new main-branch API (extracted block is legacy API — see R3/R4)
- [x] ~~**D8 Parallel run: `NVIM_APPNAME=nvim2`**~~ **AMENDED 2026-09-04 (user): NO parallel run.** New config lives directly at `~/.config/nvim` (replacing the `→ ~/.vim` symlink at phase-1 start). Rollback without any alias: `nvim -u ~/.vimrc` boots the legacy chain (init.vim → supra .vimrc → vimrc.local → legacy-lua-extracted.lua) — dein bundles under `~/.vim/bundle` stay untouched until phase 5
- [x] **D9 Teardown via dotbot** `install.conf.yaml` (NOT stow) — runbook in §7

---

## 4. Plugin disposition

> **Note (user answer):** legacy vimscript plugins keep working in nvim 0.12.
> "Keep as vimscript" is a valid outcome — zero-cost, zero-risk. Lua swaps are
> done only where a maintained replacement exists AND the plugin earns its place.

### a) DELETE — dead weight / superseded

- [ ] python-mode, yssource/python.vim, python_match.vim, pythoncomplete (python group — declared useless)
- [ ] UltiSnips (already disabled `'if':0`) + vim-snippets
- [ ] yats.vim, vim-javascript, elzr/vim-json, html5.vim, css3-syntax, scss-syntax, vim-haml, vim-yaml (treesitter covers syntax)
- [ ] keith/rspec.vim (pure syntax, treesitter covers)
- [ ] plasticboy/vim-markdown (markview.nvim covers)
- [ ] vim-over (obsolete)
- [ ] wildfire.vim (covered by targets/flash/textobjects)
- [ ] hexokinase (unmaintained + Go build step; ccc.nvim covers colors)
- [ ] nvim-treesitter/playground (archived upstream)
- [ ] vim-numbertoggle
- [x] vim-gutentags + atags custom command (LSP document symbols + fzf-lua `btags`) — **cut 2026-11-25**
- [ ] kana textobj set: textobj-user, textobj-indent, textobj-function, jasonlong/vim-textobj-css (treesitter textobjects already mapped: ak/ik/ac/ic/af/if/aa/ia)
- [ ] reedes writing group: wordy, litecorrect, textobj-sentence, textobj-quote
- [ ] coc-vetur (Vue2-dead), coc-grammarly, coc-word; tslint/vls references
- [ ] `vimade` config in vimrc.local:968 — plugin not in bundles.local; verify where it loads → expect DELETE (unmaintained)

### b) DELETE — typing-assist purge (user: "I don't type code much")

- [ ] emmet-vim (markup expansion — explicitly deleted)
- [ ] vim-closetag (auto-closing tags while typing)
- [ ] vim-endwise (auto `end` for ruby blocks — AI writes complete blocks)
- [ ] vim-sort-motion → **REPLACED by sQVe/sort.nvim** (installed 2026-09-04 in legacy config, same `gs` operator keys; old plugin commented out of manifest — it had remained active, silently owning `gs`)
- [x] auto-pairs → **cut 2026-11-25** (user: "I don't code much anymore"; nvim-autopairs removed from the new manifest)

**Optional lua swaps (decide during phase 2, not urgent):**
- [x] targets.vim → **cut 2026-11-25** (treesitter-textobjects covers select/move/swap)
- [x] vim-abolish → **cut 2026-11-25** (no replacement; case coercion not needed)
- [ ] splitjoin.vim — keep as vimscript (no maintained lua port; useful when collapsing/expanding AI output)

### c) KEEP (port config as-is)

- [ ] `carakan/new-railscasts-theme` (user's own colorscheme fork — centerpiece)
- [ ] vim-test + tslime.vim (tmux test runner — core of the review workflow)
- [ ] tpope: vim-dadbod + vim-dadbod-ui + vim-dadbod-completion, vim-projectionist (Rails/Ember/Elixir heuristics — big block, port carefully), vim-rails, vim-ruby, vim-rhubarb, vim-obsession + vim-prosession, vim-commentary/nerdcommenter ~~vim-repeat, vim-abolish*~~ (cut 2026-11-25)
- [ ] vim-elixir (treesitter highlights it but elixir ftplugin/indent still owned here)
- [ ] vim-tmux-navigator, vim-rooter, vim-automkdir, close-buffers, conflict-marker, targets.vim*, splitjoin.vim*, vim-closetag→DELETED, lifepillar/pgsql.vim, dash.vim, vim-hexokinase→DELETED
- [ ] Modern Lua natives (port setup from extracted file): snacks, flash, noice, nvim-notify, fzf-lua, gitsigns, diffview, octo, gitlinker, bufferline, lualine, statuscol, scrollbar, smartcolumn, ibl, nvim-surround, nvim-tree, nvim-web-devicons (custom icons block), markview, worktrees, ccc, gx, tailwind-tools, hlslens, nvim-bqf, nvim-recorder (commented — decide), force-cul (commented — decide), friendly-snippets, plenary, nui, promise-async. ~~multicursor~~ (deleted — native 0.13 wins) · ~~neogit~~ (deleted — snacks.lazygit wins)
- [ ] **snacks overlaps:** explicitly disable snacks' session/dashboard modules (prosession/obsession own sessions)

### e) snacks.nvim consolidation (2026-09-04 analysis)

Already-enabled snacks modules: bigfile · indent · image · quickfile · scope · statuscolumn · words.

**DELETED now (snacks already covered them — they were running redundantly):**
- [x] `indent-blankline.nvim` → `snacks.indent` (both were active; snacks keeps the IndentBlanklineIndent1/2 highlight groups; char=' ' mimic for the background-stripe look)
- [x] ~~`statuscol.nvim` → `snacks.statuscolumn`~~ **REVERTED 2026-09-08**: snacks version didn't work out (user) — statuscol.nvim RESTORED with its exact old segments; snacks.statuscolumn set to `enabled = false`

**CANDIDATES (decide during phases 1–2, one at a time):**
- [ ] `nvim-notify` → `snacks.notifier` (enable `notifier` in snacks.setup; VERIFY noice interplay first — noice owns cmdline/messages, notifier owns vim.notify; phase 1)
- [ ] `gitlinker.nvim` → `snacks.gitbrowse` (`<leader>gy` contract: verify gitbrowse copies permalinks, not only opens; phase 2)
- [ ] `nvim-tree` → `snacks.explorer` **or** native `dir.lua` browser (three-way; `<leader>e` currently on native trial; phase 2)
- [ ] `fzf-lua` → `snacks.picker` (BIGGEST: 13 contract keymaps + bat/delta/image preview config; fzf-lua is loved — recommend KEEP unless user wants full consolidation; phase 2+)
- [ ] `neogit` → **DONE 2026-09-08: replaced by snacks.lazygit** (`<leader>gg`, themed float). ~~different paradigm — only if user wants lazygit UX~~ user chose it
- **KEEP (no snacks equivalent):** flash, noice (cmdline UI), gitsigns (hunks/blame), diffview, octo, vim-test+tslime, dadbod, bufferline, lualine (custom railscasts look), scrollbar (no snacks scrollbar module), gx (generic URLs vs gitbrowse), obsession+prosession (no snacks session manager)



### f) NOT migrating — final disposition (2026-09-08, user-reviewed)

**Replaced by snacks/core — deleted:**
- [x] `multicursor.nvim` → native 0.13 multicursor (Q-family)
- [x] `neogit` → snacks.lazygit (`<leader>gg`)
- [x] `indent-blankline.nvim` → snacks.indent (char=' ' bg-stripe mimic)
- [x] `chrishrb/gx.nvim` → **native nvim 0.13 gx** (built-in default map, verified) + snacks.gitbrowse for git URLs — user: "useless"
- [ ] `nvim-notify` → snacks.notifier (currently minimal noice-dep; full switch pending noice-interplay verify)

**Replaced at phase 3 (LSP big-bang — dies with coc):**
- [ ] `coc.nvim` + 25 coc-* extensions (tsserver/solargraph/vetur/grammarly/word/…)
- [ ] `ALE` → nvim-lint + conform.nvim — **full implementation spec: RETIRED-REPLACEMENTS.md §ALE** (settings/linters/fixers parity tables, stree args, custom linters, 8-step plan, verify checklist)
- [ ] `UltiSnips`/`vim-snippets` → blink.cmp snippets (+friendly-snippets, which DOES migrate phase 3)

**Retired — obsolete, no replacement needed (treesitter/core covers):**
python-mode + python group · yats · vim-javascript · vim-json · html5.vim · css3-syntax · scss-syntax · vim-haml · vim-yaml · vim-vue · rspec.vim · vim-markdown (markview) · vim-over · wildfire · hexokinase (ccc; unmaintained Go build) · playground (archived) · vim-numbertoggle · kana textobj set · reedes writing group · ember-tools · vim-caser · yank-code · tagbar · vimade · quick-scope (orphan) · vim-select-replace (never loaded) · vim-sort-motion (sort.nvim) · emmet-vim + vim-closetag + vim-endwise (typing-assist purge) · vim-ember-hbs

**RESTORED / COVERED 2026-09-09 (user requested "functional as old") — full detail in RETIRED-REPLACEMENTS.md:** gutentags+atags (port + fzf-lua tags <leader>o) · vim-bookmarks (tomasky, mm-family) · smartpairs (flash TS <leader>v/V) · vim-matchup (restored) · zoomwintab (snacks.zoom <C-w>z) · direnv.vim (re-added verbatim) · fzf-preview roles (F/<leader>o/<leader>b)

**Skipped deliberately — use case covered elsewhere:**
- [x] `vim-fugitive` — lazygit + octo + gitlinker + diffview cover it (rhubarb note: `:Gbrowse` needs fugitive; if ever missed, add then)
- [x] `posva/vim-vue` — treesitter vue parser (in parser list)
- [x] `bluz71/*` colorschemes, `olimorris/*` (on-disk orphans, never registered)
- [x] `ravitemer/mcphub.nvim`, `dlants/magenta.nvim`, `smoka7/multicursors.nvim`, `nvimtools/hydra.nvim`, `stevearc/dressing.nvim`, `Dkendal/nvim-treeclimber`, `aaronhallaert/advanced-git-search.nvim` — all commented-out in legacy manifest (D6 cuts mcphub/magenta)

**User's own plugins — decision pending (§4d):**
- [ ] `carakan/pmv.vim`, `carakan/lens.vim` — modern lua alternative or retire
- [x] `carakan/new-railscasts-theme` — not ported as plugin; its PALETTE lives in `lua/theme.lua` (R3). Fork stays archived

**Deferred — still coming (not "not-migrating"):**
dadbod stack + pgsql.vim + friendly-snippets (phase 3)

### d) REPLACE / ADAPT

- [ ] `carakan/pmv.vim` → find modern lua alternative; port to lua only if none exists
- [ ] `carakan/lens.vim` → find modern lua alternative; port to lua only if none exists
- [ ] vim-dadbod-completion → needs **blink.compat** source (or dadbod omnifunc) or SQL completion silently dies
- [ ] coc-yank (`<space>y` / `<space>h` yank history) → successor: fzf-lua `registers` (add keymap to phase 3 checklist)
- [ ] `<leader>a` conflict: treesitter swap-parameter vs code-action — pick one (proposal: swap stays, code-action moves)

---

## 5. AI-first stack (phase 4 detail)

- [ ] **Local autocomplete (mandated):** wire `http://127.0.0.1:8080/v1` (toshLLM + llama.cpp, OpenAI-compatible) as a blink.cmp completion source (FIM via `/v1/completions`). No ollama install, no benchmark — the server exists (user directive 2026-09-04)
- [ ] **opencode.nvim** — primary agent surface: context injection, prompt with LSP context, accept/reject edits in-editor
- [ ] **omp (oh-my-pi) review-mode integration** — read <https://omp.sh/docs> (JS-rendered; fetch via agent browser or `omp` CLI rpc modes) and design the nvim surface: likely review comments ↔ buffer annotations
- [ ] codecompanion.nvim — *optional*: same local endpoint works as an OpenAI-compatible adapter if chat/inline actions are wanted later
- [ ] Snippet/lint sanity after coc removal: snippets via blink + friendly-snippets (coc-settings.json referenced UltiSnips — that path is gone)

---

## 5b. Roadmap niceties to adopt (0.12/0.13 built-ins that shrink the plugin list)

Source: [neovim roadmap](https://neovim.io/roadmap/) · running nightly `0.13.0-dev` ("Batteries Included" milestone) has all ✅ items.

| Nicety | Status | Replaces / affects | Action & phase |
|---|---|---|---|
| **Native multicursor** | ✅ 0.13 | `jake-stewart/multicursor.nvim` | **DECIDED 2026-09-04 — native wins, plugin DELETED** (manifest commented, repo dir removed). Commands: Q/{Visual}Q/gQ/]C/g CTRL-A/<C-LeftMouse>. Plain `Q` stays with close-buffers (contract tradeoff) |
| **Load hierarchy** | — | supra-vim layering × gh0stzk modularity | Phase-1 scaffold keeps spf13's best idea — fixed layer order + optional `*.local.lua` override files (the `.vimrc.local` escape hatch, modernized) on top of the gh0stzk layout. See Phase 1 |
| **Treesitter incremental selection via `in`/`an` textobjects** | ✅ 0.12 | legacy `incremental_selection` module (gnn/grn/grc/grm) lost in the treesitter main-branch rewrite (R4) | Phase 1: use native `in`/`an` instead of porting the module; keep old keys as aliases if wanted |
| **LSP default mappings + `:lsp` command** | ✅ 0.12 | part of the coc → native-LSP port (phase 3) | Prefer built-in defaults where they match the contract (`gd`/`K`/`gr`…); only bind what differs |
| **Default statusline: diagnostics + LSP progress-status** | ✅ 0.12 | keeps lualine thin | Keep custom lualine (railscasts look), but drop any hand-rolled LSP-progress components; revisit whether lualine earns its keep later |
| **Image API `vim.ui.img`** | ✅ 0.13 (tmux wrap pending) | eventually `snacks.image` | Already documented in NEOVIM-USAGE.md — inside tmux stays on snacks until nvim adds the Ptmux wrap |
| **`dir.lua` directory browser (netrw replacement)** | ✅ 0.13 | candidate for the unbound `<leader>e` (§9) | Phase 2: bind `<leader>e` to nvim-tree now (mature); re-evaluate native browser when 0.13 stabilizes |
| **Interactive `:!` (`:[range]terminal`, `:write !sudo tee %`)** | 0.13 (in progress) | niche vim-test/pipe patterns | Keep vim-test+tslime (tmux workflow); adopt `:terminal`-range tricks opportunistically |
| **File-change detection (improved `'autoread'`)** | ✅ 0.13 | guard scripts | Set `autoread` in `vim-options.lua`; no plugin needed |
| **`vim.async` structured concurrency / CmdAtom events** | ✅ 0.13 | future config internals | No action now — enables cleaner autocommand/async code in the new config |
| **vim.pack** | ✅ 0.12 | dein.vim | Already the chosen manager (D2) |

## 6. Phases

- [x] **Step 0 — collision fixes in the LEGACY config** (applied 2026-09-04, rule: coc loses; uncommitted, awaiting user review). Edits in `packages/vim/vimrc.local` + `~/.supra-vim/.vimrc`:
  - [x] `<C-h/j/k/l>` restored to vim-tmux-navigator (plain window-move overrides deleted; `<C-w>h/j/k/l` still available)
  - [x] `<leader>a` → treesitter swap-parameter (sole owner); coc code-action moved to `<leader>ca`
  - [x] visual `S` restored to nvim-surround (flash override deleted via `vim.keymap.del` + `<Plug>(nvim-surround-visual)` re-map)
  - [x] `<leader>f` fires instantly (fold-level maps `<leader>f0–f9` deleted — folds disabled via `nofoldenable`)
  - [x] Stale bindings deleted: `<leader>y` (YankCode), `<Leader>ct` (atags), `<leader>is` (playground → `:Inspect` native), `<leader>tt` (tagbar guard block)
  - [x] Orphan config blocks deleted: vimade, matchup, quick-scope *(hexokinase was also deleted, then RESTORED same day — active plugin, see §1 rule)*
  - [x] **Lua externalized**: embedded `lua <<EOF…EOF` block replaced by one `dofile` call to [`legacy-lua-extracted.lua`](./legacy-lua-extracted.lua) (regenerated first to fold in the step-0 lua edits; luajit syntax OK; `nvim --headless +qa` exit 0). vimrc.local shrank by ~700 lines; the extracted file is now the live source
  - Remaining audit verdicts (B/D leftovers, E behavior notes, F prefix hazards) auto-resolve during phases 1–3 per KEYMAP-COLLISIONS.md
  - **System layer audited 2026-09-04** (§H–§L, +351 lines): skhd 66 binds, karabiner 13 rules, kitty 22 maps, tmux ~40 binds inventoried; **`<C-v>` visual-block verdict = SAFE** (J.0); no hard FIX in cross-layer — two system findings queued below
- [x] **Phase 0 — Extract legacy Lua** → [`legacy-lua-extracted.lua`](./legacy-lua-extracted.lua) (731 lines, luajit syntax-checked) · 2026-09-04
- [ ] **Phase 1 — Scaffold** (gh0stzk layout + supra-vim layering, see §1 log) — **SAFE SEQUENCING: 1a build → 1b test isolated → 1c flip last (user-approved):**
  - **1a Build** — everything inside `packages/nvim/` ONLY; no system links, no legacy file touched.
  - **1b Test isolated** — `XDG_CONFIG_HOME=<tmp>` with `<tmp>/nvim → packages/nvim`; headless zero-error load, keymap contract spot-checks, theme `nvim_get_hl` resolution, startup time, vim.pack installs. NOT in daily flow yet.
  - **✅ 1a+1b DONE 2026-09-08 (M3)**: 24 lua files + colors/railscasts.lua; 15 plugins via vim.pack; isolated load EXIT=0, all modules requireable (fzf-lua/surround/etc.), contract maps verified (<C-s>/<leader>ss/<leader>gg/<C-h> tmux-nav/<leader>pd), theme resolves (@keyword @function @string @comment + railscasts bg), startup ~92ms, protected files untouched (shasum-verified). Deferred list in M3 report: coc keys→phase 3, test/tslime/worktrees/dadbod/octo/gitlinker→phases 2-3. 1c flip = MANUAL via packages/nvim/FLIP.md, pending user approval.
  - **1c Flip** — dotbot repoints `~/.config/nvim` → `packages/nvim` (replaces `→ ~/.vim` symlink). Rollback = `nvim -u ~/.vimrc`. Session auto-restore arrives phase 2 — expect fresh buffers at first flip.

  ```text
  packages/nvim/
    init.lua            — sources layers in fixed order, then any local/*.local.lua
    lua/
      vim-options.lua   — layer 1 · options/env (the old .vimrc.before role)
      keymaps.lua       — layer 2 · keymap contract
      cmds.lua          — layer 2b · user commands
      autocmds.lua      — layer 2c
      theme.lua         — layer 3 · railscasts + treesitter @capture mapping
      plugins.lua       — layer 4 · vim.pack manifest (the .vimrc.bundles role)
      plugins/*.lua     — layer 5 · one file per plugin (bufferline.lua, fzf-lua.lua, …)
      local/            — layer 6 · USER OVERRIDES, sourced only if present:
                          options.local.lua · keymaps.local.lua · cmds.local.lua ·
                          autocmds.local.lua · plugins.local.lua
  ```

  ```lua
  -- init.lua sourcing order (the spf13 escape-hatch pattern, modernized)
  require('vim-options'); require('keymaps'); require('cmds')
  require('autocmds'); require('theme'); require('plugins')
  for _, n in ipairs({ 'options','keymaps','cmds','autocmds','plugins' }) do
    pcall(dofile, vim.fn.stdpath('config') .. '/lua/local/' .. n .. '.local.lua')
  end
  ```

  `local/` may hold machine-specific tweaks (gitignore-able) — tweak behavior without touching managed files. **Cutover (R2):** repoint `~/.config/nvim` → `packages/nvim` via dotbot at phase-1 start (replaces the `→ ~/.vim` symlink; rollback `nvim -u ~/.vimrc`). Theme = NEW lua colorscheme from the railscasts palette, oxocarbon-style (R3) — not a fork port. UI plugins first (bufferline colors, lualine, scrollbar, noice, snacks); treesitter new API + native `in`/`an` incremental selection (§5b); `autoread` on (0.13 file-watch)
- [x] **Phase 2 — Fuzzy + git + editing — DONE 2026-09-08 (M3 attempt failed on API; qwen-local hit step cap; implemented by agent inline)**: fzf-lua ✓ (phase 1), gitsigns ✓ + explicit ]h/[h, diffview ✓, octo ✓ (+plenary), gitlinker ✓ (<leader>gy), sessions ✓ (obsession+prosession — REORDER REQUIRED: prosession before obsession in vim.pack list, else prosession aborts its setup), editing ✓ (targets/splitjoin/abolish/repeat/close-buffers Q/conflict-marker/rooter/automkdir/nvim-autopairs §4b swap executed/smartcolumn/hlslens/bqf/ccc/markview/tailwind-tools/gx chrishrb/worktrees), test ✓ (vim-test+tslime, exunit opts, 5 leader-t maps + C-c family), dash ✓ (<leader>d), projectionist ✓ (rails_projections 10 keys + heuristics &mix.exs/ember — byte-identical port), <leader>y → fzf-lua registers (§4d). Verified: 21/21 modules requireable, exit 0 clean run, startup 178ms, zero problem lines. vim.pack gotcha: add-order matters (rtp PREPENDS — later add sources first); basenames must be unique (tpope/vim-ruby vs vim-ruby/vim-ruby conflict)
- [ ] **Phase 3 — LSP big-bang**: native LSP + blink.cmp + conform/nvim-lint land together; coc + ALE + 25 node extensions die. Prefer 0.12 **LSP default mappings + `:lsp` command** wherever they match the keymap contract (bind only the deltas). Full keymap checklist below
- [ ] **Phase 4 — AI**: connect local toshLLM endpoint to blink.cmp for autocomplete; opencode.nvim; omp review-mode integration
- [ ] **Phase 5 — Verification & teardown**: run §6 checklist → dotbot cutover (§7) → delete `~/.supra-vim`, `~/.vimrc*` links, `packages/vim/`, dein bundles. **Tag repo + `tar czf ~/backups/supra-vim-$(date +%F).tgz ~/.supra-vim ~/.vimrc` BEFORE teardown**

### Phase-3 verification checklist

- [ ] `gd` `gy` `gi` `gr` `K` `<leader>rn` `[c` `]c` (definition/type/impl/refs/hover/rename/diag-nav)
- [ ] `<c-space>` completion trigger, `<TAB>` select/expand, `<C-n>/<C-p>` cycle
- [ ] Ruby block snippet expands + jumps
- [ ] `<leader>f` (format/conform), `<leader>a` (resolved conflict from §4d)
- [ ] tslime round-trip: `<leader>tn` sends to tmux pane, test runs
- [ ] dadbod connects to postgresql@18 (`:DB` + dbui), SQL completion via blink.compat
- [ ] fzf-lua: `<c-p>` `<c-t>` `<c-c>` `<leader>ss/sh/sw/sW/sl/ag/m/M` all fire
- [ ] session: `:Prosession` resume + `:Obsession` save
- [ ] colors: railscasts + treesitter highlight look right (R3 pass)

---

## 7. Teardown runbook (phase 5 only — do NOT run early)

`install.conf.yaml` today (lines 35–43):

```yaml
    # ── vim / neovim ────────────────────────────────────────
    ~/.vimrc.before.local: packages/vim/vimrc.before.local
    ~/.vimrc.bundles.local: packages/vim/vimrc.bundles.local
    ~/.vimrc.local: packages/vim/vimrc.local
    ~/.config/nvim:
        create: true
        path: ~/.vim
    ~/.config/nvim/init.vim: ~/.vimrc
    ~/.config/nvim/coc-settings.json: packages/coc/coc.json
```

- [ ] Replace that block with: `~/.config/nvim: {path: packages/nvim}` (the symlink → ~/.vim was already repointed at phase-1 cutover per R2)
- [ ] Manually `rm` supra-created symlinks NOT managed by dotbot: `~/.vimrc`, `~/.vimrc.before`, `~/.vimrc.bundles` (all → `~/.supra-vim/…`)
- [ ] `rm -rf ~/.supra-vim ~/.vimrc.fork 2>/dev/null` (no fork files exist today)
- [ ] `rm -rf ~/.vim/bundle` (dein repos, ~75 plugin trees) — keep `~/.vim/session*` until satisfied, then move sessions to `~/.local/state/nvim/`
- [ ] Delete `packages/vim/` (3 files) and `packages/coc/` from repo; run `./install`; dotbot `clean` sweeps dead links
- [ ] Old config is untouched until this moment = full rollback available

---

## 8. Risks

- **R1 — AI stack design**: ~~Intel iMac = CPU-only local models, benchmark gate~~ **RESOLVED 2026-09-04**: a toshLLM + llama.cpp server already runs at `http://127.0.0.1:8080/v1` — migration consumes it as-is (user: no research, no benchmark). Only unknown is FIM latency on Intel CPU; note tokens/s in this file when first wired
- **R2 — ~~Parallel-run mechanism~~ RESOLVED 2026-09-04 (user)**: no `NVIM_APPNAME=nvim2`. Phase 1 repoints `~/.config/nvim` (currently a symlink to `~/.vim`) at the new config directly — nothing aliased. Legacy rollback = `nvim -u ~/.vimrc`; old bundles stay on disk until teardown (§7)
- **R3 — ~~Colors break first~~ REWRITTEN 2026-09-04 (user)**: no capture-mapping of the old fork. Instead **author a NEW lua-only colorscheme from the railscasts palette**, structured like [oxocarbon.nvim](https://github.com/nyoom-engineering/oxocarbon.nvim): `vim.api.nvim_set_hl` tables covering BOTH legacy groups (`Keyword`, `String`…) and treesitter `@captures`, dark-first. Palette source: `carakan/new-railscasts-theme`. Deliverable at phase 1: `lua/theme.lua` (or `lua/colors/<name>.lua`) — the "looks broken" moment is designed out
- **R4 — treesitter main-branch rewrite** drops `incremental_selection` (gnn/grn/grc/grm), `indent`, `playground` modules; textobjects is a separate repo with its own rewrite; `ensure_installed` becomes explicit installs; `comment` parser removed upstream. Port each module deliberately, not wholesale. **Mitigated 2026-09-04**: incremental selection is now NATIVE via 0.12 treesitter `in`/`an` textobjects (§5b) — one less port
- **R5 — blink + noice/notify float styling**: custom `winhighlight` (vimrc.local:897) needs a pass against blink menus (cosmetic, noticed first)

---

## 9. Open items

- [ ] Where does `vimade` actually load from? (§4a)
- [ ] nvim-recorder & force-cul: commented-out in setup — port or drop?
- [ ] omp review-mode docs reading (JS page) — do in phase 4
- [x] `<leader>a` final owner + step-0 collisions — RESOLVED (§6 step 0; swap keeps `<leader>a`, code-action on `<leader>ca`)
- [ ] Remaining KEYMAP-COLLISIONS.md verdicts (E behavior notes, F prefix hazards like `<C-c>` interplay with `notimeout`) — resolve during phases 1–3
- [ ] tmux: bare `<Tab>` pane picker hijacks nvim completion-Tab inside tmux → add `bind-key -n Tab if-shell "$is_vim" 'send-keys Tab'` next to the vim-tmux-navigator block (`tmux.conf` ~151) — benefits TODAY's coc too (audit J, phase-2 scope)
- [ ] mini.ai / coerce.nvim optional swaps (§4b)
- [ ] nvim-tree has NO toggle keymap → `<leader>e` now opens the NATIVE 0.13 dir browser (trial, `edit .`); nvim-tree reachable via `:NvimTreeToggle` — phase 2 picks one
- [ ] Stale USAGE.md entries already dropped in NEOVIM-USAGE.md: vim-grepper (fzf-lua took over `<leader>ag`), ember-tools, zoomwintab, vim-select-replace, sort-motion (deleted) — verify none are silently expected during phase 2 keymap port

---

## 10. 2026-11-25 — legacy → new port (phase 1 close-out)

The user asked for a migration check: what was still only in the legacy config
(`packages/vim/vimrc.local` + `packages/nvim/legacy-lua-extracted.lua`) and had
to be ported into `packages/nvim/`. Verified by booting the new config headless
(`nvim --cmd "set rtp^=packages/nvim" -u packages/nvim/init.lua`) and probing
options/globals/keymaps at runtime.

### Ported (legacy → new)

| Legacy source | Ported to | Note |
|---|---|---|
| `g:rooter_patterns` (no `package.json`) + `g:rooter_silent_chdir=1` | `lua/plugins/rooter.lua` | the old `g:rooter_silent_changetocwd` was a typo → rooter printed `cwd: <dir>` on every root change; the `package.json` pattern made a nested package win over the worktree root → `api/api/api/…` session paths |
| `pumblend=15` / `winblend=12` | `lua/vim-options.lua` | new config still had the phase-1 values 22/15 |
| `set undofile` | `lua/vim-options.lua` | was never ported → no persistent undo |
| `g:elixir_use_markdown_for_docs=1` | `lua/vim-options.lua` | must be set before vim-elixir's ftplugin reads it |
| treesitter `main` rewrite + `nvim-treesitter-textobjects` | `lua/plugins/treesitter.lua` + manifest | the phase-1 file only assigned legacy fields (`require('nvim-treesitter').highlight = {...}` = no-op on `main`): no textobjects, **no syntax highlighting**, no indent. Now: `ts.setup{install_dir='/usr/local/lib/nvim'}`, `ts.install(PARSERS)`, `vim.treesitter.start()` + `indentexpr` on FileType, and the select/move/swap keymaps (ak ik ac ic af if aa ia / ]m ]] ]M ][ [m [[ [M [] / `<leader>a` `<leader>A`) |
| treesitter `install_dir` | `lua/plugins/treesitter.lua` | legacy kept parsers in `/usr/local/lib/nvim`, not a second copy under `stdpath('data')/site`. 52 parsers installed there (verified) |
| snacks notifier noise filter (`MSG_NOISE`) | `lua/plugins/snacks.lua` | silences the treesitter "attempt to call method" / "Decoration provider" toasts; `NVIM_MSG_FILTER_DEBUG=1` logs drops |
| `HighlightedyankRegion`, `GitSignsAdd` | `lua/theme.lua` | were missing from the modular theme |

### Cut (user: "I don't code much anymore")

Removed from the manifest, config files deleted, `packdel` used so the lockfile
and `~/.local/share/nvim/site/pack/core/opt` stay in sync:
`nvim-autopairs`, `nvim-bqf`, `nvim-hlslens`, `smartcolumn.nvim`,
`conflict-marker.vim`, `vim-abolish`, `vim-repeat`, `targets.vim`,
`markview.nvim`, `tailwind-tools.nvim`. Orphan `gx.nvim` deleted too.
No keymap was lost: none of these had a mapping in the new config, and
targets.vim's textobjects are covered by nvim-treesitter-textobjects.

### Deliberately not ported

- `g:bufferline_echo=0` — removed in bufferline v4 (the option no longer exists).
- `BqfPreviewBorder` / `BqfPreviewRange` highlights — nvim-bqf is cut.
- treesitter **folds** — legacy had `folding.enable = true` but also
  `set nofoldenable`, i.e. folds were never displayed; kept as-is.
- coc/ALE settings, dadbod stack, pgsql.vim, friendly-snippets — phase 3
  (native LSP + nvim-lint/conform).

### Still open

- The FLIP has **not** been executed: `~/.config/nvim` still symlinks to
  `~/.vim`, `install.conf.yaml` has no nvim block and `install-darwin.yaml`
  still links the legacy `vimrc.*.local` files. The user chose to flip later.
- Sessions: `vim-obsession` + `vim-prosession` are both in the manifest with no
  wiring → pick one or drop both (session support is inert as it stands).
- `<leader>e` still opens the native 0.13 dir browser (trial); nvim-tree is not
  in the new manifest (snacks.explorer is disabled).
