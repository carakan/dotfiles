# lazygit_usage.md — lazygit in these dotfiles

Setup: `packages/lazygit/config.yml` (dotbot-symlinked to
`~/Library/Application Support/lazygit/config.yml`). Requires **lazygit ≥ 0.65**
(Homebrew), **delta** for diff rendering, **gh** for PR integration, and — for
the AI commands — **omp** (the local agent), **jq**, and a local llama-server:
ToshLLM at `http://127.0.0.1:8080/v1` by default, with its API key in
`~/.config/toshllm/api-key` (untracked, chmod 600; same pattern as `gh`
hosts.yml — never hardcode it).
Runs inside tmux (footer messages) and inside the nvim snacks float (`<leader>gg`).

Theme: Solarized Osaka Dark, nerd fonts v3, custom `delta` diff renderer (`lazygit-carakan` — shared by lazygit and git CLI).

---

## AI commit messages (local model, read-only agent)

All logic lives in **`bin/lazygit-ai`** (one script); the custom commands in
`config.yml` are one-liners calling it. The prompt is
`packages/lazygit/prompt` (linked to `~/.config/lazygit-ai/prompt` by
dotbot) and is the agent's **system prompt** — edit it to change how the
model replies. Both commands act on the **staged** changes.

**The diff is never sent to the model.** The script writes the staged
changes into a private snapshot directory (`mktemp -d`, mode 0700, removed
afterwards) and starts the local agent (`omp`) there with **read-only
tools** — `read`, `grep`, `glob`:

| File | Content |
|---|---|
| `DIGEST` | the agent's entry point, sized to one read (up to 20 files) or two: the last 10 commit subjects (style, type and scope reference), one line per staged file — status (A/M/D/R…), `+adds`, `-dels`, patch line count, patch file, path — and the start of every patch (changed lines only, 12–40 per file as the line budget allows) |
| `NNNN.patch` | the staged diff of one file each, complete — a new file appears as `+` lines; lines over 500 characters are cut with `...[+N chars]` |

The agent reads `DIGEST` and answers from it, opening a patch only where it
wants depth. **A longer diff only makes `DIGEST` a little longer; it does not
overflow the context.** The previous design posted the whole modified-file
diff in one `chat/completions` request and died on the server's token-count
error; added files were names only.

**Few, bounded calls.** The script drives the agent over omp's RPC mode and
counts finished tool calls. Past `LAZYGIT_AI_MAX_READS` in a turn it aborts
the turn and asks for the message outright — twice at most, all within
`LAZYGIT_AI_TIMEOUT`. The model cannot hold the spinner until the deadline by
reading on: left to itself it spent 11 tool calls on one 528-line patch.

