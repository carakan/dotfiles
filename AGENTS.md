# AGENTS.md — dotfiles repo playbook

Standing rules and procedures for this machine. Start here, don't re-derive.

**History, rationale, measurements and implementation specs live in
[`CHANGELOG.md`](CHANGELOG.md).** This file says what to do; the changelog says
how the current state was reached and how each fix works. When a rule below
looks arbitrary, the changelog has the incident behind it.

## 0. Git policy — NEVER commit automatically

- **Do not run `git commit` without the user's explicit approval, per
  change.** Edit files → show `git status` / `git diff` → let the user commit.
  Stage only the paths the user names.
- `git reset --soft|--mixed` to un-commit my own local commits is expected
  when asked; never rewrite pushed history.

## 0b. Change tracking — every tweak lives in this repo

- The tracked artifact lives in the repo; machine state is a **symlink** to it
  (`packages/<tool>/<config>` → `$HOME`) or a copy produced by a tracked
  script. A hand-edited file in `$HOME` or a one-off `sed` on a system file is
  an uncounted change: it cannot be reviewed, and dotbot will overwrite it.
- Behavioural change → an executable, idempotent script in the repo
  (`packages/<tool>/<name>.sh`, documented in its header). Never "run this
  once by hand".
- Anything outside `$HOME` (system file, keg, LaunchAgent, `/etc`) needs
  **both** an idempotent script that applies it **and** prose saying what it
  patches, why, and how to verify.
- Verification must be reproducible from the repo (a check script, a config
  load, a command whose output proves it) — not the agent's memory.
- A revert must be recorded too, so the repo never claims a state the machine
  no longer has.
- If a change cannot be expressed as a tracked artifact, say so instead of
  leaving the machine in a state the repo does not describe.

## 1. Runtime tooling policy (brew vs asdf)

- **Intel x86_64 macOS → Homebrew is Tier 3**: no bottles, every formula
  upgrade compiles. Small CLI tools are fine; big runtimes are not.
- **Runtimes belong to asdf, never brew** (nodejs, bun, python). **rust**
  comes from the rustup toolchain, never asdf, never brew.
  `~/.tool-versions` is the source of truth (asdf 0.20: `asdf set -u <tool>
  <version>`; there is no `asdf global`). Resolution: nearest
  `.tool-versions` walking up wins, `ASDF_<TOOL>_VERSION` beats both, several
  versions on one line are **fallbacks** (first installed wins). A pin to an
  uninstalled version (`asdf current <tool>` → `false`) makes every shim of
  that tool fail — delete the dead pin, do not build it (Python 2.7 cannot
  build on macOS 15+).
  Upgrade: check `asdf list <tool>` first (the version may already exist) →
  `asdf install <tool> <ver>` → `asdf set -u` → `asdf reshim <tool>`.
- Brew kegs for runtimes are **symlinks into `~/.asdf/installs/…`** with a
  copied `INSTALL_RECEIPT.json` whose `source.versions.stable` matches the keg
  name exactly (revision suffix included). Procedure and traps:
  `docs/brew-intel-symlink-workaround.md`. Revision bumps (`x.y.z_1`) are
  swaps — rename the keg/symlink, rewrite the receipt, repoint
  `/usr/local/opt/<formula>` and the `/usr/local/bin` links — never builds.
- **neovim is the nightly, symlinked into brew, pinned.** Keg
  `/usr/local/Cellar/neovim/0.12.6` → `~/.local/opt/nvim-nightly`; brew still
  reports the last stable because keg name, receipt and formula stable must be
  one string. Source: `github.com/neovim/neovim/releases/tag/nightly`.
  Refresh with `packages/nvim/update-nightly.sh`, which also rewires
  `/usr/local/opt/neovim`, `/usr/local/bin/nvim` and `/usr/local/lib/nvim`
  (upstream builds the nightly with prefix `/usr/local`, so the parsers load
  from there).
  `brew pin neovim`. `brew info neovim` fails with "linked/neovim is not
  inside a keg" — harmless. Never compile neovim.
- **Never run `brew cleanup`, and never let brew run one.** (`brew cleanup
  --purge` does not exist; plain `brew cleanup <formula>` drops old kegs.)
  `HOMEBREW_NO_INSTALL_CLEANUP=1` is set in `packages/sh/zshrc-darwin`.
  Install formulae as *requested* and keep them as top-level `Brewfile`
  entries, or brew's bookkeeping treats them as disposable.
- **llvm is compiled once and never deleted.** Homebrew has no Intel bottle
  and upstream ships no macOS x86_64 build. The real build lives in
  `~/.local/opt/llvm-builds/<version>`; `Cellar/llvm/<version>` is only a
  symlink, and `/usr/local/lib/libLLVM-<major>.dylib` points at the current
  build. **Never delete a build, never park one inside `Cellar/`** (brew reads
  every directory there as a formula name), and do not let a failed install's
  rollback replace the build with a real directory.
  `packages/llvm/check-llvm-keg.sh` verifies and repairs the links (exit 0 =
  safe); `packages/llvm/park-llvm.sh` parks a new build. Note
  `/usr/local/lib/libLLVM.dylib` (unversioned) is rust's own LLVM.
- **crystal's bootstrap needs `/usr/local/lib/libLLVM-<major>.dylib`**
  (its build links `-lLLVM-<major>` without a surviving `-L`); the check
  script maintains it.
