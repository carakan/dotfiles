# CHANGELOG — implementation record

What changed on this machine, why, and *how the fix works*. `AGENTS.md` holds
the standing rules an agent must follow; this file holds the history and the
implementation specs behind those rules — the mechanism, the evidence, and
the traps that cost a session to find.

Conventions: newest first, grouped by date, one `###` per subsystem. Each
entry says what changed, why, and how to verify it. Facts that are still
load-bearing as *rules* live in `AGENTS.md`; everything about how the state
was reached lives here.

---

## 2026-12-28

### packages/dsh: DeepSeek Harness standalone desktop app + local qwen4

- **What.** Installed DSH (DeepSeek Harness) **v0.4.0-rc.1** as the standalone
  desktop app (AppImage) and pointed it at the local qwen4 model
  (NoTensorStrata strata-q40, `http://127.0.0.1:23420/v1`, model
  `qwen4-35b-a3b-iq4_xs`). Added `packages/dsh/install.sh` (idempotent: fetch
  AppImage → `--appimage-extract` → symlink the home patch → ensure the
  credentials store → install the desktop entry) and `packages/dsh/
  cordis.patch.yml` (the home patch: qwen4-local provider + default-model
  override). `~/.dsh/cordis.patch.yml` is now a symlink to the repo copy.
- **Why AppImage, and why extracted.** The user chose the standalone installer
  over the npm route. FUSE *mounting* is blocked in this host's shell context
  (`/usr/bin/fusermount: mount failed: Operation not permitted` on bare metal,
  `/dev/fuse` present), so the raw `.AppImage` will not launch; the
  `--appimage-extract` path (no FUSE) unpacks it to
  `~/.local/opt/dsh/squashfs-root/` and the app runs from the extracted
  `AppRun` (Electron, `--no-sandbox --ozone-platform=wayland`). The npm route
  (`@deepseek-ai/dsh`, needs `--allow-scripts` for node-pty/koffi/protobufjs)
  stays a documented headless alternative; both read the same `~/.dsh`.
- **Config layout.** `~/.dsh/cordis.patch.yml` (symlink → repo) is the HOME
  patch, applied to every profile. It inserts the `qwen4-local` provider
  (`dsh-llm-pi-ai/provider`, `api: openai-completions`) and overrides
  `agent-default-model` — the built-in default `deepseek-official/
  deepseek-flash` has no `DEEPSEEK_API_KEY` here and fails every request with
  `MISSING_CREDENTIAL`. The key is **not** in the patch: `apiKeyEnv` names
  `STRATA_API_KEY`, whose value lives in `~/.dsh/.credentials.yaml`
  (`version: 1`, `refs:` map, mode 600) — the managed store the GUI app uses,
  since a GUI launch inherits no shell env. `version: 1` is mandatory (the
  parser rejects a non-empty doc without it: "pre-release flat layout"). The
  app appends `records:` (browser-session/device grants) at runtime; the
  install script preserves them. `contextWindow: 262144` / `maxTokens: 32768`
  are explicit because omitting them makes DSH assume 1,000,000 / 128,000.
- **Verified.** (1) Config composes: `dsh --profile headless --dump-config`
  shows `llm-pi-ai-qwen4-local` and `agent-default-model` → qwen4. (2) Headless
  e2e: `set -a; . ~/.config/strata-q40/env; set +a; dsh --profile headless
  --json "Reply with exactly: OK"` → the model reasoned, then answered "OK"
  (`turn_end: completed`, exit 0). (3) The desktop app launches and stays up
  (48 s+ watch; the only log noise is `vaInitialize failed` and "APPIMAGE env
  is not defined"); its UI model selector reads **"Qwen4-35B-A3B (local)"**.
  (4) Live UI send: typed "Reply with exactly: OK" into the desktop composer →
  qwen4 answered "OK" (Completed in 9 s, 48 tok/s, 9.7K tok) — this exercised
  the credential-**store** path the headless test does not. strata wire
  behaviour confirmed by curl: accepts both `max_tokens` and
  `max_completion_tokens`, streams with `stream_options.include_usage`, reasons
  by default (`reasoning_content`), and `chat_template_kwargs.
  enable_thinking:false` disables thinking — so no `compat.maxTokensField` fix
  is needed.
- **Note.** A running instance is adopted as the `dsh-desktop` service so it
  survives the session; close it and relaunch from the app menu any time.

### packages/lazygit: 0.69.0 branch-log migration and whole-graph branches

- **What.** lazygit is on linuxbrew 0.69.0 (released 2026-12-25; the previous
  repo entry recorded 0.68.0). Migrated `packages/lazygit/config.yml` to the
  0.69 config schema:
  - `git.branchLogCmd` -> `git.branchLogs` and `git.allBranchesLogCmds` ->
    `git.allBranchesLogs`. Both are now arrays of `BranchLogConfig` objects
    (`name`, `customLogCommand`, `wrapLines`, `firstParent`). The existing
    `branch-log.sh` call (dims commits not merged into the selected branch)
    and the two `git log --graph --all` status-panel commands are preserved as
    `customLogCommand` entries, each with `wrapLines: false` because all three
    emit `--graph` output that word-wrapping would break. The two
    `allBranchesLogs` entries are named ("All branches", "All branches +
    reflog") so the cycled main-view title stays identifiable.
  - `git.log.wholeGraphBranches: all` added. 0.69 narrowed the whole-graph
    default to the local branch + its upstream; `all` restores the documented
    whole-repo graph (local+remote branches, tags, refs/stash) that
    `showWholeGraph: true` meant pre-0.69.
  - `keybinding.universal.appendNewline: '<enter>'` removed. It is absent from
    both the 0.68 and 0.69 schemas — a dead key silently ignored all along —
    so `<enter>` keeps lazygit's default binding.
- **Behaviour change (new 0.69 default).** 0.69 splits the files panel into
  staged and unstaged sections (`gui.separateStagedAndUnstagedFiles`, default
  on). This config does not set the key, so it inherits the new default; set
  it to `false` to restore the old single list.
- **Verified.** YAML parses (js-yaml); the whole file validates against the
  0.69.0 `schema/config.json` with zero unknown keys (the only stale keys
  before the migration were `git.allBranchesLogCmds`, `git.branchLogCmd`, and
  `keybinding.universal.appendNewline`). The status-panel cycling actions
  (`allBranchesLogGraph`/`allBranchesLogGraphReverse`) are unchanged
  0.68->0.69, so the existing default-key cycling still works.

### packages/sh: fzf 0.77.0 verification and hl-bg match highlight

- **What.** fzf is on linuxbrew 0.77.0. `packages/sh/fzf.zsh` was verified
  against it — `packages/fzf/check-fzf.sh` passes and the documented 0.75.0
  floor is unchanged and satisfied. Adopted the one 0.77 colour feature that
  helps scanning: the `hl-bg` family (`hl-bg`, `hl-bg+`, `selected-hl-bg`)
  puts a dark-amber background behind matched substrings on top of the
  existing bold-yellow foreground. The colours are appended to `FZF_COLORS`
  behind a runtime feature test (`fzf --color=hl-bg:... --filter`), because
  older fzf rejects an unknown colour name outright (rc=2): on 0.75/0.76 the
  test fails and the append is skipped, so the hard floor stays 0.75. The hex
  values are tunable.
- **Reviewed, not adopted.** 0.76/0.77's `toggle-zoom` and `--spinner` (this
  config uses `--layout=reverse` with no `--height`/`--popup`, so zoom is a
  no-op and the default spinner is fine), `--preview2` (a second preview
  command — no use case yet), `restore-excluded` (nothing excludes items),
  `FZF_FOOTER_LABEL`, and `wait` grouping (no reload-sync here). Recorded in
  the fzf.zsh header.
- **Verified.** check-fzf.sh exits 0 ("fzf 0.77.0 accepts every option this
  repo's config uses"); the documented floor extracts as 0.75.0; sourcing the
  file under zsh on 0.77 confirms hl-bg lands in FZF_COLORS/FZF_DEFAULT_OPTS.

## 2026-12-21

### packages/lazygit: highlight unmerged commits in branch log

- **What.** Added `packages/lazygit/branch-log.sh` and pointed
  `git.branchLogCmd` at it. The script keeps the full-repo `--all` graph log
  (hash, relative date, subject, author, decorations) and computes
  `git rev-list --abbrev-commit --all --not <selected-branch>`; an awk pass
  strips ANSI to match the first 7+ hex hash and dims those rows
  (`\033[2;34m` hash, `\033[2;32m` date, `\033[2;37m` subject) for commits
  from other branches not merged into the selected branch. Commits in the
  selected branch keep normal colours.
- **Verified.** Temp repo with divergent `main` and `feature`: selecting
  `main` dimmed the `feature only` row while `main only`/`base` stayed
  normal; selecting `feature` dimmed `main only` instead. LazyGit starts
  with the config and renders the Remotes log through the script; `sh -n`,
  YAML parse and `git diff --check` pass.

## 2026-12-20

### packages/omp: preserve scrollback on terminal resize

- **What.** `tui.resizeScrollback` in `packages/omp/agent/config.yml`
  changed from `rebuild` to `preserve`, so terminal resizes keep existing
  scrollback instead of rebuilding it.
- **Verified.** `omp config get tui.resizeScrollback` → `preserve`; the
  live `~/.omp/agent/config.yml` symlink resolves to the repo copy.

### packages/lazygit: Fork-like tuning from Axlefublr + usage guide

- **What.** Adapted the useful non-personal values from
  `Axlefublr/dotfiles` at `0808008e` (`lazygit.yml`) into
  `packages/lazygit/config.yml`: compact commit rows (`commitAuthorLongLength:
  9`, `commitHashLength: 4`, `timeFormat: "06.01.02"`,
  `shortTimeFormat: "15:04"`), `scrollHeight: 10`,
  `scrollPastBottom: false`, `shrinkSidePanelsToContent: true`,
  `showRootItemInFileTree: false`, `statusPanelView: allBranchesLog`,
  `skipAmendWarning` + `skipRewordInEditorWarning` (destructive/no-staged
  warnings deliberately left on), `git.diffContextSize: 1` (now matches
  git `diff.context`), and `git.merging.manualCommit: true`. Added a small
  usage guide at `packages/lazygit/README.md` (panels, graph, blame, delta,
  staging, AI commit keys). Kept our graph, delta renderers, branch colors,
  nvim editing, and custom commands; skipped Axlefublr's Helix/fish/niri
  custom commands, `showGraph: never`, diff-so-fancy, and personal keymap.
- **Verified.** YAML parse and 0.68.0 schema-value assertions pass for the
  new options; lazygit starts with the live config in a PTY without config
  errors and the commits panel still shows the all-branch graph.
- **Branch Log view.** Removed the custom `branch-log.sh` wrapper and merged
  the previous rich colored format with the graph/decorate flags into one
  `git.branchLogCmd`:
  `git log --graph --color=always --abbrev-commit --decorate --date=human
  --format="%C(#268bd3)%h%C(#f55350)%d%C(reset) - %C(#FEF9E1)(%ad)%C(reset)
  %s %C(#b28500){%an}%C(reset)" --all {{branchName}} --`. `--all` keeps
  remote branches and merge lanes visible in the graph even when the selected
  branch's recent history is linear (Fork-style whole-repo graph); the
  `[0] Log` preview shows hash, colored refs, human date, subject and author for local
  branches, remotes and tags; the native `[4] Commits` panel remains
  lazygit's internal detailed graph/icons renderer, and `<enter>` on a
  branch/remote/tag opens the native `Commits (<ref>)` subcommits list with
  that exact rendering.
- **Fork parity limits.** lazygit draws the lane graph and colored branch
  labels; commit graph lane colors are per-author (not per-branch), and the
  Commits graph includes only the current `refs/stash` tip while older
  stashes remain in the Stash panel (or the optional `--reflog` status view).

### packages/yabai: fork upgrade 7.11.0 → 7.11.1

- **What.** v7.11.1 is the newest release (2026-12-15, macOS 27.3
  Accessibility all-apps check + managed-window registration fix). Downloaded
  the tarball (`sha256 3995eb698eba786b63aaa3371eecfcb51c73a5f4ea8ea3c3f9826806cb28cccd`),
  verified the `.sha256`, extracted `archive/bin/yabai` and cross-checked it
  against GitHub's bare-asset digest
  `17f1bee9b64873d63de55af84e8cd0a163091fbc1aca7c9fe933d1e9734dc984` (match).
  Backed up the old binary to `~/.local/state/yabai/yabai-v7.11.0.bak`,
  installed the new one with `install -m 755`. Root step: rewrote
  `/etc/sudoers.d/yabai` to `carakan ALL=(root) NOPASSWD: sha256:17f1… /usr/local/bin/yabai --load-sa`
  (mode 640, `visudo -cf` parsed OK; exact bytes verified). Bumped
  `packages/yabai/Yabai.app/Contents/Info.plist` to 7.11.1, replaced the
  agent symlink and ran `launchctl bootout` + `bootstrap`.
- **Verified.** Running daemon `/usr/local/bin/yabai` reports
  `yabai-v7.11.1`; `yabai -m query --spaces` returns 8; agent in `launchctl`
  is alive; SA socket `/tmp/yabai-sa_carakan.socket` is held by `Dock`; live
  `window_focused` signal fired on focusing another managed window (twice);
  payload bundles under `/Library/ScriptingAdditions/yabai.osax` are 2.1.41.
- **Note.** `sudo -n /usr/local/bin/yabai --load-sa` returns exit 1 silently
  on the already-live Dock (manual handshake on the existing socket gets
  EOF); the installed payload bundles are 2.1.41 and the live signal test
  proves the SA is working. Cause not fully diagnosed; no Dock restart or
  payload change was performed.

### packages/git/gitconfig: delta 0.24/0.25 configuration adopted

- **What.** Installed delta is 0.25.0 (2026-12-18, newest). Added 0.24/0.25
  configuration to `[delta]`:
  - `file-folded-style = file-style` — folded files in the TUI now show
    delta's themed file header instead of the plain `diffstat` row (0.24;
    the old `diffstat` keyword in `file-style` is an error in 0.24+).
  - `rgi-editor = /usr/local/bin/nvim` — editor for the new `delta rgi`
    interactive search.
  - Documented 0.25 behaviours (`delta` with no args opens the TUI, automatic
    LF/CRLF line-ending markers) in the config comment.
- **Verified.** `delta --show-config` and `delta tui --show-config` parse with
  no stderr; both show `rgi-editor = /usr/local/bin/nvim` and
  `file-folded-style = file-style`; `delta --show-config` keeps `features =
  navigate hyperlinks line-numbers side-by-side lazygit-carakan` and the
  theme intact.

### packages/lazygit: whole-repository commit graph enabled

- **What.** Fork-style complete history is a graph-viewer feature, not a
  delta feature (delta formats diffs; `delta tui` is a list, not a lane
  graph). Enabled lazygit's equivalent in `packages/lazygit/config.yml`:
  `git.log.showWholeGraph: true` (equivalent to `git log --all`, so local
  and remote branches, tags, and `refs/stash` appear in the commits graph),
  with `showGraph: always`, `order: topo-order`; `gui.commitGraphStyle: auto`
  already picks `detailed` Nerd Font glyphs in kitty. Status keys `a`/`A`
  open/cycle the all-branches graph in the main panel. Added
  `git.allBranchesLogCmds` as the default `--all` view plus an optional
  `--all --reflog` view for older `stash@{N}` commits; note `--all` itself
  includes only the current `refs/stash` tip — the Stash panel is the full
  stash list.
- **Verified.** YAML parses; `order`, `showGraph`, `showWholeGraph` and
  `allBranchesLogCmds` (array of strings) validate against lazygit 0.68.0
  schema. In a temp repo with a feature branch, a remote tracking ref and a
  stash, `git log --all --graph --oneline --decorate` shows the branch,
  `origin/main`, and `refs/stash` plus the stash index parent connected in
  one graph; with two stashes, `--all --reflog` also shows the older
  `stash@{1}` commit (`--all` alone showed only `refs/stash` tip). Delta
  `--color-only` preserves the ASCII graph when used as `git log --graph
  --all` pager. LazyGit was smoke-started with the config in a PTY (no
  config errors).
- **Branch logs through delta (superseded).** A `packages/lazygit/branch-log.sh`
  wrapper was previously used to pipe the log through delta for local
  branches, remotes and tags; it was replaced later the same day by lazygit's
  documented one-line `branchLogCmd` (see the Fork-like tuning entry above).
- **Theme.** Added `gui.theme.branchColorPatterns` with bare branch names
  (current `master` `#FEF9E1`; `main_ubuntu` `#d26681`, `ubuntu` `#b28500`,
  `mauin` `#268bd3`, `new_ubuntu` `#859900`,
  `nvim-native-lsp` `#6c71c4`; the Remotes panel passes the bare name),
  `gui.showBranchCommitHash: true`, `gui.showDivergenceFromBaseBranch:
  arrowAndNumber`. Verified YAML + 0.68 schema types. Limitation: lazygit
  0.68 colors commit graph lanes by author (`authors.AuthorStyle`), not
  branch; wildcard `authorColors: '*': cyan` keeps active/all commit lanes
  cyan. Per-branch commit-row coloring is unavailable; branch names in the
  branches/remotes/status views are colored by `branchColorPatterns`.

### packages/sh — atuin history order: newest-first `hist`, oldest-first TUI

- **What.** atuin exposes no config key for result order (checked the full
  18.29.0 schema — `invert` is UI layout, not ordering), so both surfaces are
  changed in the shell. `atuin history list` defaults to oldest-first; a new
  `hist` alias (`packages/sh/aliases`) runs it with `--reverse false` for
  newest-first. The Ctrl-R / up-arrow search TUI defaults to newest-first;
  `packages/sh/zshrc` wraps atuin's internal `__atuin_search_cmd` — the single
  funnel both widgets pass through (`_atuin_up_search` → `_atuin_search` → it)
  — to prepend `-r` (`atuin search -r` = oldest-first). The wrap is guarded and
  idempotent: it no-ops when the internal is missing or already wrapped (a
  re-sourced zshrc would otherwise double-wrap into recursion), and re-wraps a
  fresh original after an atuin upgrade. The autocomplete ghost-text strategy
  calls `atuin search` directly, so it is unaffected.
- **Verified.** `zsh -ic 'alias hist'` → `hist='atuin history list --reverse
  false'`; `hist` head = newest (`2026-12-20 omp --continue`). Sourcing zshrc
  twice leaves `functions[__atuin_search_cmd]` = `_atuin_search_cmd_orig -r
  "$@"` with `_atuin_search_cmd_orig` still holding the real body
  (`search_args`) — no recursion. `atuin search --cmd-only` head = newest, `-r`
  head = oldest.

## 2026-12-19

### packages/omp/agent/config.yml — resizeScrollback rebuild → preserve (Ubuntu)

- **What.** omp's `tui.resizeScrollback` was `rebuild`: every settled terminal
  resize erased all scrollback and replayed the whole transcript at the new
  width — the visible full redraw-from-the-top jump on window resize. Set to
  `preserve`: repaint only the viewport, keep history wrapped at its old width
  (old lines stay wrapped at the pre-resize width). Applies on next omp start.

### packages/sh/zshenv — zsh completion cascade after `brew upgrade zsh` (Ubuntu)

- **What.** Today's `brew upgrade zsh` (5.9.2 → 5.9.3, 10:20) broke completion
  in every new shell: `compinit`/`add-zsh-hook`/`is-at-least`/`bashcompinit`/
  `zrecompile` "function definition file not found", `command not found: compdef`
  from the omz git/npm/rails plugins, and the reported
  `zsh-autosuggestions.zsh:862/867` errors — a 54-line cascade from
  `zsh -i -c exit`. Mechanism: zsh ties the exported `FPATH` to `fpath`, and a
  child zsh imports an inherited FPATH over its compiled-in fpath. The tmux
  server's global env carried a stale FPATH from a 5.9.2-era shell whose
  compiled-in entry `Cellar/zsh/5.9.2/share/zsh/functions` the upgrade had
  deleted, so every new pane's zsh ended up with no live functions directory;
  compinit never ran, and compdef (defined inside compinit, line 253) plus
  every autoload helper failed with it. Separately the `zsh-autocomplete` clone
  was missing ("plugin 'zsh-autocomplete' not found").
  Fixes: (1) `tmux set-environment -gu FPATH` drops the stale value — new panes
  get the healthy compiled-in fpath (machine state). (2) Cloned
  `marlonrichert/zsh-autocomplete` into `~/.oh-my-zsh/custom/plugins` (machine
  state, §5 — the custom clones are not repo-managed). (3) **zshenv** re-adds
  brew's prefix functions dir — `share/zsh/functions`, a symlink farm brew
  repoints on every upgrade — to `fpath`, `-d`-guarded so macOS stays inert.
  It lives in zshenv, not zshrc-linux, because zshrc's `tmux-agent-hooks`
  (zshrc:58) calls `add-zsh-hook` before zshrc-linux runs, and a stale FPATH
  replaces fpath before any rc file is read — the fix must be in the first file
  zsh reads. This also makes the next `brew upgrade zsh` survivable without
  restarting running shells.
- **Verified.** With the stale FPATH still in the environment:
  `/home/linuxbrew/.linuxbrew/bin/zsh -i -c exit` → cascade gone (only the
  no-tty `stty`/`zle` artifacts of the headless test remain); clean-env variant
  identical; `whence -w compdef compinit add-zsh-hook is-at-least` → all
  `function`; `_zsh_autosuggest_start` defined. Note: bare `zsh` from the
  agent's shell reports 5.9 (an omp-harness artifact — the only zsh on PATH is
  the 5.9.3 keg); the login shell and the full-path binary are the 5.9.3 keg,
  which is what these fixes target.