Feedback is a **tmux status-line message** (5 s, non-blocking); outside tmux
it degrades to silent. Failures surface as a lazygit error popup **with the
reason** — no staged changes, server down (names the server), rejected API
key, agent failure (the provider's error or its last stderr lines), empty
reply, deadline reached (a model still reading after two forced turns) — and
no draft is left behind.

| Env override | Meaning | Default |
|---|---|---|
| `LAZYGIT_AI_URL` | OpenAI-compatible endpoint of the local server | `http://127.0.0.1:8080/v1/chat/completions` |
| `LAZYGIT_AI_MODEL` | `provider/id` = any model omp knows, no server lookup (`llama-pi/qwen3.8-pi` is the tool-adapted LoRA served by `qwen3.8-pi-server`); a bare name = that server's model id | the server's first `/v1/models` entry, as `llama.cpp/<id>` |
| `LAZYGIT_AI_TIMEOUT` | seconds for the whole agent run | `180` |
| `LAZYGIT_AI_MAX_READS` | tool calls a turn may finish before it is aborted and told to answer | `5` (one for `DIGEST`, three patches, one spare) |
| `LAZYGIT_AI_PROMPT` | system-prompt file | `~/.config/lazygit-ai/prompt` |
| `LAZYGIT_AI_KEEP` | `1` keeps the workspace and prints its path to stderr | off |
| `TOSHLLM_API_KEY` | server key | `~/.config/toshllm/api-key` |

### `Ctrl+G` — generate, review, commit yourself

1. Stage files (`space`), focus the Files panel, press `Ctrl+G`.
2. Spinner "Local model is reading the staged diff..." while the agent works
   through the snapshot: one read plus the answer, about 16 s for a handful
   of files on the 27B model. A 44-file, 60k-line diff (264-line `DIGEST`)
   took 40 s to 134 s, depending on how much of the read budget the model
   spends.
3. tmux footer: *"Ready to commit with LLM - press c to review and commit"*.
4. Press `c` — the commit panel opens **pre-filled**: summary (first line) +
   description (body).
5. Edit as needed → submit with **`Ctrl+C`** (`submitEditorText`). `<enter>`
   inserts a newline instead (see overrides below).

Commit + push is deliberately two keys: `c` (panel) then `P` (push). lazygit
has no auto-push-on-commit option; rebinding `c` to `git commit && git push`
would trade the message panel for git's editor.

Draft lives in `$GIT_DIR/LAZYGIT_PENDING_COMMIT` (per-worktree; worktrees don't
share drafts), in lazygit's own preserved format: summary and description
joined by a single newline, no trailing newline. `esc` in the panel clears
it; lazygit deletes it after committing.

### `Ctrl+C` — generate and commit automatically (one-shot)

Same generation, then `git commit -m` runs immediately with the full message
(summary + body, hooks included) and the tmux footer confirms:
*"LLM commit done: \<summary\>"*. A draft left by an earlier `Ctrl+G` is
removed with it — it would otherwise pre-fill the next `c`. lazygit
auto-refreshes with the new commit.

> Note: in the **Files panel** `Ctrl+C` is this command, not quit. Quit from
> there with `q`/`<esc>`; `<c-c>` still quits in every other context and still
> submits inside the commit panel.

### Message format

The prompt asks for a conventional-commit subject (`type(scope): subject`,
≤ 72 chars) in the style of the recent subjects, plus a body explaining
what/why. The command strips `<think>` blocks, a wrapping code fence and
surrounding whitespace, then maps first line → Commit summary, rest →
Commit description (toggle focus with `<tab>`).

### Verify after changes

`packages/lazygit/check-lazygit-ai.sh` runs the script against a fake agent
and a fake server — no model, no network — and checks that the agent gets a
directory and nothing else, that its tools stay read-only, that the patches
are the complete staged diff and the digest fits one read (including a
40k-line diff with a 15k-character line), that a turn is cut off past its
read budget, and that failures leave no draft. Run it after editing
`bin/lazygit-ai` or the prompt.

---

## Keybinding overrides (vs stock lazygit)

| Binding | This config | Stock |
|---|---|---|
| `return` | `q` **and** `<esc>` — close popups, step back, quit at top level | `<esc>` |
| `quitOnTopLevelReturn` | `true` — return at top level exits (closes the nvim float) | `false` |
| `quit` | untouched (stock `q`, `<c-c>`) — `q` is consumed by `return` above, so top-level quit comes from `quitOnTopLevelReturn` | `q`, `<c-c>` |
| `submitEditorText` | `<c-c>` (commit panel submit) | `<enter>` |
| `appendNewline` | `<enter>` (newline in commit panel) | — |
| `scrollDownMain` | `<pgdown>`, `J`, `<ctrl+d>`, `<ctrl+down>` | `<pgdown>`, `J`, `<ctrl+d>` |
| `scrollUpMain` | `<pgup>`, `K`, `<ctrl+u>`, `<ctrl+up>` | `<pgup>`, `K`, `<ctrl+u>` |
| `confirmInEditor` | `<alt+enter>`, `<ctrl+s>` (0.62+ default `cmd/ctrl+enter` is flaky through kitty+tmux) | `<ctrl+enter>`, `<ctrl+s>` |

Why `quit: '<esc>'` is gone: in the merge conflicts view `<esc>` was unclaimed,
and fell through to quit, killing lazygit mid-merge. Now `<esc>` is a return
key — it closes popups, backs out of the conflicts view, and quits at top level
(closing the nvim float). Hard quit anywhere: `<c-c>`.

Custom commands: `<c-g>` / `<c-c>` (Files panel only — full docs above).

---

## Global

| Key | Action |
|---|---|
| `1`–`5` | Jump to side panel (numbers shown on each panel title), `0` focus main view |
| `←` / `→` | Previous / next panel tab |
| `P` / `p` | Push / Pull |
| `f` (Files panel) | Fetch |
| `R` | Refresh repo state (no fetch) |
| `z` / `Z` | Undo / Redo (reflog-driven) |
| `m` | Merge/rebase options (abort, continue, skip) |
| `\|` / `\` | Cycle diff renderers forward / reverse ("delta" ↔ "delta sbs") |
| `}` / `{` | Increase / decrease diff context size |
| `(` / `)` | Decrease / increase rename similarity threshold |
| `W`, `<ctrl+e>` | Diffing options (diff against ref, reverse) |
| `<ctrl+s>` | Filter options (filter commits by path/author) |
| `<ctrl+w>` | Toggle whitespace in diff |
| `<ctrl+p>` | Custom patch options |
| `:` | Execute shell command |
| `<alt+shift+c>` | Edit config file (also `e` in Status panel) |
| `@` | Command log options |
| `?` | Keybindings menu |
| `+` / `_` | Next / prev screen mode (normal/half/full) |

## List panels (all side panels)

| Key | Action |
|---|---|
| `j`/`k`, arrows | Move |
| `v`, `<shift+↑/↓>` | Range select |
| `,` / `.` | Previous / next page |
| `<` / `>` (`<home>`/`<end>`) | Top / bottom |
| `/` | Search (or filter, where supported) — `n`/`N` next/prev match |
| `H` / `L` | Scroll left / right |
| `[` / `]` | Previous / next tab |

## Files panel

| Key | Action |
|---|---|
| `<ctrl+b>` | Filter by status: `s` staged · `u` unstaged · `t` tracked · `T` untracked · `r` reset to all |
| `space` | Stage / unstage file |
| `a` | Stage / unstage all |
| `enter` | Stage individual lines (staging view); on a directory, collapse |
| `c` | Commit staged (opens panel — pre-filled after `Ctrl+G`) |
| `A` | Amend last commit with staged changes |
| `C` | Commit with git editor |
| `d` | Discard options for file |
| `D` | Working-tree reset options (nuke) |
| `e` / `o` | Edit in nvim (hosting nvim when inside a float) / open |
| `i` | Add to .gitignore |
| `s` / `S` | Stash / stash options (staged, unstaged…) |
| `` ` `` | Flat vs tree file view; `-`/`=` collapse/expand all |
| `M` | Merge-conflict options |
| `<ctrl+f>` | Find base commit for fixup |
| `<ctrl+b>` | Filter files by status |
| `<ctrl+t>` | External difftool |

## Staging view (`enter` on a file)

| Key | Action |
|---|---|
| `h` / `l` (`←`/`→`) | Jump to previous / next hunk |
| `space` | Stage / unstage selected lines or hunk |
| `a` | Toggle line-by-line vs hunk selection |
| `v` | Range select |
| `<tab>` | Switch staged/unstaged view |
| `d` | Discard (unstaged) / unstage (staged) |
| `E` | Edit hunk in editor |
| `<c-f>` | Find base commit for fixup |
| `esc` | Back to files panel |

## Commit message panel

| Key | Action |
|---|---|
| `<c-c>` | Submit commit (this config) |
| `<enter>` | Newline (this config) |
| `<tab>` | Toggle summary ↔ description |
| `<esc>` | Close — clears the AI draft if unchanged |

## Branches

| Key | Action |
|---|---|
| `space` | Checkout (`-` or `c` `-` for previous branch) |
| `n` / `N` | New branch / move unpushed commits to new branch |
| `d` | Delete (local/remote options) |
| `r` | Rebase checked-out branch onto selected |
| `M` | Merge into current (regular / squash) |
| `f` | Fast-forward from upstream |
| `u` | Upstream options (set, unset, reset to upstream) |
| `s` | Sort order |
| `T` | New tag |
| `R` | Rename |
| `i` | git-flow options (git-flow-next supported) |
| `o` / `O` / `G` | Create PR / PR options / open PR in browser (needs `gh`) |
| `<enter>` | View commits |

## Commits panel

| Key | Action |
|---|---|
| `enter` | View commit files (then `space`/`a` build a custom patch, `<c-p>` for patch options) |
| `r` / `R` | Reword / reword with editor |
| `d` | Drop commit (rebase) |
| `s` / `f` | Squash / fixup into commit below |
| `F` / `S` | Create fixup! commit / apply fixups (autosquash) |
| `e` / `i` | Edit here (interactive rebase) / start interactive rebase |
| `<c-j>`/`<c-k>`, `<alt+↓/↑>` | Move commit down / up |
| `A` | Amend with staged changes (works deeper via rebase) |
| `a` | Set author / co-author |
| `t` / `T` | Revert / Tag |
| `g` | Reset options onto commit (soft/mixed/hard) |
| `C` / `V` | Cherry-pick copy / paste; `<c-r>` clears selection |
| `B` | Mark base commit for `rebase --onto` |
| `n` / `N` / `w` | New branch / move commits to new branch / worktree |
| `o` / `G` | Open in browser / open PR |
| `<c-l>` | Log options (graph, sort) |
| `b` | Bisect options |

## Merge conflicts

With a conflicted file (`UU`) focused, lazygit opens the interactive merging
view. It shows the raw conflict markers **by design** — lazygit parses the file
itself; delta/diffRenderers are intentionally not applied here (they only
render read-only diffs, which stay delta-styled).

| Key | Action |
|---|---|
| `space` | Pick hunk at cursor |
| `b` | Pick both hunks |
| `↑/↓` or `k/j` | Move within conflict |
| `←/→` or `h/l` | Previous / next conflict |
| `z` | Undo last resolution |
| `M` | Merge-conflict options |
| `e` / `o` | Edit / open file |
| `<esc>` | Back to files panel (safe — no longer quits) |

While a conflicted file is focused, lazygit re-enters merging automatically —
that's 0.65 behavior, not a trap.

## Stash / Reflog / Status

- Stash: `space` apply, `g` pop, `d` drop, `n` branch from stash, `r` rename.
- Reflog: `space` checkout, `g` reset, `C`/`V` cherry-pick, `o` browser.
- Status: `enter` recent repos, `a`/`A` cycle branch log, `e` edit config.

## Maintenance notes

- Homebrew updates lazygit in place; config targets ≥ 0.65 field names
  (`git.diffRenderers`, custom-command `output:` — the old `git.pagers` /
  `subprocess:` are gone and lazygit auto-migrates+rewrites the file if it sees
  them).
- In `command: >` folded blocks, keep every content line at the same indent:
  deeper-indented lines keep literal newlines and break the shell command.
- If lazygit prints "user config must be migrated", review the diff it made.
- The AI key file is machine-local and untracked on purpose; rotate it in
  ToshLLM and update `~/.config/toshllm/api-key` together.