- Small tools upgrade via brew and build from source on purpose (direnv, git,
  engram). `brew pin` blocks dependent installs — runtimes stay unpinned.
  engram = `gentleman-programming/tap/engram` (formula and cask share the
  name, use the full tap name). "Untrusted tap" warnings for `carakan/local`
  and `jstkdng/programs` are noise.
- **Network firewall:** `proxy.golang.org`, `golang.org`, `crates.io`,
  `static.crates.io` are unreachable; only `github.com`, release CDNs and
  `registry.npmjs.org` answer. Go module builds and Rust builds cannot compile
  here — use the official release binary (brew doc). Vendored Go and npm
  builds work.
- Known broken: `sphinx-doc`, `gobject-introspection` (no binary),
  `meson` tracebacks — site-packages lost in the python-keg swap. Reinstall;
  not a python rebuild. `awscli` builds from source on Tier 3; if `brew
  reinstall awscli` fails in `_awscrt` (missing `libaws-c-auth.1.0.dylib`,
  undeclared `aws_event_loop_group_new_static_default`), upgrade its CRT deps
  first (`brew upgrade aws-c-io aws-c-common aws-c-auth s2n`), then reinstall.
- asdf's python and brew's framework python disagree on paths: bridge with a
  `.pth` in the asdf install's site-packages listing both directories.

## 2. asdf gotchas

- Shims (`~/.asdf/shims`) are first on PATH and shadow `/usr/local/bin`. An
  orphan shim silently overrides brew binaries: delete that shim + `hash -r`.
- `asdf reshim <plugin>` after touching versions.
- `asdf uninstall` takes one version per call; loop for multiples.
- Never purge old asdf versions wholesale — projects pin them locally.

## 3. Dotfiles conventions

- Layout: `packages/<tool>/<config>` symlinked into `$HOME` (e.g.
  `~/.config/kitty` → `packages/kitty`, `~/.tmux.conf` → `packages/tmux/tmux.conf`). Absolute paths
  (`/Users/carakan/.dotfiles/packages/...`) inside configs are the norm.
- **Brewfile discipline**: anything intentionally installed outside brew gets
  a comment in `Brewfile` explaining why, so `brew bundle` never resurrects
  it. Currently yabai (manual, see §4).
- LaunchAgents: plists in `packages/<tool>/`, symlinked into
  `~/Library/LaunchAgents/` by `install-darwin.yaml`. Any script they call
  must set its own PATH (`/usr/local/bin` first) — launchd gives a bare
  `/usr/bin:/bin`.
- Work products (docs, scripts) belong in this repo, not scattered in `$HOME`.

## 4. yabai / skhd

- **Manual install, checksummed**, at `/usr/local/bin/yabai`; brew must not
  own it. Installed: **v7.11.1**, sha256
  `17f1bee9b64873d63de55af84e8cd0a163091fbc1aca7c9fe933d1e9734dc984`,
  scripting-addition payload **2.1.41** (unchanged from 7.11.0; 7.11.1 adds
  macOS 27.3 all-apps Accessibility check + managed-window registration fix).
- **Upgrade procedure** (root step included, order matters):
  1. download the release tarball + `.sha256`, verify it, and cross-check the
     inner binary against the digest GitHub reports for the bare `yabai` asset;
  2. copy the old binary to `~/.local/state/yabai/yabai-v<old>.bak`;
     `install -m 755` the new one;
  3. rewrite the digest in `/etc/sudoers.d/yabai` — the rule pins
     `sha256:<digest> /usr/local/bin/yabai --load-sa`, mode 640;
  4. bump `CFBundleVersion`/`CFBundleShortVersionString` in
     `packages/yabai/Yabai.app/Contents/Info.plist`, replace the agent symlink
     (`rm` + `ln -s`) and `launchctl bootout` + `bootstrap` the job;
  5. `yabairc` runs `--load-sa` itself on start, installing the payload.
  Do **not** restart the daemon before step 3: `--load-sa` cannot prompt
  without a TTY, the SA then never loads, no window events fire and the
  window manager is dead.
  Restart without touching the plist:
  `launchctl kickstart -k gui/501/com.asmvik.yabai`; verify with
  `sudo /usr/local/bin/yabai --load-sa` and the socket file. On an
  already-injected Dock, `--load-sa` can exit 1 silently (handshake EOF) even
  though the payload is alive — prove it with the live signal test below.
- **The SA is required.** Without it `window_created` / `window_focused` /
  `application_*` never fire (borders freeze), and window opacity, shadows
  and mouse handling stop working. Two hard requirements: the NOPASSWD rule
  above, and SIP's Filesystem Protections **and** Debugging Restrictions
  disabled (`csrutil disable --no-debugger --no-filesystem`, Recovery-only,
  keeping `--no-restricted --no-unsigned`) — the fork checks
  `CSR_ALLOW_UNRESTRICTED_FS` and `CSR_ALLOW_TASK_FOR_PID` and refuses
  otherwise. The SA also gates `normal_window_opacity`,
  `mouse_modifier`/`mouse_action1`/`mouse_action2`/`mouse_drop_action` and
  `window_shadow`. Socket: `/tmp/yabai-sa_<username>.socket` (named after the
  user, e.g. `/tmp/yabai-sa_carakan.socket`) — missing means the SA is dead. `yabairc`
  re-arms it on `dock_did_restart`.