## 2026-12-18

### packages/systemd/strata-q40.service — headless boot; model moved off the USB disk to the internal SSD

- **What.** Reworked the NoTensorStrata q40 user unit for headless operation
  and a self-contained model. Dropped `After=graphical-session.target`: with
  user linger the manager starts at boot, so the LLM comes up with no desktop
  login. Moved the model pack, trunk view, engram, drafter and the IQ4_XS
  split shards from the external USB disk (`/run/media/carakan/WDATA`,
  SHA256-verified after the move) to the internal SSD
  `/home/carakan/models-local` and repointed `MODELS_ROOT` there (it overrides
  the repo's `models/` symlink). Removed
  `RequiresMountsFor=/run/media/carakan/WDATA` and the `udisksctl mount`
  `ExecStartPre`; added `StartLimitIntervalSec=0` so a slow-arriving disk is
  retried every 15 s instead of tripping the start limit. Kept
  `Conflicts=comfyui.service` + `After=comfyui.service` for GPU exclusivity
  (ComfyUI is now manual-only, not enabled).
- **Docs.** `docs/ubuntu/comfyui-rocm-operations.md` gained a "Manual
  switching (Ubuntu only)" section: the mutual `Conflicts=` means `start` on
  one unit stops the other, so switching is a single `systemctl --user start`
  with no manual stop first.
- **Verified.** `grep` of the committed unit shows `Conflicts=` and
  `After=comfyui.service`, `StartLimitIntervalSec=0`, and
  `MODELS_ROOT=/home/carakan/models-local`, with no `After=graphical-session.target`,
  no `RequiresMountsFor`, and no `udisksctl` `ExecStartPre`. The boot ordering
  (ComfyUI starts first, this unit stops it) is recorded as verified in the
  unit comments; runtime confirmation is `systemctl --user status strata-q40`
  after a no-login boot.

### packages/omp/agent — engram MCP server registered; default model role → DeepSeek-Flash

- **What.** `mcp.json` adds an `engram` stdio server (`command: engram`,
  `args: ["mcp", "--tools=agent"]`) next to `fff-mcp`, giving the agent
  persistent memory across sessions. The top-level `config.yml`
  `modelRoles.default` moved from `minimax-code/MiniMax-M3.1-Flash:high` to
  `minimax-code/DeepSeek-Flash`.
- **Verified.** `jq` parses `mcp.json` and lists `mcpServers.engram`; the
  committed `config.yml` shows `default: minimax-code/DeepSeek-Flash` under the
  top-level `modelRoles` (the nested Strata-server preset is untouched).

## 2026-12-17

### packages: safe Homebrew cleanup + doctor fixes (no kegs uninstalled)

- **What.** Ran `brew doctor` and the repo's cache-only cleanup policy
  (`brew cleanup --dry-run` reviewed; only cache/log candidates removed by
  hand — global `brew cleanup` still banned because it would drop 46
  superseded kegs). Removed 270 cache/log entries (~6.2 GiB): 225 cache items
  including `go_cache`, read-only `go_mod_cache` (after `chmod -R u+w`),
  `cargo_cache`, plus 45 `Library/Logs/Homebrew` dirs. Also removed 3,246
  dangling symlinks (1,922 `postgresql@17` leftovers, 1,324 node mirror
  entries broken by the 26.15.0 swap), fixed `/usr/local/opt/llvm@23` to
  `../Cellar/llvm/23.1.7_1`, and ran `brew link poppler` (47 symlinks).
- **Verified.** `brew list --versions` manifest identical before/after (264
  formulae); `brew doctor` broken-symlinks warning 0 and unlinked-keg warning
  gone; remaining warnings are pre-existing (deprecated casks/formula, tap
  trust/name collisions, Intel Tier 3, `icu4c@78` dependents). Cleanup
  dry-run still lists 46 superseded kegs + 3 non-cache entries, left untouched.

### packages: brew node 26.15.0 and llvm 23.1.7_1 keg symlinks advanced (no rebuild)

- **What.** Homebrew stable moved to `node 26.15.0` and `llvm 23.1.7_1`;
  both are Intel Tier-3 source builds, so the keg symlinks were moved by hand
  to existing content. node: asdf `26.15.0` (present since 2026-12-10) got a
  receipt with `source.versions.stable=26.15.0`, a new
  `Cellar/node/26.15.0 -> ~/.asdf/installs/nodejs/26.15.0` symlink, and all
  22,971 `/usr/local` symlinks pointing at `Cellar/node/26.13.1_3` were
  retargeted (old keg symlink removed; asdf 26.13.0 stays). llvm: receipt in
  parked `~/.local/opt/llvm-builds/23.1.4` rewritten to
  `source.versions.stable=23.1.7_1`, new
  `Cellar/llvm/23.1.7_1 -> 23.1.4` symlink, `opt/llvm` repointed, old
  `23.1.6` label removed, `libLLVM-23.dylib` still the parked build.
- **Verified.** `brew outdated` has no node/llvm; `brew info` reports
  installed `node 26.15.0` / `llvm 23.1.7_1`; `/usr/local/bin/node
  --version` v26.15.0, `npm` 11.21.3; asdf shim still `v22.23.0`;
  `llvm-config --version` 23.1.4 (expected build-version skew).
- **Docs.** `docs/brew-intel-symlink-workaround.md` layout updated + session
  2026-12-17 note appended.

### packages/awscli: reinstalled via Homebrew after CRT ABI mismatch

- **What.** `aws --version` failed importing `_awscrt`: the old awscli
  2.39.0_1 linked `libaws-c-auth.1.0.dylib`, while `aws-c-auth` had been
  upgraded to 1.2.0 (providing only `libaws-c-auth.1.2.0.dylib`). Ran
  `brew reinstall awscli`; the build of `awscrt` 0.38.1 then failed because
  `aws-c-io` 1.1.1 lacked `aws_event_loop_group_new_static_default`.
  Upgraded `aws-c-io` 1.1.1→1.1.4, `aws-c-common` 1.0.4→1.0.8, `s2n`
  1.7.13→1.7.16 and `aws-c-auth` 1.2.0→1.2.1 from source, then reinstalled
  awscli: 2.39.0_1 → 2.44.2 (2 min 38 s source build).
- **Verified.** `aws --version` → `aws-cli/2.44.2 Python/3.15.3
  Darwin/25.6.0 source/x86_64`; the Cellar venv imports `awscrt 0.38.1` and
  `awscli 2.44.2`; `aws help` renders.

## 2026-12-16

### packages/lazygit: 0.68.0 new config options and blame keybindings

- **What.** lazygit is on Homebrew's 0.68.0 (released 2026-12-12; previous
  repo entry recorded 0.66.3). Adopted the new 0.67/0.68 options in
  `packages/lazygit/config.yml`:
  - `git.skipHookPrefixes` (array; `git.skipHookPrefix` string was renamed)
    with `WIP`, `fixup!`, `squash!`, `amend!`; any matching prefix skips
    pre-commit hooks, and the first entry backs `w` ("commit without
    pre-commit hook").
  - `update.days: 0` disables lazygit's own update checker — it is installed
    via Homebrew (`brew upgrade lazygit`); manual check remains `u` in the
    status panel.
  - New 0.68 blame keys written explicitly: `keybinding.main.showOriginOfLine:
    <enter>` (in a diff, jump to the commit that last changed a `-`/context
    line), universal `jumpBack`/`jumpForward` on `<alt+left>`/`<alt+right>`
    (and `<alt+b>`/`<alt+f>`) to walk the blame history, and
    `showCommitMessage: u` to pop the commit message over the diff.
- **Removed upstream options checked.** `gui.sidePanelWidth` is gone in 0.68
  (this config already used `expandedSidePanelWeight`); `git.log.order:
  default` was removed (not set here).
- **Verified.** YAML parses (`ruby -ryaml`) with all new keys and values;
  each key/type matches the 0.68.0 `schema/config.json` (`skipHookPrefixes`
  string array, `update.days` integer >= 0, jumpBack/jumpForward string
  arrays, showCommitMessage/showOriginOfLine strings). lazygit 0.68.0 starts
  in a temp repo with this config and logs no config errors. AGENTS §5
  updated to 0.68.0.

## 2026-12-15

### packages/finetune: fork v2.0.2 replaces upstream 1.9.0; Acoustic preset configured

- **What.** Uninstalled the Homebrew cask (`brew uninstall --cask finetune`,
  upstream ronitsingh10/FineTune 1.9.0) and installed the
  MinecraftNerrd1337/FineTune fork v2.0.2 manually to
  `/Applications/FineTune.app` (`FineTune.dmg` sha256
  `1316161d64c5e8b31a4dd82855286c8554a2241d77253ae98cb87595748d958a`,
  quarantine stripped). The fork is based on upstream 1.9.0 and supersedes it
  feature-wise (upstream last released 2026-07-09; fork shipped v2.0.0–2.0.2
  on 2026-11-23..2026-12-08 with EQ Manager, FIR convolution, Equalizer APO
  import/export, per-DAC AutoEQ and DAC volume plugins). It is self-signed
  "FineTune ZebraPaw" (not notarized), so brew cannot supply it; the Brewfile
  comment records the manual install and the reason.
- **Configured.** `~/Library/Application Support/FineTune/settings.json`
  (JSON, loaded at launch): Launch at Login on (Settings → General,
  SMAppService registered), Loudness Compensation + Loudness Equalization on,
  and the built-in **Acoustic** 10-band preset
  (`[0,1,2,2,1,0,1,2,2,1]`) on 14 installed audio apps (Music, Safari, TV,
  Podcasts, IINA, Chrome, Discord, Spotify, Arc, WhatsApp, Firefox, Firefox
  Developer Edition, VLC, Zoom). The same configuration is reproducible via
  the new idempotent `packages/finetune/apply-settings.sh` (backups in
  `~/.local/state/finetune/`). A backup of the pre-configuration file sits at
  `settings.json.pre-configure.bak`. Added the **Sony WH-1000XM6** AutoEQ
  preset: the Super Review profile (the source FineTune's catalog dedup
  picks; Kuulokenurkka is not in its priority list), preamp -4.6 dB, 10
  filters, `matchedBiquad` engine, stored as a `created` preset with stable
  id `sony-wh-1000xm6-super-review` and attached via
  `deviceAutoEQ["58-18-62-3B-DD-48:output"]` (CoreAudio UID from
  `/Library/Preferences/Audio/com.apple.audio.SystemSettings.plist`). Source
  text: `packages/finetune/sony-wh-1000xm6-super-review.txt`. The XM6 is
  paired but not connected, so the correction activates on connect. Trap
  recorded in AGENTS §9: an `imported` entry is re-parsed at launch (float32
  Q) and split into a new UUID preset; `created` is stable.
- **Verified.** `defaults read` / `codesign` show bundle
  `com.finetuneapp.FineTune` v2.0.2 signed by "FineTune ZebraPaw"; app
  launched after the swap and its settings file survived a relaunch with the
  14 preset entries + loudness/launch flags; Settings → Audio shows the
  Loudness Compensation toggle on (AX value 1); Launch at Login appears as an
  `application.com.finetuneapp.FineTune.*` service in launchd. After the XM6
  script run and relaunch, `autoEQUserProfiles` holds exactly the one stable
  id, `deviceAutoEQ` points at it, 10 filters, engine `matchedBiquad`, and no
  split occurred.
- **Permission granted** (user, 2026-12-15): TCC has
  `kTCCServiceAudioCapture` and `kTCCServiceBluetoothAlways` for
  `com.finetuneapp.FineTune` with `auth_value = 2` (allowed).

### packages: Boom 3D uninstalled

- **What.** Removed `/Applications/Boom 3D.app`, its SMAppService helper
  `com.globaldelight.Boom3DHelper` (bootout), preferences
  (`com.globaldelight.Boom3D*.plist`), Application Support (`Boom3D`,
  `com.globaldelight.Boom3D`), caches, HTTP storages, logs and CrashReporter
  entry. Boom 2 (`/Applications/Boom 2.app`, 1.7.22) is a separate Global
  Delight app and was left untouched.
- **Root step applied** (user): the shared HAL plugin
  `/Library/Audio/Plug-Ins/HAL/BoomAudio.driver` was removed and CoreAudio
  reloaded (`launchctl kickstart -k system/com.apple.audio.coreaudiod`).
- **Verified.** `Boom 3D.app` and all Boom 3D user paths are gone;
  `launchctl list` has no globaldelight entries; `/Library/Audio/Plug-Ins/HAL`
  now holds only `ParrotAudioPlugin.driver`; Boom 2 paths remain (untouched).

### packages/easyeffects — Media preset + autostart that keeps its sink the default output

- **What changed**: new `packages/easyeffects/` — `Media.json` (output preset:
  4-band EQ → bass_enhancer → maximizer), `easyeffects.desktop` (XDG
  autostart), `ensure-audio.sh` (starts EasyEffects and keeps "Easy Effects
  Sink" the default playback sink). `install-linux.yaml` links the desktop
  entry into `~/.config/autostart/`, links the preset into
  `~/.local/share/easyeffects/output/`, and chmods the helper. The live
  autostart entry and preset are symlinks to the repo copies.
- **Why**: EasyEffects 8.1.2 did nothing out of the box for media: it creates
  the "Easy Effects Sink" virtual sink but never makes it the default, so
  audio played to the hardware sink bypassed the effect chain entirely — and
  it had no autostart, so it did not survive reboots. `wpctl set-default`
  accepts only a numeric node id, and that id changes every time EasyEffects
  recreates the sink, so a one-shot "set default" is not enough — the default
  must be re-asserted after each restart.
- **How it works**: `ensure-audio.sh` forks a background poller that watches
  `wpctl status` for the sink's node id and runs `wpctl set-default <id>`
  whenever that id *changes*, then execs EasyEffects so the process is tied to
  the login session and the poller dies on logout. The poller acts only on id
  changes, so it never fights a manual default-device switch. The Media preset
  is a gentle V-curve (lo-shelf +2 dB @80 Hz, -1 dB @250 Hz, +1.5 dB @3.5 kHz,
  hi-shelf +2 dB @9 kHz) plus a subtle bass enhancer and a maximizer at -2 dB
  for loudness; the bass-enhancer stage is the toggleable bass boost.
- **Evidence**: loading `Media` wrote `equalizerrc`/`bassEnhancerrc`/
  `maximizerrc` with exactly those values. Playing a test tone through the
  sink brought up the live chain `easyeffects_sink → ee_soe_equalizer →
  ee_soe_bass_enhancer → ee_soe_maximizer → ee_soe_output_level →
  alsa_output…1f.3` (effects are lazily instantiated on first audio — an idle
  graph shows only the visualizers, which is normal). End-to-end: after
  `wpctl set-default 46` (hardware), running the helper re-asserted the Easy
  Effects Sink within 3 s. `desktop-file-validate` passes and the icon
  `com.github.wwmm.easyeffects.svg` is present.
- **Verify**: `easyeffects -p` lists "Media"; with audio playing,
  `pw-link -l | grep ee_soe` shows the equalizer/bass_enhancer/maximizer nodes
  in the chain; after a reboot + login, EasyEffects starts and the Easy
  Effects Sink is the default output.

### packages/sh/zshenv — linuxbrew on PATH so the phone tmux autostart fires on Ubuntu

- **What changed**: `packages/sh/zshenv` now prepends
  `/home/linuxbrew/.linuxbrew/bin` to PATH, guarded by `-d` so macOS (no
  `/home/linuxbrew`) stays inert.
- **Why**: the tmux autostart block at `packages/sh/zshrc:13` guards on
  `(( $+commands[tmux] ))` and runs long before `zshrc-linux` sources
  `brew shellenv` (`zshrc:209`) — the only other place linuxbrew enters PATH.
  On Ubuntu tmux lives **only** in linuxbrew, so at line 13 it is not on PATH
  yet: the block silently skips on every phone SSH login, the user lands in a
  bare shell, and a hand-run `tmux attach` reads `clear-on-attach off` (the
  server default `tmux.conf:403` sets at server start) → primary screen →
  Termius keeps the swipe for its own scrollback → no mobile scrolling. macOS
  never hit this (tmux at `/usr/local/bin`, on PATH from boot), which is why
  the 2026-12-14 zshrc un-gating looked complete but the bug returned on
  Ubuntu after the 2026-12-15 11:39 reboot reset the server option to off.
- **Evidence**: post-reboot the phone shell's PATH had no linuxbrew and the
  block was skipped (`clear-on-attach` stayed `off`, client attached by hand
  at 12:37). With the zshenv fix, a login shell evaluated at the block's exact
  position (minimal ZDOTDIR: real zshenv, no omz/zshrc-linux) reports
  `AT-BLOCK: FIRES`, `command -v tmux` → `/home/linuxbrew/.linuxbrew/bin/tmux`,
  PATH ordered `.local/bin → linuxbrew → system`. An end-to-end simulated
  phone login (`env -i` + `SSH_CONNECTION`, real `.zshrc`, throwaway
  `e2etest` session) attached a tmux client — the block fired and exec'd the
  attach — without disturbing the desktop/phone clients on `main`.
- **Verify**: reconnect from Termius (fresh SSH login): it auto-attaches to
  tmux on the alternate screen and swipes scroll. The live server was also set
  `tmux set -s clear-on-attach on` as an immediate mitigation.

## 2026-12-14

### tmux/zshrc — Termius mobile swipe scrolling restored on Ubuntu

- **What changed**: `packages/sh/zshrc` no longer gates the phone's
  `clear-on-attach` fix to macOS. The SSH autostart block now runs
  `tmux set -s clear-on-attach on` unconditionally before `exec tmux
  attach-session`, so an SSH (phone) login gets the **alternate screen**
  again. `b5b0ef4` had restricted that line to `Darwin`, which left Ubuntu
  phones on the primary screen and killed swipe scrolling.
- **Why**: Termius only converts a one-finger swipe into mouse/wheel events
  when tmux is on the alternate screen. On the primary screen it keeps the
  swipe for its own scrollback, so the gesture never reaches tmux at all.
- **Evidence** (2026-12-14, live server, tmux debug log): with
  `clear-on-attach on` the phone's tty produced 320 `WheelDownPane` + 33
  `WheelUpPane` events and scrolling worked; with it `off`, **zero** mouse
  events. Same server, one option flipped. `pane-scrollbars auto-hide`
  (which adds `?1003h`) was present throughout and is *not* the cause — it
  stays as-is.
- **Verify**: reconnect over SSH from Termius and swipe in a pane with
  output; it scrolls. `tmux show-options -sv clear-on-attach` reads `on`
  at the phone's attach.
- **Trap**: `clear-on-attach` is a *server* option read at each client's
  attach (`tty_start_tty`), so the desktop's local reset
  (`[[ -z "$SSH_CONNECTION" … ]] && tmux set -s clear-on-attach off`) and
  the phone's `on` contend for one value — whichever runs last before an
  attach wins. That is why the fix must sit immediately before the phone's
  `exec`, not in `tmux.conf`.

## 2026-12-13

### nvim — the legacy chain restored (user: "flip back to legacy")

- **What changed**: neovim booted config-less on this box. The legacy chain
  (`~/.config/nvim/init.vim` → `~/.vimrc` → `~/.supra-vim/.vimrc` →
  `.vimrc.{before,bundles,local}.local` → `legacy-lua-extracted.lua`) was
  broken three ways:
  1. `install-linux.yaml` never linked `~/.vimrc.before.local`, `~/.config/nvim`
     or `~/.config/nvim/init.vim` (install-darwin.yaml always had them), and
     nvim 0.13 does **not** fall back to `~/.vimrc` when `~/.config/nvim` is
     absent — it boots with no config at all. Both links added.
  2. `~/.supra-vim` (the spf13 fork) and `~/.vim` (the dein bundle tree) did
     not exist here. Installed via the documented bootstrap (README
     "Install supra-vim"); `vim` is a hard prerequisite of that bootstrap and
     is now a brew formula. `~/.dotfiles` → `~/dotfiles` added to the manifest:
     the repo's vim/lua files hardcode the macOS `~/.dotfiles` checkout path
     (vimrc.local's `dofile` of legacy-lua-extracted.lua and the fzf-lua
     dofile), and this box keeps the repo at `~/dotfiles`.
  3. Two fresh-install version mismatches against the legacy config:
     - **nvim-treesitter**: `rev: main` no longer carries
       `lua/nvim-treesitter/configs.lua` (deleted by 692b051b "feat!: drop
       modules"), so `require('nvim-treesitter.configs')` at
       legacy-lua-extracted.lua:342 aborted the entire lua block — 400 lines
       of plugin setup skipped. Pinned to 310f0925, the last main commit
       before that refactor; revisit when the legacy lua moves to the new
       treesitter API (MIGRATION.md phase 3).
     - **nvim-scrollbar**: pinned `refactor/v2`, which rejects the v1 option
       names the dormant block still used (`max_lines` et al). Rewritten to v2
       per the 2026-11-16 mapping: handlers→providers, handle→scrollbar.thumb
       with color→highlight.bg, marks `<T>`.color→highlight.fg, folds→
       `unit="screenline"`, show/max_lines moved inside the scrollbar block.
- **How to verify**: `nvim --headless '+qa'` exits 0 with no `E` errors
  (colorscheme resolves, the lua block runs to completion); `./install` rc 0.
- **Known remaining**: coc.nvim prints "node is not executable" on every
  start — `vimrc.before.local` hardcodes the macOS asdf node path
  (`~/.asdf/installs/nodejs/22.23.0/bin/node`); this box has node only via
  linuxbrew (v26) and no asdf nodejs, and coc.nvim additionally needs its
  `npm ci` build. Left as-is for now; the fix is making those provider paths
  cross-platform.

### dotfiles — the `ubuntu` branch folded into the `main_ubuntu` structure

- **What changed**: everything the `ubuntu` branch carried (host config, the
  ROCm/LLM/GPU helpers, the systemd units, the docs) now lives in the
  `packages/<topic>/` layout `main_ubuntu` uses. The flat top level (`zshrc`,
  `tmux.conf`, `bashrc`, `vimrc.local`, `gitconfig`, `aliases`, `gpu/`, `llm/`,
  `rocm/`, `services/`, `systemd/`, `omp/`) is gone, and `install.conf.yaml` +
  `install-linux.yaml` are the only manifests. Merged as a real merge
  (`git merge ubuntu` on a branch off `main_ubuntu`), so both histories stay
  reachable and nothing had to be re-typed.
- **Why**: the two layouts had diverged 42 vs 102 commits from the `42ac014`
  base, so host fixes landed on one branch and never reached the other — the
  Ubuntu box kept a 10.0-era ROCm block while the docs said 10.2.
- **Where each Ubuntu-side thing went**: `gpu/*` → `packages/gpu/`; `llm/*` →
  `packages/llm/`; `rocm/*` → `packages/rocm/`; `systemd/*` →
  `packages/systemd/` (now linked from `install-linux.yaml`, which also gained
  the `tmux-fzf-*` links); `services/tmux-fzf-*` → `bin/`;
  `services/tmux-clip` → folded into `bin/clipcopy`, which gained its `xsel`
  fallback and its stdin drain (a reader that exits without draining makes
  tmux's `copy-pipe` writer die on SIGPIPE and the copy is lost silently);
  `omp/models.yml` → `packages/omp/models.yml`; `clean.sh` → removed, it was
  byte-identical to `bin/ubuntu_clean_rocm.sh`; `zshrc` → its Linux-only
  content moved into `packages/sh/zshrc-linux`; `tmux.conf` → its three deltas
  moved into `packages/tmux/tmux.conf`; `bashrc` → its linuxbrew `shellenv`
  line moved into `packages/sh/bashrc`; `vimrc.local` → dropped,
  `packages/vim/vimrc.local` is a strict superset; `USAGE.md` → dropped, it was
  in the merge base, `ubuntu` never touched it, and `main_ubuntu` deleted it.
- **Host fixes ported** (they existed only on `ubuntu`): `ROCM_VERSION`
  10.0.0 → 10.2.0, the `python@3.13` PATH pin (aliases do not cover shebangs
  or non-interactive children), `~/rocm-devel/env.sh` sourcing, the `HOMEBREW_*`
  tuning, `SSH_AUTH_SOCK` for the systemd user agent (guarded on the socket
  existing — an `SSH_AUTH_SOCK` pointing at a missing socket leaves ssh with no
  agent), `taillog`/`taillogg`. `tmux-battery` is *not* among them: `@onedark_widgets`
  carried `#{battery_graph}`/`#{battery_percentage}` with no plugin loaded to
  define them, so the status line rendered the placeholders, and this hardware
  has no battery at all. The whole battery configuration is deleted — the
  plugin line, the placeholders and the `if-shell` gating that was first added
  to make them conditional — leaving `@onedark_widgets "#(prefix_highlight)"`.
- **Deliberate supersessions**: `main_ubuntu`'s `bin/clipcopy` + the
  `Enter`/`y`/`MouseDragEnd1Pane` binds replace `tmux-clip` and
  `@override_copy_command`; `bin/tmux-float-toggle` + `prefix F` replace the
  old `prefix B` float toggle; `packages/sh/fzf.zsh` replaces the `zshrc` fzf
  block (its own `FZF_COLORS`, and it pushes `FZF_DEFAULT_OPTS` into the tmux
  server itself); `hyoretsu/tmux-persist` replaces `tmux-resurrect`.
- **Host state that only existed in `$HOME` is now in the repo** (AGENTS.md
  §0b): the `comfyui.service` / `strata-q40.service` GPU-exclusivity fix
  (`Conflicts=` in `[Unit]`, `Restart=on-failure`) was on this box only — the
  branch copies still had `Conflicts=` under `[Service]`, where systemd
  ignores it, so both units ran together after a reboot and hung on the GPU.
  Same for `gh`'s `clipboard: enabled`, VS Code's
  `security.workspace.trust.untrustedFiles`, and omp's
  `~/.omp/agent/config.yml` (the `local-qwen4` preset for the Strata server,
  the `minimax-code/MiniMax-M3.1-Flash:high` default this box actually runs,
  `theme.dark`, `update.auto`). `packages/opencode/commands/` gained a
  `.gitkeep`: the COMMON manifest links it and git does not track empty
  directories, so a fresh clone had a link to nothing.
- **Font (user's call)**: this box keeps the font it already had —
  `font_family Maple Mono NF`, `bold_font auto` / `italic_font auto`, its
  `symbol_map U+E000-U+F8FF,U+F0000-U+FFFFF` and `font_size 11.5`. The
  `MapleMono-NFMono-unhinted.zip` (v8.0-beta.4) install and `fc-cache -f` are
  still on the box but unused: `packages/kitty/kitty.conf` names the NF faces
  again, and the NFM PostScript names above them are overridden by that block,
  exactly as on the `ubuntu` branch. PLATFORMS.md keeps documenting NFM/NFMT as
  the macOS dependency.
- **Branch topology + terminal choices (user's call)**: the merge
  fast-forwarded onto `main_ubuntu` (3517473, parents 37044ae + db0fdac) and
  the working `ubuntu-migrate` branch was deleted — `main_ubuntu` is the only
  branch. `kitty_mod ctrl+shift` and `text_composition_strategy platform` stay
  at the values this box was already running, not main_ubuntu's `ctrl+alt` /
  `legacy`. `ZSH_TMUX_AUTOSTART` stays main_ubuntu's `true`; the one-line flip
  is `export ZSH_TMUX_AUTOSTART=false` in `packages/sh/zshrc` if new windows
  dropping into tmux turns out to be unwanted here or on the Mac.
- **atuin**: `packages/sh/zshrc` ran `eval "$(atuin init zsh)"` unguarded, so
  every interactive shell printed `command not found: atuin`. Guarded it like
  the zsh-patina line below it *and* installed atuin 18.28.0 here
  (`brew install atuin`, bottled), so the guard passes and shell history search
  works.
- **tmux autostart** (user report: a new zsh shell did not pick tmux up): the
  omz tmux plugin's autostart dies silently whenever the inherited `TERM` is
  `dumb` or empty — tmux's client answers `open terminal failed: terminal does
  not support clear` and the shell stays plain. `packages/sh/zshrc` now
  normalises a dumb/empty `TERM` to `xterm-256color`, so the autostart always
  has a terminal it can use. On this box the tmux server was also down and
  `tmux-persist`, `tmux-fingers` and `tmux-fuzzback` were absent from
  `~/.tmux/plugins/` (tpm never installed them), so a dead server took every
  session with it; installing them restores session persistence.
- **"zsh tmux plugin: tmux not found" (user report, still present after the
  TERM fix)**: root cause was source *order*, not a missing tmux.
  `packages/sh/zshrc` sourced `zshrc-linux`/`zshrc-darwin` at the tail, *after*
  `source $ZSH/oh-my-zsh.sh`; the omz tmux plugin probes
  `(( $+commands[tmux] ))` the instant oh-my-zsh loads it, and brew's bin only
  enters PATH via `brew shellenv` inside zshrc-linux. A shell whose inherited
  PATH lacked linuxbrew printed "zsh tmux plugin: tmux not found" and skipped
  the autostart, so new windows never attached to tmux. Reproduced with
  `env -i PATH=/usr/bin:/bin zsh -ic` (error before the fix, `CMDTMUX=1`
  after). The platform sourcing now runs before oh-my-zsh; nothing between the
  old and new positions mutates PATH, and as a side effect brew is on PATH
  before `eval "$(direnv hook zsh)"`.
- **Verify**: no conflict markers anywhere; every `path:` in the three
  manifests resolves to a tracked file; every file in `git ls-tree -r ubuntu`
  has a counterpart in the result (the only absences are the four deliberate
  supersessions above); `./install` re-points `$HOME` at the new layout and
  exits 0 with "All links have been set up" for both manifests; an
  interactive zsh in a pty loads clean (`ROCM_VERSION=10.2.0`, `taillog`,
  `SSH_AUTH_SOCK=/run/user/1000/ssh-agent.socket`); a throwaway tmux server
  (`tmux -L fzfcheck -f ~/.tmux.conf`) loads with
  `@onedark_widgets "#(prefix_highlight)"` and zero battery keybindings;
  kitty 0.51 starts clean on the reverted config — an invalid
  `text_composition_strategy` value makes kitty traceback, the reverted config
  does not; an interactive zsh loads with atuin on PATH.

## 2026-12-11

### packages/sh: zsh-autocomplete installed and wired (test)

- **What.** `zsh-autocomplete` (marlonrichert) cloned into
  `~/.oh-my-zsh/custom/plugins/zsh-autocomplete` and added to the omz
  `plugins` list in `packages/sh/zshrc` (after `zsh-completions`). It is an
  omz plugin on purpose: its README wants it sourced early, before any
  `compdef`, and it runs `compinit` itself. fzf binds Tab after omz, so
  `fzf-completion` keeps Tab and the real-time menu coexists with it.
- **Verified.** `zsh -i` loads it clean: 59 `_autocomplete__*` functions
  registered, `.autocomplete__main` a function, no new startup errors, and
  startup time unchanged (~0.21 s). An `expect` PTY run typing `cd /us`
  draws the live menu (`Users/  usr/`).

### packages/toshllm: profile install fixed for app 0.89.0 (renamed defaults key)

- **What.** ToshLLM 0.89.0 stores its profile array under the defaults key
  `multiServerProfiles` and ignores the older `profiles` key, so
  `packages/toshllm/install-profile.sh` wrote a list the app never read (the
  domain held an empty array). The script now detects the key the installed
  app uses and writes that one, and it activates `qwen4` when it installs the
  whole directory - which its header always promised but the code never did.
  The two repo profiles were trimmed to the schema the app actually stores:
  the app re-serialises the array on launch, and that rewrite showed it drops
  `dynamicMoe`, `dynamicMoeEnabled`, `dynamicMoePolicy`,
  `dynamicMoEPrefetch` and `dynamicMoESlots` (`autoKVMode=dmoe` alone drives
  the panel switch).
- **Verified.** Install (app quit first) -> relaunch -> the app re-serialised
  the array with both profiles intact, `activeProfileName=qwen4`, and the
  app's copy has exactly the repo's keys and values. Plist backups in
  `~/.local/state/toshllm/`.
- **Still a manual step in the app.** The app keeps the live engine settings
  in memory and only persists `modelPath`, `ncmoe` and `engineKind`, so
  selecting the profile (Settings -> Profiles) and starting the engine is
  what puts the profile's `ctx`, `threads` and KV settings on the command
  line - the command line is built when the engine starts.

## 2026-12-10

### packages/omp: terminal.showImages override removed (images shown again)

- **What.** `terminal.showImages: false` (kept from the 2026-12-08 drift
  merge, when image output was muted for remote clients) is deleted; the
  `terminal:` block had no other key. omp renders images in the terminal
  again at the default.
- **Verified.** `omp config get terminal` parses with no override; the live
  `~/.omp/agent/config.yml` is the repo symlink, so both see it.

### packages/yabai: fork upgrade 7.3.7 → 7.11.0

- **What.** New binary at `/usr/local/bin/yabai` (tarball sha256
  `e08ca677…`, inner binary `d26608ff…` = GitHub's bare-asset digest);
  old binary backed up to `~/.local/state/yabai/yabai-v7.3.7.bak`.
  `/etc/sudoers.d/yabai` pin rewritten to the new digest (root step, user
  ran it); `Yabai.app` plist bumped to 7.11.0; agent symlink replaced and
  `launchctl bootout`+`bootstrap` re-run; `sudo -n yabai --load-sa` loads
  the 2.1.41 scripting addition into the running daemon.
- **Verified.** `yabai -v` = yabai-v7.11.0; daemon running from
  `/usr/local/bin/yabai`; `--load-sa` exit 0; `window_focused` signal test
  fires (`/tmp/sa_test.log`), so the SA is live.

### packages/tmux: master CHANGES review on 3.8a — config already complete

- **What.** Read `tmux/tmux` master CHANGES (3.8, 3.8a and the unreleased
  3.9-dev section) against `packages/tmux/tmux.conf`. Every 3.8/3.8a item
  that matters for agentic work is already in the config (scrollbars
  auto-hide, clear-on-attach off, refresh-toggle on R, utf8 feature,
  remain-on-exit, silence watchdog, shell-driven finisher, pane-border
  format). The 3.9-dev additions (Kitty-graphics images, OSC 133 copy-mode
  command output, regex incremental search, less-data redraws, side-status,
  mouse-pointer, ambiguous-width) need no config yet — they are behaviour
  or new options that only exist once 3.9 ships.
- **Verified.** Fresh test server loads the config with zero errors; the
  running server is 3.8a; OSC 133 events fire (`pane-command-finished`
  hook logged after `echo hi` in a pane).

## 2026-12-08

### packages/opencode/benchmarks: the local server's API key removed from the repo

- **What.** Five benchmark scripts hard-coded the local llama.cpp server's API
  key as the default of `LLAMACPP_API_KEY`. The key now comes from
  `$LLAMACPP_API_KEY`, else from `~/.config/toshllm/api-key` (the canonical
  location - the same one `bin/lazygit-ai` reads). The key protects a
  LAN-reachable server and this repository is public, so it does not belong
  in tracked files.
- **Still exposed in the history.** The literal is in commits `c74536c` and
  `fd6ed31`: anyone who already cloned the repository still has it. What
  actually closes the hole is rotating the key (write a new one to
  `~/.config/toshllm/api-key`, restart ToshLLM's engine, re-run
  `packages/omp/install-models.sh` so the rendered registry follows) and, if
  the history is public, purging it
  (`git filter-repo --replace-text <file-with-the-literal>==>***REMOVED***`
  plus a force-push) - or both.
- **Verified.** All five files compile; each still resolves the key (32
  chars) from the env var or the key file; the key no longer appears in any
  tracked file (`grep -rl` over the repo: 0 hits; the only leftover is the
  local, git-ignored `tags` ctags index).

### packages/omp: the local qwen4 as a selectable model ("sonic")

- **What.** `~/.omp/agent/models.yml` gains a `local` provider for the server
  ToshLLM runs (engine profile `qwen4`), with one model: id `sonic`, the
  `Qwen4-35B-A3B-Heretic-IQ4_XS`. `modelRoles.tiny` and `modelRoles.commit`
  in `packages/omp/agent/config.yml` point at `local/sonic`, and
  `task.agentModelOverrides.sonic` is back to `@tiny`, so the `sonic` agent
  runs on the current local model instead of the Qwen3.8-27B path that
  nothing serves any more, and `/models` lists the local model as a
  selectable entry.
- **How.** The registry is rendered by `packages/omp/install-models.sh` from
  the tracked template `packages/omp/agent/models.yml.template`; the script
  injects the server's API key from `~/.config/toshllm/api-key`, so the
  secret never enters the repo (the previous file is backed up to
  `~/.local/state/omp/`). The template keeps the old `llama-pi` provider.
- **Also fixed:** `~/.omp/agent/config.yml` had drifted from the repo copy -
  omp's UI writes *replace* the symlink (write-temp-then-rename), so the
  live file had become a regular file with the newer settings
  (`setupVersion: 3`, `default: minimax-code/MiniMax-M3.1-Flash`,
  `terminal.showImages: false`, `update.auto: false`) and `sonic: "@default"`.
  The repo copy now holds the merged truth and the live path is a symlink
  again (the old file is backed up to `~/.local/state/omp/`). The user's
  newer choices (`default`, `setupVersion`, the display settings) are kept;
  only the stale model paths and the `sonic` override changed.
- **Verified.** `omp models local` lists `sonic` (131k ctx, 33k max-out,
  images yes); `omp --model local/sonic --print "reply with exactly: OK"`
  answers `OK`; `omp config get modelRoles` shows `tiny`/`commit` =
  `local/sonic`; and a print-mode run that delegates to the `sonic` agent
  records `"resolvedModel":"local/sonic"` in its session file (the main
  model stays `minimax-code/MiniMax-M3.1-Flash`).
- **Traps.** The provider only answers while ToshLLM's engine runs (the app
  owns the process). `omp --model @tiny` does *not* resolve a role - the
  `@role` form only works inside an agent's front matter - and a delegation
  that "works" proves nothing: the first test passed while the agent was
  still running on the cloud default. Always read `resolvedModel` from the
  session file to see which model a subagent really used.

### packages/toshllm: Dynamic MoE for the Qwen4 engine (+ a 256k profile)

- **What.** The `qwen4` profile's `extraArgs` now end with `--dynamic-moe on
  --load-mode none`, a second profile `qwen4-256k` (same flags,
  `ctx 262144`) sits next to it, and `install-profile.sh` now installs
  **every** profile in `packages/toshllm/profiles/` (activating `qwen4`).
- **Why.** The engine is a 35B MoE on a 16 GB AMD card: 30.9 GB of weights,
  of which 17.6 GB are routed experts and 12.2 GB embeddings (12 GB of it a
  single sparse `per_layer_token_embd` tensor pinned to the CPU). Keeping
  *every* expert in RAM with a hot slice in VRAM is what llama.cpp's Dynamic
  MoE does - this build ships it as `--dynamic-moe on` ("plan MoE memory with
  Dynamic MoE: the planner picks expert residency in VRAM and RAM, or a safe
  fallback, and refuses to load when nothing fits"). The app exposes the same
  switch as its own "Tosh MoE: dynamic" mode; the flag in `extraArgs` is
  emitted after the app's own flags, so it is the one in force.
- **Measured** (llama-server b13071, this machine, the profile's exact flags,
  the shipped template, temp 0.2, median of 3x256-token generations):

  | | baseline (`--n-cpu-moe 24`) | `--dynamic-moe on` |
  |---|---|---|
  | decode | 29.0 tok/s | **42.8 tok/s** (+48%) |
  | prefill, 10.3k-token prompt | 27.5 tok/s | **70.2 tok/s** |
  | prefill, 27k-token prompt | 39.1 tok/s | **49.7 tok/s** |
  | 13-task suite (temp 0) | 13/13 in 42.3 s | 13/13 in **26.7 s** |

  Verified end to end with the app's own command line (its global
  `extraArgs` plus the profile's, ToshLLM 0.89.0): `Tosh Dynamic MoE:
  mode=PLAN_FULL_HOST_DMOE reason=FULL_HOST_SAFE rss=29.5GiB vram=12.7GiB
  warm=0.0GiB hot=6.1GiB coverage=1.37 GOOD ctx=131072`, decode 41.1 tok/s,
  the 13-task suite 13/13 in 21-26 s (two of three runs; the third lost
  `patch-apply`, whose strict grader wants the file content *and nothing
  else* - the model added one line of commentary, the content itself was
  right), tool calls well-formed, and the rendered prompt starts at the first
  user turn (the shipped template, no reasoning-effort notice).

  The planner's own line explains it:
  `Tosh Dynamic MoE: mode=PLAN_FULL_HOST_DMOE reason=FULL_HOST_SAFE
  rss=29.5GiB vram=12.8GiB warm=0.0GiB hot=6.2GiB coverage=1.38 GOOD` - every
  expert is in RAM, a 6.2 GiB hot slice is cached in VRAM, and that slice
  covers 1.38x the 8 experts a token activates.
- **Context is nearly free now.** With the same flags the window can be
  doubled at no cost: `ctx 262144` decodes at 43.7 tok/s (hot 4.7 GiB,
  coverage 1.29 GOOD), while `ctx 524288` decodes at 40.8 tok/s and the
  planner has to **drop the MTP head**
  (`warnings=COVERAGE_CONSTRAINED,MTP_HEAD_DROPPED`). Hence the `qwen4-256k`
  profile and no 512k one.
- **Also measured / rejected.**
  - `--load-mode none`: with the CPU tensor override llama.cpp itself warns
    "tensor overrides to CPU are used with mmap enabled - consider using
    --load-mode none for better performance"; measured 44.7 vs 42.8 tok/s.
    Kept - it takes the mmap page-fault path out of the 12 GB CPU table.
  - `--no-mmproj-offload` **breaks** the dynamic planner: "TOSH_AUTO found no
    configuration that fits (NO_SAFE_FALLBACK), the model is not loaded".
    Not used.
  - `--lazy-mode on`: 28.4 tok/s vs 24.6 baseline, but the mmap+override
    warning stays. Not used.
  - `--n-cpu-moe 24` is now advisory - with `--dynamic-moe on` the planner
    decides the residency.
- **Traps.**
  - `--dynamic-moe` is *not* llama.cpp's `--fit` planner: with `-ngl 99`
    (which the app always passes) the fit planner aborts ("not fitting params
    to free device memory: n_gpu_layers already set by user to 99, abort"),
    but the Dynamic MoE planner still runs and is what does the work.
  - Dynamic MoE eats host RAM for the expert residency and the planner may
    **reduce the RAM prompt cache** (`warnings=PROMPT_CACHE_REDUCED`). The
    cache still works: replaying the same 10k-token prompt prefills 4 tokens
    on the second try.
  - The reference config that came with the request
    (`--ple Qwen4-35B-A3B-ngram-BF16.gguf --mmproj mmproj-F16.gguf
    --no-mmproj-offload --load-mode mmap --lazy-mode on --cache-ram 0
    -ngl 99 --n-cpu-moe 40 -c 1048576 -fa on --jinja -np 1
    --cache-type-k q4_0 --cache-type-v q4_0 -b 2048 -ub 64 --temp 1.0
    --top-p 0.95 --top-k 20 --min-p 0.0 --presence-penalty 0.0
    --repeat-penalty 1.0 --reasoning on`) is written for the upstream layout
    where the n-gram table is a separate file. In this llama.cpp `--ple` is
    an alias for `--shard` (extra shards of the model) and our GGUF carries
    that table inside, pinned to the CPU with `-ot
    per_layer_token_embd=CPU` - the same effect, no extra file. Its
    `--cache-ram 0` would disable the RAM prompt cache (the profile uses
    8192 MiB because an agent resends the same prefix every turn), its
    `-ub 64` would cripple prefill (the profile uses 1024) and its
    `--temp 1.0 --reasoning on` is chat tuning, not agentic coding.
  - The app's engine panel shows the app's **own** memory-mode switch
    (`autoKVMode` / `dynamicMoe` in the profile) and never the flags it
    ends up passing: with `--dynamic-moe on` only in the profile's
    `extraArgs`, the engine really runs the planner (its log says
    `Tosh Dynamic MoE: mode=PLAN_FULL_HOST_DMOE reason=FULL_HOST_SAFE ...`)
    while the panel still reads "off". Fixed by setting the profile's own
    fields (`autoKVMode=dmoe`, `dynamicMoe`/`dynamicMoEEnabled=true`), so
    the app emits the flag itself and the panel matches the engine. The
    app's memory-mode tokens are `auto` / `full` / `dmoe` / `legacy` (read
    off the binary next to the labels "Auto decides on its own. Full GPU
    loads everything on the GPU even with little headroom (for testing).
    Dynamic MoE forces it on MoE models. Legacy offload uses the manual
    ncmoe setting below."), and llama.cpp rejects a bare `--dynamic-moe`
    (it would eat the next token as its value), so the app always passes an
    explicit `on`/`off`.

### packages/toshllm: Qwen4 chat template (`packages/toshllm/templates/qwen4.jinja`)

- **What.** A chat template for llama.cpp derived from the one embedded in the
  GGUF of `Qwen4-35B-A3B-Heretic-IQ4_XS` (`tokenizer.chat_template`,
  11 670 bytes) - the only official template for this arch; the upstream repo
  `Qwen/Qwen4-35B-A3B` ships none. Four changes over the vendor template
  (the file's own header lists them):
  1. the "Reasoning effort is set to `<level>`." system notice is **not**
     emitted - llama.cpp always injects it through the template's
     reasoning-effort branch, and the model then answers in a chatty,
     markdown-flavoured way;
  2. the empty think block is closed as `<think>\n\n</think>\n\n` instead of
     the vendor's compact `<think></think>` - the shape this model was tuned
     with on this machine;
  3. tool calls whose arguments arrive as a JSON *string* render in the JSON
     form instead of raising (defensive: llama.cpp's `/v1/chat/completions`
     normalises OpenAI-style string arguments into objects before rendering,
     so the path is normally not reached);
  4. **conflicting thinking settings resolve instead of raising.** The vendor
     template raises "Conflicting thinking settings: enable_thinking=false
     with reasoning_effort=low", which llama.cpp turns into an HTTP 500. It
     fires on *every* request that carries a `reasoning_effort` while the
     server itself runs with `--reasoning off` (llama.cpp then passes
     `enable_thinking=false`) - i.e. exactly what a client that sets a
     thinking level does (omp sends one per request). Here `enable_thinking`
     wins: thinking off stays off, thinking on stays on. The "unexpected
     value" checks still raise, but llama.cpp answers those with a 400
     before the template runs.
  The `qwen4` profile pins it with `--chat-template-file
  /Users/carakan/.dotfiles/packages/toshllm/templates/qwen4.jinja`.
- **Verified** (live engine, the profile's own flags, `--reasoning off`):
  `enable_thinking=false` + `reasoning_effort=low` → 500 before the fix,
  **200** after; `reasoning_effort=low` alone → 500 before, **200** after;
  `enable_thinking=false` alone, nothing set, and `enable_thinking=true`
  → 200 and unchanged (the last one still thinks). The plain render is
  byte-identical to the pre-fix output (`<|im_start|>assistant\n<think>\n\n
 </think>\n\n`), so the tuned prompt - and the 13/13 score - is untouched.
  The template is read when the engine starts, so the change needs an engine
  restart.
- **Why.** The profile used to pin the hand-written
  `~/.config/llama-cpp/qwen38.jinja` - a **qwen3.8**-family template - onto a
  Qwen4 model. It worked, but it is the wrong family and a third artefact to
  maintain by hand. The new file is the vendor's own template minus the two
  things that measurably hurt.
- **Measured** (llama-server b13071, this machine; 13-task strict-format suite
  at temp 0, plus a 5-task hard set over real repo context):

  | template | suite | hard set |
  |---|---|---|
  | vendor (embedded in the GGUF) | 11/13 | 4/5 |
  | `qwen4.jinja` as shipped | **13/13** | 3/5 |
  | hand-written `qwen38.jinja` | 13/13 | 3/5 |

  The vendor row was measured on the app's own engine (MTP on, so its temp-0
  output is nondeterministic - it scored 13/13 in three repeats at temp 0.2).
  The three variants were then re-measured on one control server (128k
  window, MTP off, experts on the CPU, temp 0) where only the template
  differed:

  | template (control server) | suite | hard set |
  |---|---|---|
  | hand-written `qwen38.jinja` | 13/13 (66.0 s) | 3/5 |
  | `qwen4.jinja` without change 2 | 11/13 (80.3 s) | 4/5 |
  | `qwen4.jinja` as shipped | **13/13 (55.9 s)** | 3/5 |

  The vendor's compact think block costs two tasks (`py-ini`,
  `commit-message`); the shipped file and the hand-written one both score
  13/13. The one hard task that flips is `h2-value-lookup`: the model answers
  with the value *and* an explanation where the grader wants the bare value -
  a formatting border case, not a reasoning failure. `h1-count-in-file`
  (exact occurrence counting over 46 k of repo context) fails with every
  template; `h3`/`h4`/`h5` pass with every template.
- **How it was built.** The vendor template was extracted from the GGUF's
  metadata and patched line by line, so the tool-result ordering by
  `tool_call_id`, the reasoning preservation, the vision placeholders, the
  generation masks and the vendor's tool-call syntax stay the vendor's. The
  file is the artefact; its header documents every change.
- **Traps.**
  - A per-request `chat_template` is **ignored** by this llama.cpp build, so
    templates can only be A/B'd by restarting the server with
    `--chat-template-file`.
  - llama.cpp's reasoning-effort branch is always taken, so the notice
    appears unless the template itself drops it.
  - The app's **global** `extraArgs` also pin a template
    (`~/.config/llama-cpp/qwen38.jinja`); the profile's `extraArgs` are
    emitted later in the command line and the last occurrence of a string
    flag wins, so the profile's path is the one in force.
  - The app caches its defaults in memory and writes them back on quit:
    install a profile **after** quitting the app, then relaunch it, or the
    app clobbers the edit.

### packages/toshllm: engine profile "qwen4" for the local Qwen4-35B-A3B server

- **What.** A ToshLLM engine profile named `qwen4`
  (`packages/toshllm/profiles/qwen4.json`) plus an idempotent installer
  (`packages/toshllm/install-profile.sh`) that writes it into the app's
  defaults domain `dev.engel.toshllm` (key `profiles`: a JSON array of
  profiles, each entry holding the knobs the app turns into llama-server
  flags). The installer replaces a profile of the same **name** in place and
  keeps its `id` (the app identifies profiles by id), backs the plist up to
  `~/.local/state/toshllm/` before every write, and can set
  `activeProfileName` with `--activate`.
- **Why.** The live engine served Qwen4-35B-A3B-Heretic-IQ4_XS at 22-25 tok/s
  decode and ~330 tok/s prefill. Measured on that server: a 13-task
  deterministic suite scored 13/13 at temp 0 and 13/13 in three repeats at the
  server's default temp 0.2; a hard set over real repo context scored 4/5
  (only exact occurrence-counting failed: 193/196 vs 201); tool calls came out
  well-formed; prompt injection arriving in the *user* turn was obeyed. The
  profile puts the MoE experts on the GPU where they fit and re-enables the
  caches that were switched off.
- **Where.** `packages/toshllm/profiles/qwen4.json`,
  `packages/toshllm/install-profile.sh`,
  `~/Library/Preferences/dev.engel.toshllm.plist` (key `profiles`).
- **Learned.**
  - The model is `qwen4exp`: 41 layers (40 + one MTP head), 256 experts with
    8 active, hybrid SSM/full attention (full attention every 4th layer),
    native 1M context, and a KV cost of only ~5.4 KB/token (64k ctx ≈ 350 MB),
    so context is nearly free on this architecture.
  - 30.9 GB of weights: **17.6 GB routed experts** + **12.2 GB embeddings**,
    and **12.0 GB of the latter is a single tensor** -
    `per_layer_token_embd.weight` (160 003 584 × 128, Q4_0), a *sparse*
    per-layer lookup for the PLE n-gram head. It was squatting in the 16 GB of
    VRAM (RX 6800 XT), which is why `--n-cpu-moe 40` was needed at all and
    decode sat at 22 tok/s. The profile pins it to CPU with
    `--override-tensor per_layer_token_embd=CPU` (the value `CPU` is valid: a
    bad one makes llama-server exit with "unknown buffer type") and gives the
    freed VRAM back to the experts with `ncmoe 24` + `--moe-cache-mib 2048`.
  - `-ngl 99` **disables llama.cpp's memory planner**; the server log says
    "not fitting params to free device memory: n_gpu_layers already set by
    user to 99, abort". The app always passes `-ngl <int>`, so the intent has
    to be expressed through `ncmoe` instead.
  - `--cache-ram 0` **disables** the RAM prompt cache and with it the idle-slot
    cache ("init: --cache-idle-slots requires --cache-ram, disabling"). The
    profile restores the default 8192 MiB and adds `--cache-reuse 256`, which
    matters because an agent resends the same prefix every turn.
  - MTP self-speculation already worked (2669 tokens drafted, 1282 accepted =
    48%, but acceptance collapses after position 1: 92/60/25/12%), so the
    profile switches the draft sampling to `greedy`, which the target verifies
    exactly. `extraArgs` is emitted **after** the app's own flags, so a flag
    repeated there wins (that is also how the duplicated
    `--spec-draft-n-max`/`--image-max-tokens` in the old command resolved).
  - `-t 6` on a 10-physical-core machine left a third of the CPU idle on the
    expert path → `threads 10`.
  - **Context.** The profile now asks for `ctx 131072` (it used to pin 65536
    while the app's global default was already 131072). The GGUF declares a
    native 1M context and this hybrid architecture costs only ~5.4 KB/token of
    KV, so a 128k window is ~700 MB - cheap next to the 16 GB of VRAM the
    experts use. llama.cpp takes the size from the profile's `ctx` field
    (`-c`), and `parallelSlots 1` gives the whole window to the single slot.
  - The app's global `extraArgs` - and every hand-made profile - pinned
    `--chat-template-file ~/.config/llama-cpp/qwen38.jinja`, a hand-written
    **qwen3.8** template ("qwen3.8-safe-v2"), onto a **Qwen4** model whose
    GGUF embeds the vendor's own Qwen4 template (`tokenizer.chat_template`,
    11 670 bytes). **Removing that override changes the model's behaviour.**
    llama.cpp renders the embedded template with an extra system message
    ("Reasoning effort is set to off.", from the template's reasoning-effort
    branch) that the hand-written template does not produce, and the model
    then answers in a chatty, markdown-flavoured way. Measured on the same
    server (128k ctx, MTP off, only the template differing):
    `diff-line-count` and `commit-message` pass 3/3 and 2/2 with the
    hand-written template and fail **every** time with the embedded one. The
    rendered prompt is the whole difference - hand-written
    `user\nHELLO\nassistant\n<think>\n\n</think>\n\n` vs embedded
    `system\nReasoning effort is set to off.\nuser\nHELLO\nassistant\n<think></think>`.
    **Superseded 2026-12-08:** the profile now pins the vendor's own Qwen4
    template, patched (see the entry above) - same behaviour as the
    hand-written one (13/13 on the strict suite) without a foreign-family
    template in the loop.
  - A per-request `chat_template` is **ignored** by this llama.cpp build
    (1.1.1-dev, b13071): posting one to `/v1/chat/completions` or
    `/apply-template` changes nothing, so an A/B done that way proves
    nothing. Templates can only be compared by starting the server with
    `--chat-template-file`.
  - MTP self-speculation makes the engine **nondeterministic at temp 0**:
    five identical requests produced three different `commit-message` answers
    (draft acceptance varies between 0.12 and 0.55). With MTP off the same
    request is bit-identical every time. Task scores therefore fluctuate from
    run to run - one low pass is not a regression.
  - `--cache-reuse` is a no-op on a multimodal server ("cache_reuse is not
    supported by multimodal, it will be disabled"), so it was dropped from the
    profile; `--cache-prompt` (the RAM prompt cache) is the flag that matters.
  - The app reads its defaults at launch: **restart ToshLLM and restart the
    engine** (the command line is built when the engine starts) for a profile
    to take effect.
- **Verified.** After the app + engine restart the profile was live: the running
  command carried `-c 131072` (`n_ctx_slot = 131072`), `--n-cpu-moe 24 -t 10
  --cache-ram 8192 --cache-prompt --override-tensor per_layer_token_embd=CPU
  --moe-cache-mib 2048 -b 4096 --spec-draft-sampling greedy` (the app's own
  `--spec-draft-sampling probabilistic` came first and the profile's `greedy`
  won, because `extraArgs` is emitted last).

  Speed at 128k, against the 64k baseline:

  | measure | 64k | 128k |
  |---|---|---|
  | decode | 29.5 tok/s | **32.0 tok/s** |
  | prefill @ 8.7k ctx | 491 tok/s | 481 tok/s |
  | prefill @ 30k ctx | 377 tok/s | 372 tok/s |
  | prefill @ 123k tokens | n/a | **273 tok/s** (452 s for the whole prompt) |
  | 13-task suite, temp 0 | 13/13 in 35.7 s | 11/13 in 26.5 s |
  | 13-task suite, temp 0.2 x3 | 13/13, 12/13, 13/13 | 11/13, 11/13, 12/13 |

  The suite drop is **not** the context size. Isolation matrix, same model,
  same server binary, only the listed variable changed (the control instances
  ran the experts on the CPU because a second copy does not fit in the VRAM
  the live engine holds):

  | engine | diff-line-count | commit-message | h2-value-lookup |
  |---|---|---|---|
  | 64k + `qwen38.jinja`, MTP off | **3/3 PASS** | **3/3 PASS** | 0/3 FAIL |
  | 128k + `qwen38.jinja`, MTP off | **2/2 PASS** | **2/2 PASS** | 0/2 FAIL |
  | 128k + embedded template, MTP off | 0/3 FAIL | 0/3 FAIL | 0/3 FAIL |
  | 128k + embedded template, MTP on (the engine that scored 11/13) | 0/5 FAIL | 0/5 FAIL | 0/5 FAIL |

  128k and 64k behave identically; the embedded template is what breaks the
  two strict tasks (the model answers "1 + an explanation" and wraps commit
  messages in ``` fences, and the graders are strict). `h2-value-lookup` is
  borderline either way - it passes only when the model answers the bare
  value, which MTP's run-to-run nondeterminism decides.

  The 123k-token prefill proves the 128k window is real and usable: 452 s
  for 123 172 tokens at 273 tok/s, no allocation error, KV ~700 MB.

## 2026-12-05

### packages/macos/macos.sh: Tahoe (26.x) sync, dead keys removed

- **Method.** Every `defaults write` in the script (207 lines, 191 unique
  domain/key pairs, 181 distinct keys) was checked against the running system
  by scanning the whole filesystem (`/System/Library`, `/System/Applications`,
  `/Applications`, `/usr/libexec`, `/usr/sbin`) **and** the dyld shared cache
  (`/System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld/dyld_shared_cache_x86_64h*`)
  for the literal key string. On modern macOS the on-disk app binaries are
  stubs — the real code is in the shared cache — so `strings` on an app bundle
  proves nothing either way; the cache is what counts. Two traps in that
  method, both hit here: `grep -o` with an alternation reports the *shortest*
  alternative at a position, so `autohide` shadowed `autohide-delay` and
  `autohide-time-modifier` and produced false "dead" verdicts (11 keys were
  re-verified one at a time, 9 of them alive); and a key can be built at
  runtime, so a missing literal is not proof for composed keys
  (`NSStatusItem Visible Sound` is `"NSStatusItem Visible " + module` — macOS
  writes it, value 18, and no binary contains the full string).
- **Removed — no reader anywhere in macOS 26.7.3** (19 keys):
  `dashboard-in-overlay` (Dashboard was removed in Catalina);
  `expose-animation-duration`, `expose-group-by-app`, `mru-spaces` — the Dock
  still reports those settings as telemetry
  (`com.apple.dock.missioncontrol.preferences` with `auto_rearrange_spaces` /
  `group_windows_by_application`), but no defaults key that drives them was
  found, so they have to be set in System Settings → Desktop & Dock →
  Mission Control; `OpenWindowForNewRemovableDisk`; `DSDontWriteUSBStores`;
  `DUDebugMenuEnabled`, `advanced-image-options` (Disk Utility's debug menu is
  gone); `DebugSnapshotsUpdatePolicy`, `ProxiesInBookmarksBar`,
  `InstallExtensionUpdatesAutomatically`, `SendDoNotTrackHTTPHeader` (Safari);
  `DisableReplyAnimations`, `DisableSendAnimations`,
  `AddressesIncludeNameOnPasteboard` (Mail); `Apple Bitpool Min (editable)`
  (the A2DP bitpool tweak — the Bluetooth audio stack was rewritten);
  `Quit When Finished` (printing); `MGPlayMovieOnOpen` (QuickTime);
  `UserHasDeclinedEnable` (Siri).
- **Kept after re-verification** (they looked dead and are not):
  `autohide-delay`, `autohide-time-modifier` (Dock), `askForPasswordDelay`
  (loginwindow), `NewWindowTargetPath` (Finder), `PlainTextEncodingForWrite`
  (TextEdit), `skip-verify-locked`, `skip-verify-remote` (diskimages),
  `AutoUpdateRestartRequired`, `WebKitDeveloperExtrasEnabledPreferenceKey`, and
  the three commented Sequoia tiling keys (`EnableTilingByEdgeDrag`,
  `EnableTopTilingByEdgeDrag`, `EnableTilingOptionAccelerator` — all present in
  the shared cache on Tahoe). `NSNavPanelExpandedStateForSaveMode2` and
  `PMPrintingExpandedStateForPrint2` have no literal string in AppKit; they are
  the modern names every current config writes, so they stay (inert at worst).
- **Removed — app/verb no longer exists:** the `osascript` that quit
  "System Preferences" (replaced by System Settings in Ventura; the bundle id
  `com.apple.systempreferences` is unchanged, so the `NSQuitAlwaysKeepsWindows`
  write stays), and `systemsetup -setcomputersleep Off`, which duplicated the
  two `pmset` sleep lines and would have overridden the battery value.
- **Added** (all verified live in the plist, types checked with
  `defaults read-type`): Safari `AutoFillFromiCloudKeychain -bool false` — it
  was ON, and the four legacy AutoFill keys do not cover iCloud Keychain — plus
  the six WebKit Java / plugin / JS-window keys, which are current on Tahoe
  and already false here. Commented alternatives were added for the menu-bar
  modules macOS 26 maintains (FocusModes, WiFi, Bluetooth, BentoBox,
  AudioVideoModule, VoiceControl), and the WindowManager section now lists the
  keys Tahoe maintains but the script deliberately leaves alone
  (`AppWindowGroupingBehavior`, `AutoHide`, `HideDesktop`,
  `StageManagerHideWidgets`, `StandardHideWidgets`) — window management on this
  machine is yabai's job.
- **Header/gate** now targets macOS 26 (Tahoe) and warns on anything else.
- **Not verified:** what replaced the 19 removed keys, if anything. The two
  Mission Control settings are the real loss — they must be set in System
  Settings.

### packages/git/gitconfig: delta's TUI enabled

- **What.** delta 0.23.0 ships `delta --tui` — an interactive git client
  (gitu, forked by dandavison) that renders every diff with delta. The
  config now pages those commands into it:

  ```gitconfig
  [pager]
      diff = delta --tui
      show = delta --tui
      log = delta --tui
  [sequence]
      editor = delta --tui sequence-editor
  ```

  so `git diff`, `git show`, `git log` and `git rebase -i` are interactive
  (`s` stages, `tab` folds, `right` opens a commit, `?` lists the keys).
  The TUI's own settings live in `[delta]`: `commit-regex` — which must
  match the first line of the new `[pretty] commit-format`, or the log
  cannot be split into per-commit cursor stops — plus `log-args`,
  `show-args` (the git log / git show the TUI runs itself), `start-folded`
  and an `ignore-whitespace` view. The named formats are the ones from
  delta's manual (`manual/src/tui.md`), so the TUI's log shows
  `▸ <sha> <author> <when>` with a stat per commit.
- **Why the alias changed.** `alias.hist` used a `--pretty=format:` of its
  own; in the TUI that output matches no `commit-regex`, so the whole log
  would be one cursor stop. It now uses `--pretty=commit-format` (delta's
  manual suggests the same for a shell alias), which also drops `--graph`:
  the TUI draws its own log.
- **Traps, all hit while writing this.**
  - The TUI's settings moved: a `[delta-tui]` section in git config is now
    a hard error and the TUI refuses to start. They belong in `[delta]` (or
    in a `[delta "feature"]` section); `delta --tui --migrate-old-config`
    converts an old config.
  - Anything set in `[delta]` wins over every feature, so `file-style` or
    `commit-decoration-style` there would override the `lazygit-carakan`
    theme. The theme keeps every style.
  - `file-style = diffstat` (the "head each file with its stat row" trick)
    is a TUI-only keyword — plain delta ignores it — and putting it in the
    theme would change lazygit's diff pane, so it is set nowhere. The stat
    rows come from `--stat` in `log-args` instead.
  - delta does **not** honour `GIT_CONFIG_GLOBAL`: a config written to a
    temp file is invisible to it, so "test with a temporary config" is
    silently useless. Test against the real config.
- **Verified.** `git config --list` shows the new keys; `delta --show-config`
  parses the file with no unknown-option error; `delta tui --show-config`
  reports `start-folded = true`, the three `log-args`, `show-args` and the
  view. In a pty: `git log` and `git diff` open the TUI, `git hist` renders
  `▸ 6445af8 Carlos Ramos 13 days ago` with per-file stat rows, and
  `delta --tui sequence-editor` opens the todo view.

### packages/git/gitconfig: the delta layout cookbook

- **What.** `[delta]` in the gitconfig now ends with a commented catalogue of
  every delta option that changes how a diff is laid out — 53 lines, one
  alternative value each, grouped as shape / file header / hunk header /
  line styles / commit header / colours / extras / grep and blame. They are
  comments, so nothing is active until a line is uncommented: the point is to
  A/B them by hand, one at a time.
- **All on the custom theme.** The catalogue never replaces the theme: the
  `lazygit-carakan` feature stays in force, and an uncommented line in
  `[delta]` overrides just that one key of the theme, because a setting in
  `[delta]` wins over every feature. The theme file itself is untouched, so
  lazygit's rendering is unaffected by anything tried here.
- **Values are checked, not guessed.** Every option name and every example
  value was validated against the installed delta 0.23.0
  (`delta --show-config` for the name list, then one `delta <option> --show-config`
  per example). Four of the first drafts were wrong and are corrected in the
  file: `line-fill-method` takes `spaces`/`ansi` (not `tabs`), `relative-paths`
  is a flag with no value, `true-color` takes `auto|always|never` (not a
  boolean), and `on` is not a style attribute (`bold black green`, not
  `bold black on green`).
- **Not included on purpose:** `commit-decoration-style` and the file-header
  styles from the pasted example — they belong to the theme, and setting them
  in `[delta]` would silently override it.

---

## 2026-12-04

### zsh autosuggestions: deja cannot run on macOS 26 — back to zsh-autosuggestions

- **Symptom.** No ghost text while typing, silently — and Tab completion
  (`fzf-completion`) kept working, which is why it read as "completion is
  broken" for so long.
- **Cause.** The autosuggestion engine was deja, and its binary cannot be
  loaded by dyld on macOS 26.7.3: `dyld: __DATA_CONST segment missing
  SG_READ_ONLY flag in /usr/local/Cellar/deja/0.4.2/bin/deja`, exit 134 on
  every invocation (`--version`, `init`, `status`). The segment really lacks
  the flag (`otool -l` → `flags 0x0`), the binary is unsigned, and ad-hoc
  signing a copy does not help. So `deja init zsh` never bootstraps, the
  daemon never starts, `~/.local/share/deja/sock` never appears, and the
  cached `~/.local/share/deja/init.zsh` (7 Sep) degrades to a silent no-op —
  no error on stderr, just no suggestions.
- **No upgrade path.** v0.4.2 is the newest release upstream has
  (`geo-fer/deja`, published 2026-09-07, repo last pushed 2026-10-26), the
  tap's formula ships exactly that prebuilt binary, and Homebrew 7.0.17
  refuses to load the tap (`Refusing to load formula geo-fer/deja/deja from
  untrusted tap`), so `brew upgrade` cannot even see it. deja is not in the
  Brewfile; the keg stays installed and unused.
- **Fix.** `packages/sh/zshrc` now sources
  `~/.oh-my-zsh/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh`
  **after** zsh-patina, in the block deja used to occupy — same load-order
  reason as before (patina's repaint wipes the ghost text when patina is
  loaded last), re-verified with zsh-autosuggestions on 2026-12-04. The
  `ZSH_AUTOSUGGEST_*` exports at the top of the file (highlight
  `fg=#8e8a70,bold,italic`, strategy `match_prev_cmd history completion`,
  `USE_ASYNC`) were already there and drive it; nothing rebinds Tab, so it
  stays on `fzf-completion`. The `DEJA_*` exports are gone.
- **Verification.** In a real pty running the full config: typing `git check`
  draws the `checkout` ghost with no dyld or stderr noise, and `git ch` + Tab
  still completes. Before the change the same test drew no ghost at all, and
  `deja --version`/`deja init zsh`/`deja status` all exited 134.

### fzf: the checker's 7 false failures, and the 0.75.0 audit

- **Symptom.** `packages/fzf/check-fzf.sh` failed with 7 problems — four
  actions and three events "not supported by fzf 0.75.0" — on a config that
  works.
- **Cause.** The action/event probes started fzf *interactively with no tty*
  (`printf '' | fzf --bind ...`) and used the exit status as the verdict. fzf
  exits 2 when it has no terminal to draw on, so every bind looked rejected,
  including ones fzf accepts. In filter mode fzf never opens the UI and needs
  no tty: a bind it accepts exits 1 (the bogus query matches nothing), one it
  rejects exits 2 with `unknown action: ...` / `unsupported key: ...` on
  stderr (an event sits in the key position, hence "unsupported key").
- **Fix.** The probes now run in `--filter` mode and decide from rc 2 *or* a
  rejection word on stderr, and they drop every inherited `FZF_*` option
  variable so the verdict cannot depend on the shell that ran the script (the
  per-set parse probe drops the other `FZF_*` variables for the same reason).
  Two **negative controls** were added: fzf must reject a deliberately bogus
  action and a deliberately bogus event. If it does not, the script fails with
  "probe control … cannot be trusted" instead of printing "available" for
  everything — an fzf that silently ignored binds would otherwise turn the
  whole check into a lie.
- **Verified.** Real run from a zsh with every `FZF_*` variable set:
  `OK: fzf 0.75.0 accepts every option this repo's config uses`, exit 0, both
  controls reporting a rejection, 4 actions + 3 events available, POSIX
  portability unchanged. Mutation test on a copy of the config (invalid
  border style, `--border` + `--popup`, unknown action in a bind) reports
  failures; blind-probe test with a fake `fzf` that ignores binds makes both
  controls fail loudly.
- **Trap recorded.** fzf stops at the *first* parse error in a set, so a set
  with two problems reports one — fix and re-run.
- **0.75.0 audit.** fzf 0.75.0 (2026-11-07) is the newest release *and* the
  installed one, so there was nothing to upgrade. The config already uses
  what 0.75.0 added that applies to it: the
  `{change,transform,bg-transform}-info-command` actions, wired as the
  opt-in `alt-i` / `alt-u` toggles. The `nth`-family semantic changes do not
  apply — no `nth` action is used. The header comment claimed the floor also
  rested on `--id-nth`, `every(N)/FZF_IDLE_TIME` and the 0.74 floating pane;
  none of those is used (the floating pane is deliberately excluded because
  of the `--border` + `--popup` rule), so the comment now lists only what the
  file actually uses and names `change-info-command` (0.75.0) as what sets
  the floor. `packages/fzf/check-fzf.sh` carries the same correction.

---

## 2026-11-29

### yabai 7.3.6 → 7.3.7

- **Why.** The fork's newest release fixes a layout gap: when an app hides a
  window instead of closing it (`orderOut:` — Slack, Signal and other Electron
  apps when you close the window without quitting), yabai kept the window in
  the tiling tree, so the layout kept a hole. 7.3.7 untiles ordered-out
  windows on the WindowServer visibility-off notification and re-tiles them
  when they come back.
- **Install (verified, no guesses).** The release tarball
  `yabai-v7.3.7.tar.gz` matched the published `.sha256`
  (`d86ef0e2…c599f`) *and* the digest GitHub's API reports for the same
  asset; the extracted `archive/bin/yabai` matched the API digest of the
  bare `yabai` asset (`b8f59d2c…e9c321`), which is also the digest the
  sudoers rule has to pin. Old binary backed up to
  `~/.local/state/yabai/yabai-v7.3.6.bak` (chain: 7.3.1, 7.3.3, 7.3.5,
  7.3.6), new one installed with `install -m 755`.
- **The root step.** `/etc/sudoers.d/yabai` pins the sha256 of
  `/usr/local/bin/yabai`, so `yabairc`'s `sudo yabai --load-sa` fails after
  the swap until the rule is re-pinned — and without the scripting addition
  the window manager is deaf (no window events, no borders, no opacity, no
  shadows, no mouse handling). The rule was re-pinned to the new digest
  *before* the daemon was restarted; `sudo -n /usr/local/bin/yabai --load-sa`
  then ran without a password, which is the proof that the pinned digest
  matches the installed binary. (The password itself is the user's; the
  update script pinned both digests during the swap and rewrote the rule to
  the 7.3.7 digest alone afterwards.)
- **Restart.** `launchctl kickstart -k gui/501/com.asmvik.yabai`.
  `yabairc` ran again ("yabai configuration loaded.."), the rules were
  re-added (21, no duplicates), the `border_*` signals were re-armed, and
  the borders daemon came back with the same arguments
  (`borders width=3.0 hidpi=off …`).
- **State after the upgrade.** `yabai --version` → `yabai-v7.3.7`;
  `yabai -m query --windows` → 35 windows, 8 spaces; the SA socket is still
  held by the Dock (`lsof -U | grep yabai-sa`); `yabai.err.log` gained no
  new lines (its last entries are from 28 Nov).
- **Docs fixed while here.** `README.md` still said **v7.3.1** with a stale
  digest, pointed at `config/yabai/` (the real path is `packages/yabai/`),
  and gave upgrade steps that skip the sudoers re-pin — following them
  would have killed the scripting addition. It now points at `AGENTS.md` §4.
  `AGENTS.md` §4 (version, digest, payload note), the app bundle's
  `Info.plist` (7.3.7) and the agent plist's comment were updated too.

### delta 0.23.0 — already current, no change

- 0.23.0 (28 Nov) is the newest release and the installed version. The
  config parses without warnings (`delta --show-config`, empty stderr).
  0.22.0's breaking change concerns the *TUI* config only
  (`delta --tui --migrate-old-config`); this machine uses neither the TUI nor
  a TUI config, so nothing to migrate. 0.23.0's other changes are TUI-side
  (merge-conflict display, diffstat file headers) and the `file-style`
  `diffstat` header is a look change, not a fix — left alone.

### bat 0.27.0 — one config change

- 0.27.0 is the newest release and the installed version, so the only work
  was the config: **`--sanitize=auto`** (bat's default is `never`). In a
  terminal it replaces terminal-active control bytes (escape, cursor moves,
  beep) and bidi/zero-width characters with U+FFFD, so a file with hostile
  content cannot spoof the terminal (Trojan-Source); piped output stays
  byte-exact because `auto` only sanitizes an interactive terminal. Verified
  with a pty (the ESC byte became U+FFFD) and with a pipe (unchanged); a
  normal file is unaffected.

---

## 2026-11-27

### lazygit-ai: snapshot + read-only local agent with a read budget

- **Symptom.** `Ctrl+G` / `Ctrl+C` in lazygit failed on longer staged diffs.
  `bin/lazygit-ai` posted `git diff --cached --diff-filter=M` as one
  `chat/completions` user message; past the model's 32k-token context the
  server refused and the command died. Added files were names only.
- **New shape.** The diff is never sent. The script writes a private
  snapshot (`mktemp -d`, 0700, removed on exit) and starts the local agent
  (`omp`) in it with `--no-tools --tools read,grep,glob`:
  - `DIGEST`, one read (≤ 300 lines): the last 10 commit subjects, one row
    per staged file (status, +adds, −dels, patch lines, patch file, path)
    and the start of every patch - changed lines only: 40 per file up to 5
    files, 12 at 20 files, 4 at 44, none past about 140.
  - `NNNN.patch`: one file's complete staged diff; lines over 500
    characters are cut with `...[+N chars]`.
  - `packages/lazygit/prompt` is the agent's system prompt.
- **Few, bounded calls.** `omp -p` ends when the model decides, and this
  one does not: traced runs show 31 tool calls with 30 on one file, and 11
  calls on one patch with five on the same line range. The script now
  drives `omp --mode rpc`: it counts `tool_execution_end` events and past
  `LAZYGIT_AI_MAX_READS` (5) sends `abort_and_prompt` - stop reading,
  answer now - at most twice, within `LAZYGIT_AI_TIMEOUT` (180 s). stdin
  carries RPC commands only. The default budget is one read for `DIGEST`,
  three patches as the prompt allows, one spare.
- **What each step bought** (real model: ToshLLM 0.88.1 serving
  Qwen3.8-27B-Uncensored-IQ2_M at 32k context on an RX 6800 XT; "big" is a
  44-file, 61k-line, 5.3 MB staged diff with a 15k-character line):

  | Design | 4 files | big |
  |---|---|---|
  | `MANIFEST` + `HISTORY` + `patches/`, `omp -p`, free exploration | 6 tool calls, 11–13 s | 1 of 3 finished (53 s, 9 calls); one made 31 calls, 30 on the minified line, and hit `--max-time 300`; one hit 4 auto-compactions and never answered (347 s) |
  | history merged into `MANIFEST`, long lines cut, through the script | draft written | 2 of 2 dead at the 180 s deadline; a trace of the same layout finished in 33 s |
  | `DIGEST` of two pages (551 lines) | draft in 37 s, opened with a preamble | dead at the 180 s deadline; trace: page 1 only, then 11 calls on one 528-line patch, answered at 136 s |
  | `DIGEST` on one page (264 lines) + RPC read budget | **draft 16–17 s after `Ctrl+G`, inside lazygit** | budget 6: **134 s, draft written**; budget 1: **40 s, draft written** (`read DIGEST` → abort → answer, three requests to the server) |

- **Reply cleanup.** About one real reply in eight opens with a sentence
  about the changes despite "no preamble"; lazygit makes that sentence the
  commit summary. The script drops everything before the first line in
  conventional-commit form - a preamble never starts with one, not even
  when it quotes a subject - and keeps a message with no such line whole.
  Think blocks and a wrapping code fence are stripped as before.
- **Draft bytes match lazygit's own.** lazygit 0.66.3 stores the preserved
  message as summary + `\n` + description, no trailing newline
  (`SplitPreservedCommitMessage`, `commit_message_context.go`); the script
  used to add one. `commit` mode now also removes a draft left by an
  earlier `message` run, which lazygit would pre-fill into the next `c`.
- **Model selection.** Default: whatever llama-server serves at
  `LAZYGIT_AI_URL` (ToshLLM, `http://127.0.0.1:8080/v1`), read from
  `/v1/models` and selected as `llama.cpp/<id>` - ToshLLM reports the
  loaded GGUF path, which is also what omp's implicit `llama.cpp` provider
  discovers. `LAZYGIT_AI_MODEL=provider/id` is any selector omp knows and
  skips the server (`llama-pi/qwen3.8-pi`); a bare name is that server's
  model id. A rejected key (401/403) is reported as such, not as a dead
  server. The key reaches omp through `LLAMA_CPP_API_KEY`.
- **Traps, each paid for once.**
  - omp's compaction defaults are tuned for 200k windows: in 32k they fire
    near 16k tokens and keep 20k of recent messages, so nothing is
    reclaimed and the model starts over. Per-run overlay (`--config`):
    `compaction.thresholdTokens: 22000`, `keepRecentTokens: 4000`.
  - A 15k-character diff line makes the read tool report ~500 pseudo-lines,
    and the model pages through them. Cut at 500.
  - A two-page digest was read to line 300 and never continued. One page.
  - The read tool resolves `0005.patch` to `patches/0005.patch` by suffix
    match, so a wrong path does not fail loudly.
  - `set -e` reaches the background wrapper: a failing agent exit skipped
    the line that records the exit code, and the poll loop then waited for
    the deadline. `cmd && echo 0 >rc || echo $? >rc`.
  - The result can land during the loop's last sleep; re-read it after the
    loop, or a fast agent is reported as "failed (exit 0)".
  - `pkill` and `wait` return non-zero on the timeout path; guard them or
    `set -e` exits with the wrong message.
  - Finished background jobs are reaped in bash and dash alike (`kill -0`
    fails), so the rc file carries the code, not liveness.
  - The check's oracle must ignore the user's gitconfig
    (`GIT_CONFIG_GLOBAL=/dev/null`): this machine's `diff.context = 1` made
    line counts differ from the script's scrubbed run.
  - Rename detection needs more than 50 % similarity: a fixture that
    changed the long line of a 3-line file showed as delete + add.
  - Editing a shell script while it runs corrupts that run: a header
    comment edit mid-run produced `AGENT_RC: unbound variable` in flight.
  - ToshLLM starts llama-server with `--api-key` on its command line, where
    `ps` shows it to every local process.
- **Verification.**
  - `packages/lazygit/check-lazygit-ai.sh` (new: a fake `omp` that speaks
    the RPC protocol, a fake `curl`, a scrubbed `env -i`, throw-away
    repos). RED against the old script: 34 failed, 25 passed. Final: **98
    passed, 0 failed.** It covers the guards, RPC-only stdin, the read-only
    tool list, the server handshake and key handling, snapshot bytes
    (patches byte-identical to `git diff`), digest rows and size, the first
    commit, the 40k-line diff with a 15k-character line, the read budget
    (under, over, lowered, stubborn to the deadline, provider error), the
    reply cleanup, failure paths leaving no draft, workspace cleanup,
    `commit` mode, and the prompt/digest contract.
  - Real model: the table above. lazygit 0.66.3 driven in a pty (private
    tmux server, `-f /dev/null`): `Ctrl+G` → draft on disk 16–17 s later →
    `c` opens the panel with the summary and the four bullets filled in.
  - Not measured: line coverage (no shell coverage tool here); the suite's
    sections map one to one onto the script's branches. The budget tests
    were written together with the RPC driver: their RED was the model
    (three runs dead at the 180 s deadline), not the suite.
- **Process notes.** The TDD evidence lives here (this repo's convention),
  not in a separate report; no checkpoint commits (`AGENTS.md` §0). The
  early designs were probed with repeated real-model runs on the big
  fixture - about twenty agent runs, heavy for a 27B model on a 16 GB GPU.
  The user asked for fewer and smaller calls; that is what the digest and
  the budget deliver (one read plus the answer for a handful of files), and
  the final design was confirmed with three small runs.
- **Docs.** `lazygit_usage.md` (AI section, env table), `config.yml`
  command texts, `AGENTS.md` §5 (read-only rule, RPC, overlay).

## 2026-11-26

### oh-my-zsh core + every custom plugin

- **What was updated** (`git pull --ff-only` in each clone; all were clean
  beforehand, no local commits to preserve):

  | Clone | Before | After | Note |
  |---|---|---|---|
  | `~/.oh-my-zsh` (ohmyzsh) | `abfce72` | `abfce72` | already current (master, 2026-11-26) — OMZ has no tagged releases, master *is* the release |
  | `custom/plugins/zsh-completions` | `b5e8e0a` | `989b232` | new `_node` completion (vfs options) |
  | `custom/plugins/zsh-syntax-highlighting` | `0bfcb58` | `e6683f2` | upstream fix: infinite loop when `$PWD` was deleted (#819) |
  | `custom/plugins/deja` | `9715684` | `1ee2074` | docs only; latest tag is still **v0.4.2** |
  | `custom/plugins/alias-tips` | `41cb143` | `41cb143` | upstream is dormant (last commit 2023-01-19) |
  | `custom/plugins/zsh-autosuggestions` | `85919cd` | `85919cd` | current (Linux-only load) |
  | `custom/themes/powerlevel10k` | `d05a1b0` | `50a35cc` | **v1.21.0** (released 2026-11-19) |

- **Configuration: no change was needed, and none was made.** Checked
  explicitly:
  - **p10k v1.21.0** is additive only — Terraform/tenv version element, an
    instant-prompt temp-file bail-out and a `wizard cp -p` fix on network
    homes. The repo's generated theme `packages/sh/pk10.zsh` (symlinked to
    `~/.p10k.zsh`) still renders correctly, so it was **not** regenerated:
    regenerating would rewrite a 97 KB tracked file for no behavioural gain
    and risk the hand-set invariants (no `context` element, element is `vcs`,
    `POWERLEVEL9K_DIR_MAX_LENGTH=0`).
  - **gitstatus daemon is still in sync**: the p10k release did not change
    `gitstatus/usrbin/gitstatusd`, and the cached daemon
    `~/.cache/gitstatus/gitstatusd-darwin-x86_64` is byte-identical to it
    (sha256 `b9e34d53…f76c8`). A mismatch there is the classic cause of a
    prompt without git status.
  - **Completion cache** rebuilt itself: `~/.zcompdump-Carloss-Mac-Pro-5.9.2`
    was written at 17:59, after the plugin update, so the new `_node`
    completion is in.
  - **Load order invariant intact**: deja is still sourced *after*
    zsh-patina in `packages/sh/zshrc` (patina repaints the line and erases
    the ghost text), and the gitstatus plugin still starts before
    `oh-my-zsh.sh`.
- **Verification.** A pty interactive shell (`script -q /dev/null zsh -il`)
  starts with no warnings and renders the prompt with the time, the vcs
  segment (branch `master`, `*6 +7 !12 ?44` for this repo's dirty state) and
  the exit-status element — so the theme, the gitstatus daemon and the
  completion system all work after the bump. `zsh --version` → 5.9.2
  (brew); the login shell stays `/bin/zsh` (system 5.9).
- **Not touched on purpose.** `zsh-syntax-highlighting` is installed (both
  the OMZ clone and the brew formula) but **not loaded** on this machine —
  highlighting comes from `zsh-patina` (1.12.0) and autosuggestions from
  `deja` (0.4.2, the brew binary, which is the latest upstream release).
  All brew-managed parts of the stack (zsh 5.9.2, zsh-patina 1.12.0,
  atuin 18.25.1, direnv 2.38.2, fzf 0.75.0, deja 0.4.2) are current —
  `brew outdated` lists none of them.

### yabai 7.3.5 → 7.3.6 (Christian-SC26 fork)

- **Release.** v7.3.6, published 2026-11-24. Fixes the space switch being
  undone right after leaving Mission Control: cancelling Mission Control (esc,
  hotkey or gesture) made yabai jump back to the space it was opened from
  within 400 ms, which also swallowed a `space --focus` / `--switch` sent in
  that window. The scripting addition is unchanged (**2.1.39**), so no
  `--load-sa` re-sign was needed — only a reload of the payload into the
  running daemon.
- **Download + verification.** `yabai-v7.3.6.tar.gz` sha256
  `7d271b4712141e99cb21fe4093d09fb1fdb59114d11c16a90e647cd38e397d35`
  matches the published `.sha256`; the binary inside is
  `385e0abafd4552d991e96f83c512a64d18dbc4022787993c223f8f5722044201`, which
  is byte-identical to the bare `yabai` release asset — the second,
  independent check that the tarball was not repacked. Signature unchanged:
  `Developer ID Application: Polina Haritonova (DVJTWMLL8X)`, identifier
  `com.asmvik.yabai`, `codesign -v` → "satisfies its Designated Requirement".
- **Install.** Old binary kept at `~/.local/state/yabai/yabai-v7.3.5.bak`
  (plus `~/.local/opt/yabai-backups/`); new one installed with
  `install -m 755` to `/usr/local/bin/yabai` (brew does not own it).
  `yabai --version` → `yabai-v7.3.6`.
- **Repo metadata bumped:** `Yabai.app/Contents/Info.plist`
  `CFBundleVersion`/`CFBundleShortVersionString` 7.3.5 → 7.3.6, and the
  agent plist comment now names the v7.3.6 digest. `AGENTS.md` §4 records the
  new version, digest and the fact that the SA payload is unchanged.
- **Root step (digest pin) — the user's to run, then verified.** The sudoers
  rule pins the binary's sha256, so swapping the binary invalidates it by
  design (`sudo -n /usr/local/bin/yabai --load-sa` → "a password is
  required"). The agent was restarted with the new binary before the rule
  was rewritten, which meant **the scripting addition was not loaded** in the
  meantime — no `window_created` / `window_focused` events, so border colors
  were frozen. The user ran this one command in their own terminal:

  ```sh
  sudo sh -c 'printf "carakan ALL=(root) NOPASSWD: sha256:385e0abafd4552d991e96f83c512a64d18dbc4022787993c223f8f5722044201 /usr/local/bin/yabai --load-sa\n" > /etc/sudoers.d/yabai && chmod 640 /etc/sudoers.d/yabai'
  ```

  (`/etc/sudoers.d/yabai` was exactly this one-liner for the old digest, so
  the rewrite preserved its shape.) A GUI askpass dialog was attempted first
  and cannot work: this agent's shell runs in a **Background** launchd
  session (`launchctl managername` → `Background`), so `osascript display
  dialog` has no Aqua session to draw in and hangs. No passwordless sudo
  path exists either (`sudo -n true|tee|install|cp|visudo` all ask for a
  password).
- **Reload + verification.** `launchctl bootout` + `bootstrap` + `kickstart`
  the agent (BTM caches the Login Items record keyed on directory events), so
  `yabairc` re-ran `sudo /usr/local/bin/yabai --load-sa` and the payload
  landed. Evidence:
  - `sudo -n /usr/local/bin/yabai --load-sa` now answers with **no password**
    (the digest pin matches again) and is idempotent (second run: 0.13 s,
    silent);
  - `yabai --version` → `yabai-v7.3.6`, daemon pid 27041, 39 managed windows,
    9 spaces, service answering queries;
  - **window events actually flow**: a temporary `window_focused` signal
    (`yabai -m signal --add … label=sa_test`) wrote to `/tmp/sa_test.log`
    four times while focus was moved between two managed windows — the SA is
    alive, so borders keep tracking space occupancy. The test signal was
    removed by index afterwards; the signal list is back to the repo's five
    (`border_window_created`, `border_window_destroyed`,
    `border_window_focused`, `border_space_changed`, `dock_did_restart`);
  - `yabai.err.log` gained **zero** lines across the reload (914 before and
    after) — no sudo failures, no "could not locate the space", no jq
    parse errors from the border script.
- **Trap recorded in `AGENTS.md` §4: the SA socket mtime lies.** The SA is
  injected into the **Dock** process, and the Dock holds
  `/tmp/yabai-sa_<user>.socket` for as long as *it* lives — restarting yabai
  does not recreate it, so its timestamp still showed 08:29 after the 16:00
  daemon restart. Liveness must be checked with `lsof -U | grep yabai-sa`
  (holder must be `Dock`) or with a live event test, not with the mtime.

---

## 2026-11-25

### nvim: phase-1 config brought in line with the legacy chain (port + plugin cull)

- **What was checked.** The new config (`packages/nvim/`) is built and boots
  clean, but `~/.config/nvim` still symlinks to `~/.vim`, so the legacy chain
  is what actually runs. The user's own edits since the phase-1 scaffold
  (`packages/vim/vimrc.local` staged + unstaged, `packages/nvim/legacy-lua-extracted.lua`)
  were diffed against the new layers, and the new config was booted headless
  (`nvim --cmd "set rtp^=packages/nvim" -u packages/nvim/init.lua`) to probe
  options, globals and keymaps at runtime.
- **Two real bugs were still live in the new config.** `lua/plugins/rooter.lua`
  kept the typo'd `g:rooter_silent_changetocwd` (so rooter printed
  `cwd: <dir>` on every root change) and never overrode `g:rooter_patterns`,
  whose default `package.json` entry made a nested package win the
  breadth-first root search — the `api/api/api/…` session-path corruption.
  Both are the user's legacy fixes, now ported.
- **Treesitter was a no-op.** The phase-1 file only *assigned* legacy fields
  (`require('nvim-treesitter').highlight = {...}`), which does nothing on the
  `main` branch: no textobjects, no syntax highlighting, no indent. The new
  `lua/plugins/treesitter.lua` uses the `main` API properly —
  `ts.setup{install_dir='/usr/local/lib/nvim'}` (the legacy location, not a
  second copy under `stdpath('data')/site`), `ts.install(PARSERS)`,
  `vim.treesitter.start()` + `indentexpr` on `FileType`, and the
  nvim-treesitter-textobjects keymaps (ak ik ac ic af if aa ia, ]m ]] ]M ][
  [m [[ [M [], `<leader>a`/`<leader>A` swap). Verified: 52 parsers installed,
  highlighter active on a ruby buffer, `select_textobject('@class.outer')`
  lands on the class, `goto_next_start('@function.outer')` jumps to the method.
- **Ported from the legacy config:** `pumblend=15`/`winblend=12`,
  `set undofile`, `g:elixir_use_markdown_for_docs=1`, the snacks notifier
  noise filter (`MSG_NOISE`, `NVIM_MSG_FILTER_DEBUG=1`) and the
  `HighlightedyankRegion` / `GitSignsAdd` highlights the modular theme was
  missing.
- **Cut 11 plugins** (user: "I don't code much anymore"): `nvim-autopairs`,
  `nvim-bqf`, `nvim-hlslens`, `smartcolumn.nvim`, `conflict-marker.vim`,
  `vim-abolish`, `vim-repeat`, `targets.vim`, `markview.nvim`,
  `tailwind-tools.nvim` + the orphan `gx.nvim`. Deleted with `packdel` so
  `nvim-pack-lock.json` and `~/.local/share/nvim/site/pack/core/opt` stay in
  sync (50 → 40 entries). No keymap was lost — none of them had one in the
  new config. Deliberately skipped: `g:bufferline_echo` (gone in bufferline
  v4), the bqf highlight groups (plugin cut), treesitter folds (legacy had
  `folding.enable` but also `set nofoldenable`, so folds never showed).
- **Not touched:** the FLIP itself. `install.conf.yaml` still has no nvim
  block and `install-darwin.yaml` still links the legacy `vimrc.*.local`
  files — the user will flip later. Full detail in
  `packages/nvim/MIGRATION.md` §10.

---

## 2026-11-23

### brew: bun 1.4.5 / ruby 4.0.10 symlinked to asdf; cache-only cleanup

- **Swaps.** Both formula stables had moved past their kegs and both targets
  were already in asdf (`bun 1.4.5`, `ruby 4.0.10`), so both were zero-compile.
  Keg name == receipt `source.versions.stable` == formula stable, as always;
  `opt/<f>` and every `/usr/local/bin` link into the keg repointed by hand.
  ruby's old keg was a **real 115 MB build** (`poured_from_bottle: false`), so
  it was moved to `~/.local/opt/brew-kegs/ruby/4.0.9`, not deleted.
- **The link tree, not just `bin/`.** A brew ruby keg links ~4,800 files into
  `/usr/local/{lib,include,share}`. Repointing `bin/` plus a `-maxdepth 4`
  pass left 4,786 dangling links (`lib/ruby/4.0.0/**`); they only surfaced
  because `brew cleanup --dry-run` listed them. Fix: walk every symlink whose
  target contains the old keg name (no depth cap), relink when the target
  exists in the new keg, delete otherwise. Verified: zero dangling links under
  `/usr/local/{bin,lib,include,share,opt}`, `ruby 4.0.10`, `gem 4.0.20`,
  `bundle 4.1.0`, `bun 1.4.5`, `brew outdated bun ruby` empty,
  `brew info bun|ruby` works, asdf shims still win on PATH.
- **Keg-name bumps, no builds.** `node` → keg `26.13.1_3` over asdf `26.13.0`
  (`/usr/local/bin/node` reports v26.13.0); `llvm` → keg `23.1.6` over the
  parked `~/.local/opt/llvm-builds/23.1.4` (`llvm-config` reports 23.1.4).
  Receipts rewritten to the keg strings, `opt/*` and the `linked/node` marker
  repointed, and 22,971 symlinks into node's keg (npm-globals mirror) plus 2
  for llvm rewritten by string substitution. Trap: a walker that filters
  symlinked `dirnames` before examining entries silently skips `opt/node`
  itself — collect entries first, filter for descent second.
- **redis 8.12.0 installed as a core-only manual keg; brew's own upgrade
  cannot finish.** `brew upgrade redis` builds the redis-stack modules:
  redisearch dies on boost 1.92's **empty** `boost_headers-1.92.0` CMake
  component dir, redisjson on a `rustc -vV` SIGABRT. The abort was the real
  landmine — building redis upgraded **z3 5.3.2 → 5.4.1**, and the parked
  LLVM (hence rustc/cargo/crystal) hard-links
  `/usr/local/opt/z3/lib/libz3.5.3.dylib`. Fixed with a compat symlink to the
  5.3.2 dylib inside the 5.4.1 keg; `rustc 1.100.0` runs again. Redis itself
  came from brew's cached 8.12.0 tarball (`make BUILD_TLS=yes`, ~40 s), keg
  assembled with the previous keg's service files — without
  `sh.brew.redis.plist`/`.service`, `brew services restart` errors out *and
  stops redis*. 8.10.3 with its four module `.so`s parked at
  `~/.local/opt/brew-kegs/redis/8.10.3`; service verified on 8.12.0 with the
  existing dump (`PONG`, 4 keys).
- **boost 1.92.0_1 repaired — the `boost_headers` CMake package was missing
  because a killed Oct-28 upgrade left a truncated keg.** No
  `INSTALL_RECEIPT.json`, 25 of 52 component dirs, `boost_headers-1.92.0/`
  empty. With `CMP0167 NEW` (redisearch sets it) `find_package(Boost)` goes
  through `BoostConfig.cmake`, which hard-requires `boost_headers` and failed
  with "Could not find a package configuration file provided by
  boost_headers". `brew reinstall boost` (17 min Tier 3 source build, 16,678
  files) restored receipt, sbom and all component configs; verified with a
  CMake consumer — `boost_headers_DIR=/usr/local/lib/cmake/boost_headers-1.92.0`,
  `find_package(Boost REQUIRED)` → `Boost_FOUND=1`, compiled against
  `<boost/version.hpp>`. **Lesson:** an interrupted brew build leaves a keg
  that still passes `brew list`; a missing `INSTALL_RECEIPT.json` and empty
  component dirs are the tell.
- **Cleanup stayed cache-only.** Global `brew cleanup` is still forbidden here
  (see `docs/brew-intel-symlink-workaround.md`); the safe subset is the
  download cache and `~/Library/Logs/Homebrew/`. Deleted 91 dry-run entries
  (7.14 GiB; cache 16G → 12G), skipping anything with a today mtime because a
  `brew reinstall gentle-ai git-delta omp redis ripgrep kitty whatsapp` batch
  was mid-build in another shell. The ten superseded kegs the dry-run also
  listed (`go 1.27.3`, `jpeg-xl 0.12.0_1`, …) were left in place — old kegs
  are removed by hand, one at a time. `opt/redis*` dangles because the Oct 28
  keg was renamed `8.10.3.reinstall` while the link still says `8.10.3`; the
  in-flight batch is rebuilding redis 8.12.0, which will re-link it. Nothing
  else dangles.

---

## 2026-11-22

### tmux finisher: shell-only, monitor path deleted

- **Audit.** `bin/tmux-agent-*` was four scripts for one notification.
  `tmux-agent-monitors` armed `set-hook -T -B` subscriptions from
  `client-attached`, `tmux-agent-start` stamped `@busy-since-*` /
  `@busy-cmd-*` on **every** non-shell pane (not just the pane that
  transitioned), `tmux-agent-done` swept every pane looking for idle ones,
  and `tmux-agent-notify` held the notification plus a pane-state handshake.
  The shell path (`preexec`/`precmd`) wrote the same state from the other
  side so the two paths could not announce a run twice — the dedupe
  machinery existed only because two paths existed.
- **Evidence the monitor path is dead.** On the live server (tmux 3.8,
  `/dev/ttys000` xterm-kitty attached), three subscriptions were registered
  with a format that was true for the whole test window
  (`#{==:#{pane_current_command},omp}`, pane `%7`):

  ```
  tmux set-hook          -T -B '@zz:%*:…' 'run-shell -b "echo fired >> /tmp/zz.log"'   # global
  tmux set-hook -t main  -T -B '@zz:%*:…' …                                            # session
  tmux set-hook -t %7    -T -B '@zz:%7:…' …                                            # pane
  ```

  All three showed up in `show-hooks -B`; none wrote its file within 5 s.
  That reproduces the 2026-10-25 finding. `packages/tmux/README.md` had
  claimed the opposite ("they do work") from a manual run; the section now
  records this test instead.
- **What changed.**
  - `bin/tmux-agent-hooks` (new, zsh, sourced by `packages/sh/zshrc`): the
    `preexec`/`precmd` pair, moved out of zshrc. The command is the first
    word of `${(z)…}` after dropping leading `VAR=value` assignments; the
    interactive-tool skip list is applied **at start**, so a skipped command
    never needs a later tmux call; the threshold
    (`tmux show -gv @agentic-notify-secs`, default 30) is cached for 60 s.
    Re-sourcing preserves a run that is in flight.
  - `bin/tmux-agent-notify`: one caller, no pane-state handshake. A single
    `display -p` round trip yields session, window, pane title and focus
    (unit-separated); the skip list is re-checked, then `osascript` gets the
    title and message as **argv**, so a command line or pane title with
    quotes, backslashes or `$` can no longer corrupt the AppleScript.
    `TMUX_AGENT_TEST=1` appends to `~/.local/state/tmux-agent.log`
    (was `/tmp/tmux-agent-done.log`).
  - Deleted `bin/tmux-agent-monitors`, `bin/tmux-agent-start`,
    `bin/tmux-agent-done`, their `~/.local/bin` links, the
    `client-attached` hook, and the `@busy-*` pane options. Nothing polls,
    nothing can go stale, and the shell no longer pays two tmux writes per
    command (`@busy-since` / `@busy-cmd` on every `preexec`).
- **Why shell-only is safe here.** Every shell on this machine is a zsh
  (kitty launches and ssh sessions alike), and `preexec`/`precmd` bracket
  *every* command started from that prompt — `omp`, `make`, `sleep`, all of
  them — regardless of the pane's foreground process. The only uncovered
  panes are ones whose shell is not zsh, and there are none. tmux 3.8's
  ordinary event hooks (`pane-created`, `pane-shell-prompt`, …) still fire,
  so a future backstop should use those, not monitors.
- **Verify.** `zsh -n bin/tmux-agent-hooks`, `bash -n bin/tmux-agent-notify`.
  Hook logic with a stub `tmux`: 61 s `sleep` → notify called, long `nvim` →
  not called, 3 s `ls` → not called, `TMUX_AGENT_TEST=1 make build` → notify
  called with cmd `make` (assignment prefix dropped). End to end in a real
  pane: `@agentic-notify-secs 2` + `TMUX_AGENT_TEST=1`, `sleep 4` typed into
  a detached `zsh -i` window → exactly one line in
  `~/.local/state/tmux-agent.log`, with window and pane titles. Direct calls:
  an inactive pane appends a line; the focused pane
  (`#{pane_active}#{window_active}` = `11`) appends none; `nvim` and a
  non-numeric duration append none; `%999` appends none (empty session name
  is treated as a dead pane).

### yabai 7.3.3 → 7.3.5

- **Release check.** Christian-SC26 fork, universal binary (x86_64 + arm64),
  Developer ID `Polina Haritonova (DVJTWMLL8X)`, notarized. Tarball sha256
  `3b47ef35e8cf5fe6841b62e0ffc191032dbe74d6487333e820965726ce69f85d`
  (matches the published `.sha256`); the binary inside is
  `f25c6b50a9a71736403bf0051b2f23e70ff36ecfcfee92193fb5f5cd98d94927`, which
  also matches the digest GitHub reports for the bare `yabai` asset — a
  second, independent check that the tarball was not repacked.
- **Scripting addition 2.1.38 → 2.1.39** (bumped in 7.3.4, unchanged in
  7.3.5). One `--load-sa` is therefore required when coming from 7.3.3.
  `yabairc` performs it on start, so "restart the agent" is the whole
  procedure once the sudoers digest matches.
- **`KeepAlive` changed from `{Crashed: true}` to `true`.** yabai can lose
  the startup lock race at login and exit **0**; `{Crashed}` only restarts
  abnormal exits, so the window manager stayed dead until a manual
  `kickstart`. `ThrottleInterval 5` still bounds a crash loop.
- **`yabairc` space handling made idempotent.** Evidence from
  `~/.local/state/yabai/yabai.err.log` (cumulative): 768 ×
  `acting space is already located on the given display.`, 93 ×
  `could not locate the space to act on!`, 8 ×
  `cannot send space to display because mission-control is active.` — about
  nine lines per login, all from the unconditional `space N --label` and
  `space --display` calls. `space N --display X` exits **1** even when the
  space is already there, so this was not just noise: a failing setup step was
  indistinguishable from a correct one.
  - `space_label <index> <label>` skips indexes past the real space count
    (this machine has 8 spaces; the config labels 9).
  - `space_to_display <label> <display>` queries `.display` first and skips
    displays that do not exist, so the 2-display layout stays quiet when the
    laptop is undocked.
  - Verified by running the real `yabairc` against the live daemon: exit 0,
    `yabai configuration loaded..`, and **zero** new lines in
    `yabai.err.log`.
- **Login Items record refreshed.** The daemon bundle's `CFBundleVersion`
  went 7.3.3 → 7.3.5, so the agent symlink was replaced (`rm` + `ln -s`) and
  the job re-bootstrapped — BTM caches the record keyed on directory events
  in `~/Library/LaunchAgents`, and `kickstart` alone re-runs the *loaded*
  definition without re-reading the plist.
- **Root step (digest pin).** The sudoers rule pins the binary digest, so the
  new binary stops matching:

  ```sh
  sudo sh -c 'printf "carakan ALL=(root) NOPASSWD: sha256:f25c6b50a9a71736403bf0051b2f23e70ff36ecfcfee92193fb5f5cd98d94927 /usr/local/bin/yabai --load-sa\n" > /etc/sudoers.d/yabai && chmod 640 /etc/sudoers.d/yabai'
  launchctl bootout gui/501/com.asmvik.yabai
  launchctl bootstrap gui/501 ~/Library/LaunchAgents/com.asmvik.yabai.plist
  ```

  Proof the pin is real: `sudo -n /usr/local/bin/yabai --load-sa` answers
  `sudo: a password is required` after swapping the binary while the old rule
  is still in place. Rollback binaries stay at
  `~/.local/state/yabai/yabai-v7.3.3.bak` and `yabai-v7.3.1.bak`.

### Terminal font: Maple Mono NF → NFM → NFMT

- **Packaging line.** `MapleMono-NF-*` (installed, Version 8.004 =
  v8.0-beta.4) → `MapleMono-NFM-*` (icons normalised to the 600/1000 em
  advance) → `MapleMono-NFMT-*` (same, stretched vertically to cap height).
  All three families remain installed; `kitty.conf` points at NFMT.
- **Why NF was wrong, measured.** In the NF build icon ink is 1.4–1.9× the
  600-unit cell (U+F121 code 1154×924, U+E62B vim 873×816), while the config
  also carried
  `symbol_map U+e000-…,U+f0001-U+f1af0 Maple Mono NF Regular`. Consequences:
  1. every icon came from the **Regular** face, heavier than the Light text;
  2. because a symbol_map face is a non-primary face, `kitty/fonts.c`
     computes `desired_cells = ceil(ink_width / cell_width)` from the ink,
     so 90 % of icons (9495 of 10504 measure wider than a cell) were drawn
     as **2-cell** runs when a space followed, and as 1-cell runs otherwise;
  3. the old `narrow_symbols` list capped only 2,099 of 10,505 codepoints,
     so the cap was applied to a minority — the visible symptom was two icon
     sizes.
- **Fix, three parts.**
  - NFM: every Nerd Font glyph has a 600-unit advance, i.e. exactly one cell
    (verified: 10,505 PUA codepoints, one advance value).
  - `symbol_map` removed: the primary face already covers every NF codepoint
    (10,505 vs SymbolsNerdFont's 10,071 — a superset), so `font_for_cell`
    never falls back and icons inherit the text weight.
  - `narrow_symbols U+E000-U+F8FF,U+F0000-U+FFFFD 1` (plus the four
    non-PUA dingbats): belt-and-braces for the bold/italic path, which is the
    only one that can widen a PUA glyph (`font_idx > 0`).
- **NFMT (icon size).** kitty only ever constrains glyph *width*
  (`render_bitmap`: crop up to 2/10 cell, else rescale); height is bounded
  only by the line box. NFM normalises icons to the advance, which leaves
  them at ~80 % of the 730-unit cap height. `packages/fonts/nfmt-icon-scale.py`
  flattens each icon outline and stretches it in Y (factor 1.22, per-glyph
  clamped to the line box, powerline glyphs ≥900 units skipped) and renames
  the family. Text glyphs, advances, cmap and GSUB are byte-identical.
  Measured at font-size 64: vim 37 → 44 px, code 32 → 38, material 39 → 48;
  widths unchanged at 39. Re-derive with
  `python3 packages/fonts/nfmt-icon-scale.py ~/Library/Fonts ~/Library/Fonts 1.35`.
- **`docs/kitty-font-features.svg`** — rendered comparison sheet for the
  feature set below (generated with harfbuzz, `currentColor` only).

### kitty `font_features`

- Set for all four faces (`MapleMono-NFMT-{Light,Bold,LightItalic,BoldItalic}`
  — kitty indexes `font_features` by **PostScript name**, verified against
  name ID 6): `+calt +zero +cv01 +cv02 +cv03 +cv04 +cv10 +cv64 +cv67 +ss04 +ss05`.
- **`+onum` removed.** v8 ships `numr/ordn/sups/subs/frac/dnom` and no
  `onum`; `hb-shape` output is identical with and without it. The feature was
  carried over from a Cascadia block and had never done anything.
- **Additions and why.** `ss04` stops `__` merging into one underline
  (Python dunders); `ss05` drops the thin escaped backslash; `cv67` a taller
  `|`; `cv10` barred `z`/`Z`; `cv64` keeps `<=`/`>=` with a flat bottom bar.
- **Conflicts, verified by shaping not by docs.** `cv64` overrides `ss02`
  (`+ss02,+cv64` still shapes `less_equal.liga.cv64`), so the two are never
  enabled together; `cv69` is literally the `@` half of `cv01`
  (both shape `at.cv01`); `cv66` is a no-op in this build; `cv63` shares a
  glyph with `cv64`; `cv68` fights `ss01`.
- **Italic-only variants.** `cv31`–`cv46` fire only on
  `MapleMono-NFMT-LightItalic` (verified per codepoint: italic DIFF, upright
  same). Left disabled.

### delta 0.21.2 / lazygit 0.66.3

- **Two latent config bugs.**
  - `diffRenderers[1]` ran `delta --features=lazygit-theme`; no such feature
    exists and delta ignores unknown features **silently**, so the
    side-by-side renderer was drawing with delta's default colours. Fixed to
    `lazygit-carakan`.
  - `branchLogCmd` used `%C(##FEF9E1)`; `git log --graph` died with
    `error: invalid color value: ##FEF9E1` → `fatal: unable to parse
    --pretty format`, i.e. the branches panel log view was empty. Fixed to
    `%C(#FEF9E1)`.
- **Renderer commands** (lazygit 0.66 template variables, resolved by
  `pkg/config/diff_renderer_config_manager.go` which registers each variable
  both as a map key and as a zero-arg func):
  `--{{colorScheme}}` → `--dark`/`--light`, and
  `{{if gt .width 140}}--side-by-side{{end}}` so SBS degrades to unified in a
  narrow pane (delta cannot measure the pane through lazygit's pager; 0.20
  can read `$COLUMNS` but lazygit does not set it).
- **`git.diffContextSize: 1`** to match `[diff] context = 1` in
  `~/.gitconfig`; the lazygit default of 3 made `{`/`}` jump.
- **`[delta] hyperlinks = true`.** Delta emits absolute `file:///Users/…`
  targets and github.com commit links (origin is `carakan/dotfiles`); tmux
  already grants `hyperlinks` in `terminal-features`.
- **Theme `lazygit-carakan` completed** (all values from the existing
  palette): `hunk-label` = U+F105 (NF angle-right; feeds `navigate-regex`,
  which regenerated to include it), `hunk-header-style … file line-number`
  (activates `hunk-header-file-style` and `hunk-header-line-number-style`,
  both previously dead), `blame-timestamp-output-format = %Y-%m-%d`,
  `blame-separator-style = #414036`, `blame-code-style = syntax`,
  `inline-hint-style = #63696d italic`, merge-conflict ours/theirs
  style + decoration in `#4a7ebe` / `#d26681`. Removed
  `hunk-header-active-border-color`, which is not a delta option.
- **Blame trap.** `blame-*timestamp-format*` is the **input** format: delta
  parses git's timestamp with it (`handlers/blame.rs`), so shortening it
  makes delta stop recognising blame output and pass raw text through. The
  output knob is `blame-timestamp-output-format`. Before the fix a 25-char
  timestamp overflowed `{timestamp:^13}` and dragged the separator right.
- **`blame-separator-style` accepts no `box`** — `box` exists only on
  `*-decoration-style`; delta aborts with
  `Invalid color or style attribute: box`.
- **Vendored themes refreshed** to the 0.21.2 `themes.gitconfig` (new
  `colibri-colorblind`, rewritten `colibri`, `line-numbers-*-style = line`),
  with the local `lazygit-carakan` block preserved verbatim.

### Session persistence: keep tmux-persist; pi/omp/opencode restore fixed

- **Evaluated** `underclockeddev/better-tmux-resurrect` (single-author fork,
  created 2026-11-03) against the installed `hyoretsu/tmux-persist`
  (`e3f61ff`, 2026-08-17). Controlled run on a throwaway `tmux -L bench`
  server: 2 sessions, 6 windows, 36 panes with 200-line scrollbacks, pane
  contents on, median of three. **Save: 11.5 s vs 0.7 s** — tmux-persist
  forks `ps` and the strategy script per pane plus one
  `show-window-options` per window; better snapshots one `ps` and batches the
  rest through `source-file`. **Restore at 6 panes is a tie** (0.89 s vs
  0.80 s).
- **Rejected better-tmux-resurrect** despite the speed: (1) `save.sh` guards
  the whole save behind `flock -w 60 9 || exit 0`, and stock macOS has no
  `flock` — every save exits 0 having written nothing (measured: 0 files,
  0.09 s); (2) its only agent feature — exact Claude sessions — is Linux-only
  (`/proc`, a Claude build publishing `~/.claude/sessions/*.json`), opt-in,
  and replaces unmapped panes with `true`; (3) one global snapshot, so no
  per-session restore. tmux-persist ships `session` strategies for claude,
  codex, copilot, cursor-agent, agy, gemini and opencode, and saves one
  snapshot per session. With `@persist-save-on-exit`/`@persist-auto-restore`
  off, save runs only on `prefix C-g`, so the per-save cost is paid on purpose.
- **opencode restore was silently broken** — in both forks. Through the asdf
  shim, `ps` records the absolute binary path
  (`/Users/carakan/.asdf/installs/nodejs/22.23.0/bin/opencode`), which matches
  neither the process list (`_proc_matches_full_command` anchors at the start
  of the string) nor the strategy lookup (`_just_command` takes the first
  word, no basename). Fixed config-side with an inline entry
  `".*opencode->opencode --continue"`: the list now matches the absolute path
  and restore sends `opencode --continue`.
- **pi and omp added.** Both CLIs resume the most recent session for the cwd
  with `--continue` and neither fork ships a strategy. New
  `packages/tmux/persist-strategies/{pi,omp}_session.sh` preserve every other
  flag and pass an explicit `-c/-r/--session/--restore` through untouched.
  tmux.conf copies them into the plugin's `strategies/` at load — the plugin
  resolves strategies only inside its own tree, and the copies are untracked,
  so TPM updates keep them — and adds `"pi" "omp"` to `@persist-processes`.
- **Verify.** Throwaway server with panes running `pi --session-dir /tmp/x`,
  `omp`, `opencode`: save, kill, restore → `bash -x restore.sh | grep
  send-keys` shows `pi --continue`, `omp --continue`, `opencode --continue`.
  `_process_on_the_restore_list` matches all three (and still rejects `zsh`).
  nvim is identical in both forks — `nvim -S` when a `Session.vim` exists
  (vim-obsession is installed), already wired via
  `@persist-strategy-nvim session`.

---

## 2026-11-20

### zsh autosuggestions (deja) vs zsh-patina ordering

Both wrap the same ZLE widgets and the last wrapper draws last. patina
repaints the whole line to apply syntax colours, so patina loaded after deja
erases the ghost text and the suggestions never appear. `packages/sh/zshrc`
sources deja **after** zsh-patina, explicitly — it is deliberately not an omz
plugin, because omz sources every plugin before the patina activation and the
order cannot be expressed in the plugin list.

Verified: `zsh -f` + deja shows the ghost; adding patina removes it;
reversing the order brings it back. `deja fuzzy` / `deja empty` persist
`fuzzy` / `empty_suggestions` in `~/.local/share/deja/config`
(`fuzzy=tight`, `empty_suggestions=off`); `~/.local/share/deja/init.zsh` is
written and refreshed by the binary itself.

### fzf: `--border` and `--popup` are mutually fatal

fzf 0.75 parses either alone, but with both set it exits immediately and
draws nothing — every picker (Ctrl-T, Ctrl-R, Alt-C, the tmux-fzf plugin's)
died silently because they all inherit `FZF_DEFAULT_OPTS`. `--popup` was
dropped: it selects the 0.74 non-modal floating pane, which unzooms a zoomed
window on tmux 3.7. What remains is the classic modal picker with the rounded
border and labels, correct on every tmux. The per-option-set parse check in
`packages/fzf/check-fzf.sh` cannot see this class of bug — each set parses on
its own — so the rule is recorded, not just tested.

---

## 2026-11-19

### kitty remote control over a per-instance unix socket

`allow_remote_control socket-only` + `listen_on unix:kitty-{kitty_pid}` — one unix socket per instance in
`$TMPDIR/kitty-<pid>`, so a second instance cannot steal the first one's path
(a fixed name logs `Invalid listen_on, ignoring`). `socket-only` accepts
socket requests and denies TTY requests, so a program running inside the
terminal cannot drive kitty. kitty exports the path as
`KITTY_LISTEN_ON` and `packages/tmux/tmux.conf` forwards it through
`update-environment`, so `kitty @ ls` and `kitty @ get-text --extent=screen`
work inside tmux panes. `listen_on` is **not reloadable** — it applies on the
next kitty start (tmux sessions survive the restart). Traps: `kitty @ launch`
runs the zshrc and the omz tmux plugin then steals the session from the
current window, so launch task windows with an explicit command
(`kitty @ launch --type=window -- <cmd>`).

### tmux long-command finisher moved from monitors to shell hooks

The tmux monitor path is dormant on stable tmux 3.8: `set-hook -B` monitor
hooks register but never fire, and the once-a-second format expansion never
runs even with a control-mode client attached (verified 2026-10-25).
`bin/tmux-agent-monitors` detects the version and no-ops with a stderr note.

Primary path is now shell-driven: `preexec` in `packages/sh/zshrc` records
`@busy-since-<pane>` / `@busy-cmd-<pane>`, `precmd` hands the run to
`bin/tmux-agent-notify` when it exceeded `@agentic-notify-secs` (default 30).
Event driven, version independent, no polling. `bin/tmux-agent-notify` is the
single notifier for both paths: it reports only while the pane state is still
pending and clears that state when it reports, so the two paths cannot
announce the same run twice and the sweep no longer reports a still-running
pane as finished. The monitor path stays as the backstop for panes that go
idle without a shell hook and needs tmux HEAD
(`brew install --HEAD tmux`, next-3.9+).

---

## 2026-11-16

### nvim-scrollbar v1 → v2

v2 replaces v1 on `main` (petertriho/nvim-scrollbar#121) and rejects v1
option names outright. Both setup blocks were rewritten:
`lua/plugins/scrollbar.lua` (live, wired by `plugins.lua`'s
`safe('scrollbar')`) and the dormant copy in `legacy-lua-extracted.lua`
(nothing `dofile()`s it — kept in sync so it cannot become a trap).

| v1 | v2 |
|---|---|
| `handlers` | top-level `providers` (`cursor`/`diagnostic`/`search` default on) |
| `handle` | `scrollbar.thumb`; `color` → `highlight.bg` |
| `marks.<T>.color` | `marks.<T>.highlight.fg` |
| `folds = 1000` | `scrollbar.unit = "screenline"` (v2 has no line limit) |
| `show`, `show_in_active_only`, `max_lines` | inside the `scrollbar` block |
| `Scrollbar<Type>Handle` groups | `Scrollbar<Type>Thumb` (old names kept as aliases) |

Top level accepts only `set_highlights`, `exclude`, `providers`, `marks`,
`scrollbar`, `minimap`. Search marks are native in v2; nvim-hlslens stays
only for its own lens. Before 2026-11-16 the v2 code was on branch
`refactor/v2`, pinned via dein in `packages/vim/vimrc.bundles.local`
(`#{ rev: 'refactor/v2' }` — dein's key is `rev`, not `branch`) and
`nvim-pack-lock.json`; after that date the pin can be dropped. Plain `make`
in the dein checkout fails against Homebrew libgit2: switch branches with git
and re-sync dein's flat cache with
`rsync -a --exclude '.git' <repo>/ ~/.vim/bundle/.cache/init.vim/.dein/`
(**no** `--delete` — that cache merges every plugin's files).

---

## 2026-11-11

### vim-rooter: drop `package.json` as a root marker

Root detection is breadth-first, so the **nearest** ancestor wins. In a
monorepo/worktree (`~/development/nodejs/trm/old-changes`) the nested
`package.json` of `trm/old-changes/api` became the root, rooter `cd`'d there,
and the session's relative buffer paths compounded into `api/api/api/…` on
every save. `g:rooter_patterns` is now
`['.git','_darcs','.hg','.bzr','.svn','Makefile']`; `.git` matches a gitfile,
so worktrees still resolve to the worktree root. Also fixed
`g:rooter_silent_changetocwd` → `g:rooter_silent_chdir`.
`g:rooter_manual_only = 1` plus explicit once-only `Rooter` calls must stay
together — removing them reintroduces automatic project switching.

### p10k: fish-style path abbreviation

`POWERLEVEL9K_DIR_MAX_LENGTH=0` abbreviates every component to its shortest
unique prefix (`~/.dotfiles/p/sh`), last component full; the wizard default
was `80` (shorten only past 80 columns). p10k's `truncate_to_unique`
strategy *is* the fish algorithm, so no OMZ plugin is needed — upstream omz
dropped `plugins/omz`, and rendering `shrink-path` output through a custom
segment would lose the dir block, the git-root anchor and the 🔒 icon.

### yabai 7.3.1 → 7.3.3

Scripting-addition payload 2.1.38; digest pinned
`b2a70005031d50e42582a0f472dbda3504623e5c652e2fcacc080155ee9c63ee`.
Fixed: debugger-hosted apps could not be reached across spaces; stack
overflow past 32 windows (the 33rd window was written past the node's window
list, over the split ratio and insert state); insert feedback tied to the
wrong window; `rule --remove` reordering rules; clients that stop talking to
the daemon blocking all window management (now 1 s + length bounds);
event-queue wraparound; display-return layout loss; multi-message window
lists to the Dock.

---

## 2026-11-10

### tmux phone scoping frozen by user request

The zshrc takeover block attaches only when `SSH_CONNECTION` is set and sets
`clear-on-attach on` just before attaching, so Termius gets the alternate
screen and its own scrollbar stops tracking tmux paint frames. Local shells
reset the option to `off` before omz's plugin attaches, so kitty keeps the
primary screen. `TMUX_AUTO_ATTACH_OFF=1` opts a connection out entirely.

The client-attached monitor guard matches `*kitty*` in `client_termname` —
**not** RGB: 589b896's RGB guard matched every client, because the wildcard
in `terminal-features` grants RGB to all, and the live Termius client
verifiably attaches with RGB.

**Frozen**: do not change the clear-on-attach scoping or the client-attached
guard without an explicit request — breaking them re-creates the phone
"ascii garbage" bug.

---

## 2026-11-08

### fzf 0.75.0 config

The floor is 0.75.0 (Homebrew, verified 2026-11-08). What the config uses
from it:

- `{change,transform,bg-transform}-info-command`. A permanent
  `--info-command` is **not** set — it "runs synchronously and blocks the UI
  until completion", a shell spawn per keystroke. Instead `alt-i` switches
  the info line to `<counter> | pos <n>` (`FZF_INFO` + `FZF_POS`), `alt-u`
  restores the plain counter. Verified in tmux: baseline `3/3 +S` →
  alt-i `3/3 +S | pos 1` → alt-u `3/3 +S`.
- The `bg-` transform variants for the two label transforms and for Ctrl-T's
  `focus:+bg-transform-header`; the plain `transform-*` actions block the UI.
  The list label is on **`result-final`, not `result`**: `result` fires on
  every intermediate snapshot, so a slow producer spawns the transform dozens
  of times for a label that is overwritten unseen. Measured with a 50-item
  **pipe** producer: `result` fired 50 times, `result-final` once (a producer
  redirected to a file is read in one pass and shows no difference).
- `alt-u` binds `change-info-command:` with an **empty** value, which unsets
  the command; `change-info-command:echo $FZF_INFO` looks equivalent and is
  not — the command stays installed and keeps spawning a shell. Measured with
  a logging `$SHELL` wrapper: 0 spawns over 5 keystrokes after `alt-u`, 10
  with `echo $FZF_INFO`.
- **Bind bodies must be POSIX.** fzf runs them via `$SHELL -c`, so `[[ … ]]`
  breaks on dash (`[[: not found`). `[ … ]` and quoted `$FZF_QUERY` (an
  unquoted multi-word query becomes extra test operands). fzf substitutes
  `{}` as a single-quoted string, so a multi-word item stays one word.

Two 0.75 semantics changes that do not affect this config:
`transform-nth`/`transform-with-nth` no longer split output at the pipe, and
`change-nth`/`change-with-nth` now apply the value after the current one and
skip equal values.

The quoting trap in that file: `FZF_DEFAULT_OPTS` is a single-quoted shell
string ending in `.../fzf'"`. Swapping those two characters silently breaks
the export — zsh parses the option lines as commands and reports
`not valid in this context`, far from the cause.

`packages/fzf/check-fzf.sh` guards all of it: version floor, every option set
parsed through fzf itself (exit 2 on unknown option/action/key), presence of
the 0.75-only actions and events, and every transform body run under **both
bash and dash** requiring exit 0 and identical output — fzf's own parser
accepts `[[ … ]]` happily, so only running the body reveals it.

---

## 2026-11-05

### neovim keg deleted by brew's automatic cleanup

`brew install`/`upgrade` runs `==> Cleanup` automatically and deletes
superseded kegs. neovim's keg was a dependency install
(`installed_on_request: false`), got renamed `0.12.6_old` when a newer
version arrived, and was removed — nobody uninstalled anything. The nightly
is a symlinked keg (`/usr/local/Cellar/neovim/0.12.6` →
`~/.local/opt/nvim-nightly`), so the loss was total.

Fixes: `HOMEBREW_NO_INSTALL_CLEANUP=1` in `packages/sh/zshrc-darwin`;
install formulae as requested and keep them as top-level `Brewfile` entries so
brew's bookkeeping knows they are wanted. The nightly keg keeps brew's
reported version at the **last stable** (keg directory name, receipt's
`source.versions.stable` and the formula's stable must be the same string) and
`brew pin neovim` keeps `brew upgrade` from replacing the symlink with a
build. `packages/nvim/update-nightly.sh` refreshes it idempotently, including
`/usr/local/lib/nvim` — upstream builds the nightly with prefix `/usr/local`,
so nvim loads its tree-sitter parsers from there.

---

## 2026-10-27

### tmux pane-scrollbars: `auto-hide`

Re-enabled after the 10-25 OFF decision. The on/off flip-flop across sessions
was itself the "sometimes works" bug, so the value now lives in `tmux.conf`
(committed): `auto-hide`, right side, 2000 ms, themed colours. If Termius
shows rendering corruption while the bar draws, the revert is that single
line.

### workstation gotcha: `TMUX` holding a path

The automation shell can inherit `TMUX=/usr/local/bin/tmux` (a path, not a
socket spec). Every client call then tries to use the binary as a socket:
`error connecting to /usr/local/bin/tmux (Socket operation on non-socket)` —
the message names the socket path it tried, not the binary. Prefix calls with
`env -u TMUX`.

---

## 2026-10-25

### kitty shaders removed, native cursor trail kept

Custom Slang pipelines were tried and removed: the look was not worth it and
they replaced the native trail rendering. Native `cursor_trail 3` (decay
0.1 0.25, colour #676f7f) stays, with `scrollbar scrolled-or-hovered` and
`padding_fill_strategy neighboring_cell`. If revisited: the kitty-shaders
collection targets the git-master API (member usages such as
`cursor_trail_history_to` / `wrapped_time` do not exist on stable), and any
`cursor-trail-move` pipeline suppresses the native trail. A half-written
shader cache shows as ENOENT on `m_*_0.slang-module`; `rm -rf
~/Library/Caches/kitty/shaders` rebuilds it (moot while no `custom_shaders`
line is set).

### tmux agentic helpers re-enabled, auto-attach restored

Silence watchdog (prefix M, per-window opt-in) notifies only through
`bin/tmux-bell-notify`; program bells stay a visual tab marker. The
long-command finisher arms on client attach but only for desktop clients.
Auto-attach returned SSH-only (see 2026-11-10 for the frozen scoping).
Restored with the revert: `remain-on-exit`, prefix X (kill other panes),
copy-mode R (refresh-toggle). 3.8-only lines are gated on the option existing
so a 3.7 server loads the file without errors.

---

## 2026-10-23

### llvm: hollow keg → real build parked outside the Cellar

Homebrew's `rustc` links `/usr/local/opt/llvm/lib/libLLVM.23.1.dylib`; with a
hollow keg (no `lib/`) `rustc` aborted and every cargo build died at
`cargo fetch`. llvm@21's libs are not a substitute (ABI mismatch:
`Symbol not found: __ZN4llvm10PGOOptions…`), upstream publishes no macOS
x86_64 asset for 23.1.x, and llvm has no Intel bottle, so the only llvm here
is a source build (~54 min) kept forever.

The build lives in `~/.local/opt/llvm-builds/<version>`; brew's
`Cellar/llvm/<version>` is only a symlink, and
`/usr/local/lib/libLLVM-<major>.dylib` points at the current build. A failed
install's rollback is what deleted llvm@21's real build and left a dangling
symlink that made brew fail with
`Errno::EEXIST: File exists @ dir_s_mkdir - /usr/local/Cellar/llvm/23.1.4`.
Parking a build inside `Cellar/` — even in a dot-directory — breaks brew:
it enumerates every directory there as a formula name
(`Cellar/.llvm-builds` → `Error: crystal: No available formula with the name
'.llvm-builds'`).

`packages/llvm/park-llvm.sh` parks a new build and re-points the symlinks;
`check-llvm-keg.sh` verifies every build, restores a missing keg symlink and
the `libLLVM-<major>.dylib` link. Note `/usr/local/lib/libLLVM.dylib`
(unversioned) is rust's own bundled LLVM — a different file.

crystal's bootstrap needs `/usr/local/lib/libLLVM-23.dylib`: its build links
`-lLLVM-23` without a surviving `-L` to llvm's lib dir and fails with
`ld: library 'LLVM-23' not found`, while `/usr/local/lib` is in the search
list.

### platform guards verified

`check-llvm-keg.sh` and `park-llvm.sh` exit 0 with a clear "not applicable"
message when `uname` reports Linux or arm64, and the rest of the repo contains
no other Intel-only assumptions (`pk10.zsh` mentions "brew" only in perlbrew
comments; yabai's `session_restore.sh` puts both brew prefixes on PATH).

---

## 2026-10-21

### yabai LaunchAgents became repo-managed

Both agents were hand-made local files until this date, which is how yabai
ended up **not starting at login at all**. They are now
`packages/yabai/com.asmvik.yabai.plist` and
`packages/yabai/com.carakan.yabai-session.plist`, symlinked into
`~/Library/LaunchAgents/` by `install-darwin.yaml`.

Both agents launch **app bundles**, not the raw binary. macOS takes the Login
Items name from the launched executable (BTM `Name`), not from the launchd
label: the raw binary showed as "yabai", and the session agent — running
`/bin/sh session_restore.sh` — showed as "sh" with no description. The
bundles give proper names ("Yabai", "YabaiSessionRestore"), the icon, a
bundle identifier and `CFBundleGetInfoString`. macOS strips spaces from a
script's executable name, so the session row reads "YabaiSessionRestore"
regardless of spelling.

The daemon bundle's executable is an **unsigned wrapper** that execs
`/usr/local/bin/yabai`: with a symlink to the notarized binary, Login Items
showed the fork author's Developer ID ("Polina Haritonova") as the developer.
BTM caches the record and only watches `~/Library/LaunchAgents` for
*directory* events, so editing a plist behind its symlink does not
re-register: the symlink must be replaced (`rm` + `ln -s`) and the job
re-bootstrapped. Side effect of the wrapper: the process is named "Yabai", so
`pgrep -x yabai` no longer matches.

Logs moved to `~/.local/state/yabai/` — `/tmp` is wiped at reboot, which hid
the login failures.

### p10k: `context` removed

The tmux server was started over SSH, so panes inherit `SSH_CONNECTION`,
p10k takes its remote branch and printed `user@host` on every shell. The
element is `vcs`, not `gitstatus` (gitstatus is p10k's async backend behind
it); the backend only runs if the plugin is started **before**
`oh-my-zsh.sh` — see the block in `packages/sh/zshrc`. Daemon:
`~/.cache/gitstatus/gitstatusd-darwin-x86_64`, which must match the theme's
bundled gitstatus version (rebuild:
`powerlevel10k/gitstatus/build -w`, then copy `usrbin/gitstatusd` over it —
plain `make` fails against Homebrew libgit2 1.9). Without it the prompt
silently falls back to p10k's slow synchronous renderer.

### asdf: two versions on one line

`packages/asdf/tool-versions` reads `python 3.14.8 3.15.0`. asdf uses the
first version as the default and falls back to the others for binaries that
only exist there — that is how `python3.15` resolves to 3.15.0 while
`python3` stays 3.14.8, using asdf's own generated shim. brew's
`python@3.15` keg points at the same asdf install.

### network firewall

`proxy.golang.org` (and mirrors), `golang.org`, `crates.io` and
`static.crates.io` are unreachable; only `github.com`, release asset CDNs and
`registry.npmjs.org` respond. Go builds that fetch modules (gh) and Rust
builds (atuin) cannot be built from source here — use the official release
binary (procedure in the brew doc). Vendored Go builds (lazygit, omp, engram,
gentle-ai) and npm builds (pi-coding-agent) work. The firewall was later
lifted for one session, so gh/atuin did get real source builds.

---

## 2026-10-13

### mosh evaluated and rolled back

Termius's mosh client sends no terminal type in-band; mosh-server then clamps
its colour budget to 8 and Termius's repaint model loses scrollback.
Server-side fixes (PATH via zshenv, TERM wrapper, zshrc repair,
`env TERM=… -c 256`) cannot beat a broken client. Termius uses plain SSH.
The infra fixes from that hunt stayed: `~/.zshenv` exec-channel PATH and the
`~/.zprofile` login-env links.

---

## 2026-09 / 2026-10 — vim stack details

- **supra-vim's OmniComplete snippet** in `~/.supra-vim/.vimrc` (~line 339)
  writes the autocmd across several lines with `\` continuations, so Vim
  parses the *pattern* as `*if` and the command as a bare
  `setlocal omnifunc=syntaxcomplete#Complete`, then fires in non-modifiable
  buffers and raises `E21: Cannot make changes, 'modifiable' is off`.
  `packages/vim/vimrc.local` clears it (`augroup END` + `autocmd! FileType
  *if`) and installs a single-line version. Re-apply after any supra-vim
  bootstrap; any multi-line `:autocmd` with `\` continuations has the same
  failure mode — write it on one line.
- **Session store**: `tpope/vim-obsession` + `dhruvasagar/vim-prosession`
  write to `~/.vim/session/`, named by the cwd with `/` → `%`
  (`%Users%carakan%…`). Plugins are dein-managed under `~/.vim/bundle/repos/`
  (not `site/pack/`). prosession loads with
  `execute 'source' fnameescape(path)`; `fnameescape` escapes `%` as `\%`,
  so the load works, but a raw `nvim -S %Users%…` does **not** (E499).
- **mosh** post-mortem: the rollback removed `docs/mosh.md`; the reasoning is
  in git history. Nothing about Termius/mosh should be retried.

---

## Background: brew on Intel (implementation notes)

Tier 3, no bottles, everything compiles. The workaround that makes runtimes
usable is documented in `docs/brew-intel-symlink-workaround.md`: brew's kegs
for node/bun/python are **symlinks into `~/.asdf/installs/…`** with a copied
`INSTALL_RECEIPT.json` whose `source.versions.stable` matches the keg name
string exactly (revision suffix included). `brew info` then reports the
newer version without a build.

Revision bumps (`x.y.z` → `x.y.z_1`) are swaps, not builds: rename the keg
(or symlink), rewrite the receipt's `source.versions.stable`, repoint
`/usr/local/opt/<formula>` and the `/usr/local/bin` links. Done for node
(26.12.0), bun (1.4.3) and python@3.14 (3.14.8_3).

rust comes from the rustup toolchain
(`~/.rustup/toolchains/stable-x86_64-apple-darwin`), whose rustc is
self-contained (`@rpath/libLLVM.dylib`). To let a brew build use it,
temporarily point the rust keg's `bin/rustc` at the rustup binary (backup,
symlink, build, restore) — `RUSTC=…` does not survive brew's build sandbox.

asdf's python and brew's framework python disagree on paths: pip installs
brew's modules into `/usr/local/lib/python3.15/site-packages` while the
asdf-backed interpreter reads its own site-packages. Bridge them with a
`.pth` listing both directories (meson and anything else pip-installed needs
this).

Known broken state: `awscli`, `sphinx-doc`, `gobject-introspection` have no
binary and `meson` tracebacks — their site-packages were deleted by the
Oct-2026 python-keg swap. Reinstall them; it is not a python rebuild.

---