- **SA liveness check — the socket mtime lies.** The SA is injected into the
  **Dock** process, and the Dock holds `/tmp/yabai-sa_<user>.socket` for as
  long as *it* lives. Restarting yabai does **not** recreate that socket, so
  its timestamp still shows the injection time (e.g. 08:29 long after a
  16:00 daemon restart) — a stale mtime is normal, not a dead SA. Check who
  holds it instead (`lsof -U | grep yabai-sa` → the holder must be `Dock`),
  and prove events really flow with a live test:
  `yabai -m signal --add event=window_focused label=sa_test action="sh -c 'echo fired >> /tmp/sa_test.log'"`,
  focus another managed window (`yabai -m window --focus <id>`), then check
  the log and clean up with `yabai -m signal --remove <index>` (removal by
  index; removing by label leaves an empty-labelled entry behind).
- **Both LaunchAgents are repo-managed** and launch app bundles
  (`packages/yabai/Yabai.app`, `packages/yabai/YabaiSessionRestore.app`), never
  the raw binary: macOS takes
  the Login Items name from the launched executable. The daemon launcher is
  an unsigned wrapper that execs `/usr/local/bin/yabai`, so the row shows no
  developer. BTM caches the row per `~/Library/LaunchAgents` directory event —
  after editing a plist, replace the symlink and re-bootstrap, or the old name
  sticks. Process is named "Yabai" (`pgrep -x yabai` does not match).
  The daemon agent is `KeepAlive true` so a clean exit at login restarts it.
- Logs: `~/.local/state/yabai/yabai.err.log` (never `/tmp` — wiped at boot).
- `packages/yabai/session_restore.sh` is the safety net: after 20 s without a socket it
  re-enables and bootstraps `com.asmvik.yabai`, then waits up to 5 min. Exit
  1 = yabai itself never came up.
- Configs: `packages/yabai/yabairc` (spaces, rules, border signal via
  `packages/yabai/update_border_color.sh`, SA reload)
  and `packages/yabai/skhdrc`. Space labels and display assignments go
  through `space_label` / `space_to_display`, which skip no-op calls; keep new
  lines on those helpers so a clean login writes nothing to the error log.
- **skhd's LaunchAgent is local, not repo-managed**
  (`~/Library/LaunchAgents/com.koekeishiya.skhd.plist`) and runs
  `~/.config/skhd/skhd-launch.sh`, which retries in a loop (skhd 0.3.9 aborts
  when another app holds SecureEventInput). Its Login Items row reads
  "skhd-launch" — **never delete it**: skhd runs every yabai shortcut. If
  shortcuts stop, check `pgrep -fl skhd` first.
- Workspace sessions: `ctrl+alt-s` saves to
  `~/.local/state/yabai/session.json`, `ctrl+alt-r` re-applies,
  `com.carakan.yabai-session` loads it once at login. Log:
  `~/.local/state/yabai/restore.log`.

## 5. Terminal stack

- **Font: Maple Mono NFMT** (`MapleMono-NFMT-{Light,Bold,LightItalic,BoldItalic}`).
  NFMT = NFM (Nerd Font icons normalised to one cell) with the icons stretched
  vertically to cap height, produced by `packages/fonts/nfmt-icon-scale.py`.
  The stock NFM and NF families stay installed for rollback.
  `kitty.conf` sets `font_features` per **PostScript name**:
  `+calt +zero +cv01 +cv02 +cv03 +cv04 +cv10 +cv64 +cv67 +ss04 +ss05`. Do not
  add `onum` (the font has no such feature) and do not pair `cv64` with
  `ss02` (cv wins) or `cv69` with `cv01` (same glyph). `narrow_symbols` must
  keep the whole NF private-use area at one cell; there is deliberately **no
  `symbol_map`** — every NF codepoint is in the primary face, and a symbol
  face is what made icons render at two sizes.
- **kitty 0.51.0** (`packages/kitty/kitty.conf`): scrollbar
  scrolled-or-hovered, `padding_fill_strategy neighboring_cell`, native
  `cursor_trail 3`. No `custom_shaders` — shader pipelines were removed and
  must not be re-added casually. Remote control is
  `allow_remote_control socket-only` + `listen_on unix:kitty-{kitty_pid}`
  (per-instance socket; `socket-only` denies TTY requests). `listen_on` is
  **not reloadable** — it applies on the next kitty start. Launch task windows
  with an explicit command (`kitty @ launch --type=window -- <cmd>`); a bare
  shell lets the omz tmux plugin steal the session.
- **fzf ≥ 0.75.0** (`packages/sh/fzf.zsh`): the info line is an opt-in toggle
  (`alt-i` / `alt-u`), never a permanent `--info-command`; label transforms
  use the `bg-` variants and the list label sits on `result-final`. Bind
  bodies must be **POSIX** (`$SHELL -c`, dash-safe: `[ … ]`, quoted
  `$FZF_QUERY`). `--border` and `--popup` must never both be set (every picker
  dies silently). Keep the `FZF_DEFAULT_OPTS` terminator byte-exact.
  Run `packages/fzf/check-fzf.sh` after any fzf upgrade or bind edit: its
  action/event probes ask fzf's own parser in `--filter` mode (an interactive
  probe without a tty exits 2 even for a bind fzf accepts — that bug produced
  7 false failures) and carry negative controls, so a failing `probe control`
  line means the probe is blind, not that the config is wrong.
- **zsh**: the ghost-text autosuggestions are **zsh-autosuggestions**, sourced
  **after** zsh-patina in `packages/sh/zshrc` — patina repaints the line and
  erases the ghost text, and omz's plugin order cannot express this, so on
  Darwin it is sourced by hand at the end of the file and the `ZSH_AUTOSUGGEST_*`
  exports at the top drive it. **deja is dead here** (2026-12-04): its 0.4.2
  release binary — the newest upstream has — cannot be loaded by dyld on
  macOS 26 (`__DATA_CONST segment missing SG_READ_ONLY flag`, exit 134), and
  Homebrew 7.0.17 refuses to load its tap, so there is no upgrade path; the
  keg stays installed and nothing sources it. p10k theme `packages/sh/pk10.zsh`
  (symlinked to `~/.p10k.zsh`): no `context` element, element is `vcs`, and the
  gitstatus plugin must start **before** `oh-my-zsh.sh`;
  `POWERLEVEL9K_DIR_MAX_LENGTH=0` (fish-style shortening).
  **Updating the stack:** oh-my-zsh has no tagged releases — `master` is the
  release, so `git -C ~/.oh-my-zsh pull --ff-only` is the update. The
  third-party clones under `~/.oh-my-zsh/custom/{plugins,themes}` are pulled
  the same way (zsh-completions, zsh-syntax-highlighting, zsh-autosuggestions,
  alias-tips, powerlevel10k, zsh-autocomplete). Nothing here is managed by the
  repo, so
  a bump is machine state only — but if the **gitstatus daemon** in
  `~/.cache/gitstatus/` ever stops matching p10k's
  `gitstatus/usrbin/gitstatusd` (compare sha256), copy it over or the prompt
  silently loses its git status.
- **tmux** (`packages/tmux/tmux.conf`, symlinked live): the long-command
  finisher is **shell-only** — `packages/sh/zshrc` sources
  `bin/tmux-agent-hooks`, whose `preexec`/`precmd` hooks call
  `bin/tmux-agent-notify` for runs >= `@agentic-notify-secs` (default 30).
  Never re-add a tmux monitor path without first proving on the running tmux
  that a `set-hook -B` subscription actually fires: 3.8 registers them and
  never fires them (re-verified 2026-11-22 at global, session and pane
  scope), and the deleted `tmux-agent-{monitors,start,done}` existed only to
  work around that. There is no tmux-side run state: the `@busy-*` pane
  options are gone, so nothing can go stale. The silence watchdog does not
  use monitors. `pane-scrollbars` is `auto-hide`; revert that one line if
  Termius shows corruption. **FROZEN by the user**: never touch the zshrc
  clear-on-attach scoping without an explicit request — breaking it
  re-creates the phone "ascii garbage" bug. 3.8-only lines stay gated on the
  option existing.
- **`packages/sh/zshenv` → `~/.zshenv`** is the only file sshd exec channels
  source; it puts `/usr/local/bin` and `~/.local/bin` on PATH. Non-negotiable.
  `packages/sh/profile` → both `~/.profile` and `~/.zprofile`.
- **Mobile/Termius**: plain SSH. Auto-attach is SSH-only
  (`SSH_CONNECTION`): the takeover block does `attach -d` onto
  `$TMUX_AUTO_SESSION` (default `main`), desk↔phone swap semantics.
  `TMUX_AUTO_ATTACH_OFF=1` opts a connection out. ANSI half-block art
  only, no pixel protocols; `bin/clipcopy` is the tmux↔system clipboard sink.
- **mosh is forbidden with Termius** — the client sends no terminal type,
  mosh-server clamps to 8 colours and loses scrollback. Do not retry.
- **delta 0.25.0 + lazygit 0.68.0** (`packages/git/gitconfig`,
  `packages/lazygit/config.yml`, `packages/delta/themes.gitconfig`): delta is
  git's pager via `--features=lazygit-carakan`, the only locally defined theme.
  lazygit ignores unknown features silently, so a typo there downgrades the
  renderer without an error. Renderers template `--{{colorScheme}}` and gate
  `--side-by-side` on `{{if gt .width 140}}`. `[delta] hyperlinks = true`.
  `git.diffContextSize: 1` mirrors `[diff] context = 1`.
  **delta's TUI is on** (delta >= 0.22): `[pager] diff/show/log = delta --tui`
  plus `[sequence] editor = delta --tui sequence-editor`, so `git diff`,
  `git show`, `git log` and `git rebase -i` open the interactive client (gitu).
  Its settings live in `[delta]` — a `[delta-tui]` section is now a hard error
  — and `commit-regex` must match the first line of the `[pretty]`
  commit formats, or the TUI cannot split the log into per-commit stops.
  Keep the theme's styles in the theme: anything set in `[delta]` wins over
  every feature, so `file-style` or `commit-decoration-style` there would
  override `lazygit-carakan`. The `diffstat` keyword of `file-style` is
  TUI-only (plain delta ignores it) and belongs in neither the theme nor
  `[delta]` — in the theme it would change lazygit's diff pane. In 0.24+
  the `diffstat` keyword in `file-style` is an error; use
  `file-folded-style = file-style` for the folded-file row instead.
  `delta` 0.24 added `delta cat`, `delta rgi` (`rgi-editor` points at nvim),
  comment threads/GitHub review in the TUI, and `[delta "dark"]`/
  `[delta "light"]` mode features; 0.25 opens the TUI when `delta` runs with
  no arguments in a repo and marks LF/CRLF changes automatically.
  `packages/git/gitconfig` also carries a commented **layout cookbook**:
  every delta option that changes the diff layout, one alternative value
  per line, to A/B on top of the theme — uncomment one line at a time.
- **lazygit 0.68.0 options** (`packages/lazygit/config.yml`; installed via
  brew, so `brew upgrade lazygit` is the update path): `update.days: 0` turns
  lazygit's own update checker off (manual check stays on `u` in status);
  `git.skipHookPrefixes` (array; replaced the `skipHookPrefix` string) skips
  pre-commit hooks for `WIP`/`fixup!`/`squash!`/`amend!` — the first entry
  backs `w` "commit without pre-commit hook"; new line-blame keybindings are
  `keybinding.main.showOriginOfLine: <enter>` (diff view: jump to the commit
  that last changed a `-`/context line) with universal `jumpBack`/`jumpForward`
  on `<alt+left>`/`<alt+right>` (or `<alt+b>`/`<alt+f>`) and `showCommitMessage`
  on `u` (popup the commit message over the diff). 0.68 removed
  `gui.sidePanelWidth` (use `expandedSidePanelWeight`) and the `default`
  value of `git.log.order`. The commits panel is configured as a whole-repo
  graph: `git.log.showWholeGraph: true` (equivalent to `git log --all`, so
  local/remote branches, tags and `refs/stash` appear with their connections),
  `showGraph: always`, `order: topo-order`; `gui.commitGraphStyle: auto`
  selects the detailed Nerd Font glyphs in kitty. `--all` includes only the
  current `refs/stash` tip, not older `stash@{N}` entries; the Stash panel is
  the full list, and the second `allBranchesLogCmds` entry (cycled with
  `a`/`A` in the status panel) adds `--reflog` for older stash commits.
  Delta is a diff renderer, not a lane-graph UI; only lazygit draws the
  Fork-style graph. Theme: `gui.theme.branchColorPatterns` colors branch
  names in branches/remotes/status using bare branch names (`^main_ubuntu$`,
  `^ubuntu$`, `^mauin$`, `^new_ubuntu$`, `^nvim-native-lsp$`; current
  `master` cream — the Remotes panel passes branch names without the
  `origin/` prefix); `showBranchCommitHash` and
  `showDivergenceFromBaseBranch: arrowAndNumber` add hash/ahead-behind to the
  branches panel. `branchLogCmd` runs `packages/lazygit/branch-log.sh
  {{branchName}}`: `git log --graph --color=always --abbrev-commit --decorate
  --date=relative --format=format:'%C(bold blue)%h%C(reset) - %C(bold
  green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)- %an%C(reset)%C(auto)%d%C(reset)'
  --all <branch> --` piped through awk. Dynamically per selected branch, it
  computes `git rev-list --abbrev-commit --all --not <branch>` (commits from
  other branches not merged into the selected branch) and dims those commit
  rows (hash/date/subject -> `\033[2;...`), while selected-branch commits
  stay normal. `--all` keeps all local/remote branches and merge lanes in the
  graph even when the selected branch's recent history is linear. It drives
  the `[0] Log`
  preview for local branches, remotes and tags (lazygit only applies its own
  diffRenderer to the local branches tab; `delta --tui` cannot run inside
  lazygit's captured main pane). The native
  `[4] Commits` list uses lazygit's internal detailed graph/icons; pressing
  `<enter>` on a branch/remote/tag opens the native `Commits (<ref>)`
  subcommits list with that exact rendering.
  LazyGit colors commit graph lines by **author**, not branch
  (0.68 `authors.AuthorStyle`), so with the single-author wildcard `*: cyan`
  every branch's commit lane stays cyan — per-branch commit-row colors are
  not supported; only branch labels/branch panels are colored.
  Fork-like tuning adapted from Axlefublr's `lazygit.yml`
  (`Axlefublr/dotfiles@0808008e`): compact commit rows (`commitAuthorLongLength:
  9`, `commitHashLength: 4`, `timeFormat: "06.01.02"`,
  `shortTimeFormat: "15:04"`), `scrollHeight: 10`,
  `scrollPastBottom: false`, `shrinkSidePanelsToContent: true`,
  `showRootItemInFileTree: false`, `statusPanelView: allBranchesLog`,
  `skipAmendWarning` + `skipRewordInEditorWarning` only (discard, stash and
  no-staged warnings stay on), `git.diffContextSize: 1` (matches git
  `diff.context`), and `git.merging.manualCommit: true`. A short keybinding
  guide lives at `packages/lazygit/README.md`.
- **lazygit-ai is read-only by construction** (`bin/lazygit-ai`,
  `packages/lazygit/prompt`, `packages/lazygit/check-lazygit-ai.sh`): the
  staged diff never goes to the model. The script writes `DIGEST` (recent
  subjects, one row per file, the start of every patch, kept to one
  300-line read) plus one `NNNN.patch` per file into a private temp
  directory and starts `omp --mode rpc` there with
  `--no-tools --tools read,grep,glob`. Never add `bash`, `edit` or `write`
  to that list - a local model running from inside lazygit must not be able
  to touch the index - and never pass diff text on argv or stdin again.
  Keep the run on RPC, not `omp -p`: the script counts finished tool calls
  and aborts the turn past five (`LAZYGIT_AI_MAX_READS`), because this
  model does not stop on its own. Keep the omp overlay
  (`compaction.thresholdTokens: 22000`, `keepRecentTokens: 4000`): with
  omp's defaults a 32k window compacts at about 16k tokens, reclaims
  nothing, and the agent loops. Keep diff lines cut at 500 characters and
  the digest on one page - the model never asked for a second. The default
  model is whatever llama-server serves at `LAZYGIT_AI_URL` (ToshLLM,
  :8080); `LAZYGIT_AI_MODEL=provider/id` selects any model omp knows
  instead. Run the check script after any edit to the script or the prompt;
  it needs no model.

## 5b. Neovim / vim

- **nvim-scrollbar is v2** (v1 option names are rejected). Live setup:
  `lua/plugins/scrollbar.lua`, wired by `plugins.lua`'s `safe('scrollbar')`;
  the dormant copy in `legacy-lua-extracted.lua` must stay in sync. The v1→v2
  option mapping is in `CHANGELOG.md` (2026-11-16). Do not remove the plugin:
  this nvim build has no `+scrollbar` and tmux draws no scroll indicator.
- **supra-vim's OmniComplete autocmd is broken** — `packages/vim/vimrc.local`
  clears it and installs a one-line replacement that also checks
  `&modifiable`. Any multi-line `:autocmd` with `\` continuations must be
  written on one line.
- **vim-rooter**: `g:rooter_patterns` excludes `package.json` (nearest
  ancestor wins; a nested package.json hijacked the root and compounded
  session paths). Keep `g:rooter_silent_chdir` (not `…changetocwd`) and
  `g:rooter_manual_only` together with the explicit once-only `Rooter` calls.
- **Sessions live in `~/.vim/session/`, not the repo**: `~/.vimrc` →
  `~/.supra-vim/.vimrc` → `~/.vimrc.local` → `packages/vim/vimrc.local`.
  `packages/nvim/` is the not-yet-applied 0.10→0.13 migration, not what runs;
  `packages/nvim/FLIP.md` phase 5 would delete the session store.

## 6. Recipes

### Update a small CLI tool
`brew update && brew upgrade --formula <tool>` — source build expected; verify
with `brew list --versions` and run the binary.

### Update node/python
asdf path (§1). Never `brew upgrade` them. If a keg symlink must track the new
version, follow `docs/brew-intel-symlink-workaround.md`.

### Update llvm
`brew install llvm` (~54 min) → `packages/llvm/park-llvm.sh` →
`packages/llvm/check-llvm-keg.sh`. Older builds stay parked and keep their
`Cellar/llvm/<version>` symlink. Never let brew rebuild llvm to "fix" a
missing keg — repair the symlink.

### App "damaged / can't be opened"
`xattr <app>` → `xattr -dr com.apple.quarantine <app>` → `codesign -vv --deep`.
Quarantined **and** unsigned binaries get SIGKILLed (exit 137, no output);
adhoc-sign with `codesign --force --sign - <bin>`. If the seal is broken by
injected files, the app is tampered — report it, do not re-sign.

### New LaunchAgent
Script in `packages/<tool>/` with its own PATH, plist in
`packages/<tool>/` symlinked into `~/Library/LaunchAgents`, log to a stable
file under `~/.local/state/`, then
`launchctl bootstrap gui/501 ~/Library/LaunchAgents/<label>.plist`.

## 7. Platform scope (read before porting)

This is an Intel macOS configuration, but the configs are cross-platform: the
machine-specific parts are isolated and inert elsewhere.

| Piece | Where | Scope |
|---|---|---|
| `install-darwin.yaml` / `install-linux.yaml` | repo root | chosen by `./install` via `uname -s` |
| `packages/llvm/*.sh` (`.llvm-builds` scheme) | `packages/llvm/` | Intel macOS only — scripts gate on `uname`, exit 0 elsewhere |
| `packages/yabai/`, `packages/karabiner/`, `packages/macos/`, `packages/iterm/` | `packages/` | macOS only |
| `bin/ubuntu_clean_rocm.sh` | `bin/` | Linux only |
| asdf ↔ brew keg symlinks | `docs/brew-intel-symlink-workaround.md` | Intel-only workaround; Apple Silicon and Linux use their package managers |
| parked llvm builds | `~/.local/opt/llvm-builds/` | Intel-only (no bottles, no upstream x86_64 prebuilt) |

Rules:

- **Never hardcode `/usr/local` or `x86_64`** — read `brew --prefix`
  (`/usr/local` on Intel, `/opt/homebrew` on Apple Silicon) and gate on
  `uname -s` / `uname -m`.
- Put the guard in the script that needs it, and make "not applicable" exit
  **0**.
- Platform-specific config stays in `packages/<tool>/` or the
  `install-<os>.yaml` files, never in a shared config.
- **`packages/macos/macos.sh` is a Tahoe (26.x) script.** After a macOS upgrade,
  re-check its keys before trusting it: a key with no reader left is an inert
  write, not a broken machine, and it silently reverts the setting. The method
  and the 2026-12-05 findings are in `CHANGELOG.md`; the short version is grep
  the literal key across `/System/Library`, `/System/Applications`,
  `/Applications`, `/usr/libexec`, `/usr/sbin` **and** the dyld shared cache
  (`/System/Volumes/Preboot/Cryptexes/OS/System/Library/dyld/dyld_shared_cache_*`)
  — the on-disk app binaries are stubs, the cache holds the real code. Two
  traps: `grep -o` with an alternation reports the shortest match, so a shorter
  key hides a longer one (`autohide` hides `autohide-delay`), and a key can be
  composed at runtime (`NSStatusItem Visible <module>`), so a missing literal
  is not proof on its own.

## 8. Local model server (ToshLLM)

- The local model server is the llama-server bundled with ToshLLM
  (`/Applications/ToshLLM.app/Contents/Resources/bin/llama-server`, build
  b13071) on `127.0.0.1:8080`; its API key is in `~/.config/toshllm/api-key`
  (`TOSHLLM_API_KEY` overrides it). `bin/lazygit-ai` talks to it.
- Engine profiles live in the app's defaults domain `dev.engel.toshllm` (key
  `multiServerProfiles` since app 0.89.0 - the older `profiles` key is
  ignored, so a profile written there disappears silently; the value is a
  JSON array). The repo copy is
  `packages/toshllm/profiles/<name>.json`; install it with
  `packages/toshllm/install-profile.sh` (idempotent, detects the key the
  installed app uses, backs the plist up to `~/.local/state/toshllm/`).
  **The app reads its defaults at launch**:
  restart ToshLLM *and* restart the engine - the command line is built when
  the engine starts - for a profile to take effect. Install *after* quitting
  the app: it caches its defaults in memory and writes them back on quit.
- `packages/toshllm/profiles/qwen4.json` is the tuned profile for the local
  Qwen4-35B-A3B (MoE): the 12 GB sparse `per_layer_token_embd` table is
  pinned to CPU, the experts live in VRAM (`ncmoe 24` + `--moe-cache-mib`),
  the RAM prompt cache is back on and MTP drafts use `greedy`. It runs with a
  **128k context** (`ctx 131072`): the GGUF declares 1M native and the hybrid
  KV costs ~5.4 KB/token, so the window is nearly free. The reasoning and the
  measurements behind every value are in `CHANGELOG.md` 2026-12-08.
- Measured with that profile at 128k: decode **32.0 tok/s**, prefill **481 tok/s**
  at 8.7k ctx, **372 tok/s** at 30k and **273 tok/s** for a 123k-token prompt
  (452 s, the window is real). The 13-task suite lands on 11-13/13 depending
  on the run - MTP makes temp-0 output nondeterministic, so one low pass is
  not a regression. A number only means something after a restart + re-bench.
- **The `qwen4` profile pins `--chat-template-file
  /Users/carakan/.dotfiles/packages/toshllm/templates/qwen4.jinja` on
  purpose.** That file is the vendor's own Qwen4 template (extracted from the
  GGUF) with four documented changes - its header lists them: no
  "Reasoning effort is set to off." notice, the empty think block closed as
  `<think>\n\n</think>\n\n`, JSON-string tool arguments rendered instead
  of raising, and conflicting thinking settings resolved instead of raised
  (the vendor template raises, and llama.cpp turns that into an HTTP 500 for
  every request that carries a `reasoning_effort` while the server runs
  with `--reasoning off`). The model's *embedded* template makes llama.cpp
  inject that notice and the model then answers in a chatty, markdown-flavoured
  way (strict tasks fail every time); the pinned one scores 13/13 on the
  strict-format suite. Traps: a per-request `chat_template` is **ignored** by
  this llama.cpp build, so templates can only be A/B'd by restarting the
  server (the template is read when the engine starts, so a template edit
  needs an engine restart); the pinned path applies to whatever model the
  profile loads, so
  re-check it after a model swap; and the app writes its cached defaults back
  on quit - install a profile *after* quitting the app, then relaunch it.
- **The `qwen4` profile runs llama.cpp's Dynamic MoE** (`--dynamic-moe on` in
  `extraArgs`, and the profile also sets the app's *own* switch -
  `autoKVMode=dmoe` - so the engine panel shows "Dynamic MoE" instead of off;
  the panel shows the app's field, never the flags it ends up passing). That
  panel switch is *derived* from `autoKVMode`: the app stores no
  `dynamicMoe`/`dynamicMoeEnabled` key at all and drops those keys from a
  profile it reads, so the repo profile carries `autoKVMode` alone. The
  planner keeps every expert in RAM
  and caches a hot slice in VRAM: worth ~48% decode, 1.6x on the task suite,
  and it makes a 256k window free (second profile `qwen4-256k`). Two traps:
  `--no-mmproj-offload` makes the planner refuse to load the model
  ("NO_SAFE_FALLBACK"), and at 512k it drops the MTP head.
  Measurements and the rejected flags are in `CHANGELOG.md` 2026-12-08.
- **omp reaches the local model through the registry entry `local/sonic`.**
  `~/.omp/agent/models.yml` is rendered by `packages/omp/install-models.sh`
  from the tracked template `packages/omp/agent/models.yml.template`; the
  script injects the server's API key from `~/.config/toshllm/api-key`, so
  no secret lives in the repo (the previous file is backed up to
  `~/.local/state/omp/`). The template declares a `local` provider for
  ToshLLM's server (`http://127.0.0.1:8080/v1`) with one model, id
  `sonic` - the Qwen4-35B-A3B that the `qwen4` profile serves.
  `modelRoles.tiny` and `modelRoles.commit` in
  `packages/omp/agent/config.yml` point at `local/sonic`, and
  `task.agentModelOverrides.sonic` is `@tiny`, so the `sonic` agent runs on
  the local model and `/models` lists it. The provider only answers while
  ToshLLM's engine runs (the app owns it).
- **omp's UI writes break `~/.omp/agent/config.yml`'s symlink** (it writes a
  temp file and renames it), so the live config silently drifts from the
  repo copy and becomes a regular file. After editing the config in omp's
  UI, copy it back into `packages/omp/agent/config.yml` and re-link it.
  A delegation that "works" proves nothing about which model a subagent
  used: check `resolvedModel` in the session file
  (`~/.omp/agent/sessions/<project>/*.jsonl`).

## 9. FineTune (per-app volume + EQ)

- **Installed: MinecraftNerrd1337 fork v2.0.2**, not upstream ronitsingh10
  1.9.0. The fork is based on upstream 1.9.0 and adds the EQ Manager,
  minimum/linear-phase FIR convolution, Equalizer APO import/export, per-DAC
  AutoEQ and DAC hardware-volume plugins; upstream had not shipped since
  July 2026 while the fork shipped v2.0.0–2.0.2 (Nov–Dec 2026). Installed
  manually to `/Applications/FineTune.app` from the fork's GitHub release
  (`FineTune.dmg`, sha256 `1316161d64c5e8b31a4dd82855286c8554a2241d77253ae98cb87595748d958a`
  for v2.0.2), because the `finetune` cask is upstream only.
- **Brew cask uninstalled** (`brew uninstall --cask finetune`, 2026-12-15) so
  `brew upgrade`/`brew bundle` cannot replace the fork with upstream; the
  Brewfile comment records why. Reinstall/update by downloading the fork
  release, copying `FineTune.app` over `/Applications/`, and
  `xattr -dr com.apple.quarantine /Applications/FineTune.app` (the fork is
  self-signed "FineTune ZebraPaw", not notarized; Gatekeeper rejects it until
  quarantine is stripped or "Open Anyway" is clicked).
- **Settings** live in `~/Library/Application Support/FineTune/settings.json`
  (JSON, not defaults/plist), read once at launch; edit with the app quit.
  `packages/finetune/apply-settings.sh` is the tracked, idempotent
  configuration: Loudness Compensation + Loudness Equalization on, built-in
  **Acoustic** preset (`[0,1,2,2,1,0,1,2,2,1]`) on all installed audio apps.
  Launch at Login is an SMAppService toggle (Settings → General); the app
  mirrors it into `settings.json`, writing the field alone does not register.
- **Sony WH-1000XM6**: the **Super Review** AutoEQ profile (the source
  FineTune's catalog dedup picks: Super Review is in its priority list,
  Kuulokenurkka is not) is stored as a `created` user preset with stable id
  `sony-wh-1000xm6-super-review`, engine `matchedBiquad` (no latency, exact at
  the device rate), preamp -4.6 dB, 10 filters; source text
  `packages/finetune/sony-wh-1000xm6-super-review.txt`. `deviceAutoEQ` maps
  the headset's CoreAudio UID `58-18-62-3B-DD-48:output` (from
  `/Library/Preferences/Audio/com.apple.audio.SystemSettings.plist`, key
  `device.<uid>`) to it. The headset is paired but not connected — the
  correction activates when it connects. **Trap:** storing it as an
  `imported` entry (file + `autoEQUserProfiles`) makes FineTune re-parse the
  txt at launch (float32 Q) and split it into a fresh UUID preset each time;
  store it as `created` instead.
- **Permission**: FineTune needs **Screen & System Audio Recording**; granted
  2026-12-15 (`kTCCServiceAudioCapture` and `kTCCServiceBluetoothAlways` both
  auth_value 2). Before that the menu bar panel shows "Grant Access" and no
  app audio is tapped.
- **Boom 3D removed 2026-12-15**: app, LaunchAgent helper, preferences,
  caches, app support and logs deleted, and the shared HAL plugin
  `/Library/Audio/Plug-Ins/HAL/BoomAudio.driver` was removed with
  `launchctl kickstart -k system/com.apple.audio.coreaudiod` to reload
  CoreAudio. Boom 2 (1.7.22, `/Applications/Boom 2.app`) is a separate Global
  Delight app and was left installed.

## Gotchas that bite outside their section

- The automation shell can inherit `TMUX=/usr/local/bin/tmux` (a path, not a
  socket spec): every client call then fails with
  `error connecting to /usr/local/bin/tmux (Socket operation on non-socket)` —
  the message names the socket path, not the binary. Use `env -u TMUX`.
- `pgrep -x yabai` matches nothing; the daemon process is named `Yabai`.
- kitty remote control needs `KITTY_LISTEN_ON` in the pane environment; tmux
  forwards it via `update-environment`.
