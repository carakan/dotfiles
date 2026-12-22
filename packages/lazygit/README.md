# lazygit — quick usage

Fork-oriented lazygit setup (0.68.0): whole-repo commit graph, colored
branches, delta-rendered diffs/logs, nvim editing, and local-model commit
messages.

## Launch

```sh
lazygit          # current repo
lazygit log      # open directly in the Commits panel
```

## Panels and graph

| key | panel |
|---|---|
| `1` | Status (`a` / `A` cycles all-branches graph views) |
| `2` | Files |
| `3` | Local branches / Remotes / Tags (`[` `]` switch tabs) |
| `4` | Commits / Reflog |
| `5` | Stash |
| `0` | Main view |
| `Tab` | toggle side-panel focus |
| `<enter>` | on branch/remote/tag: open native `Commits (<ref>)` subcommits list (same icons/graph as Commits) |

The Commits panel uses `git log --all --graph` (`showWholeGraph: true`, topo
order), so local and remote branches, tags and the current `refs/stash` tip
appear together with their connections — no checkout required. Older
`stash@{N}` entries are in the Stash panel; the status `a`/`A` cycle includes
an optional `--reflog` graph view. The status panel (`1`) shows the
all-branches graph in the main view (`statusPanelView: allBranchesLog`).

  Branch names are colored with `branchColorPatterns`; commit graph lanes are
  author-colored (`*: cyan`), so per-branch commit colors are not available.
  The `[0] Log` preview runs `packages/lazygit/branch-log.sh`
  (`git.branchLogCmd`): a full-repo `--all` graph log with hash, relative
  date, subject, author and refs. Commits from other branches that are not
  merged into the **selected branch** (`git rev-list --all --not <branch>`)
  are dimmed; commits in the selected branch stay normal white. It is still
  a raw graph log without the Commits panel's detailed Nerd Font graph/icons;
  press `<enter>` on a branch/remote/tag for lazygit's native
  `Commits (<ref>)` list with the full renderer.

## Diffs, blame, and editing

- `|` cycles the delta renderer (`delta` / `delta sbs`).
- `{` / `}` change diff context; `W` or `<ctrl+e>` opens the diff menu.
- `<enter>` on a `-`/context diff line jumps to the commit that last changed
  it (`showOriginOfLine`); `<alt+left>` / `<alt+right>` (or `<alt+b>` /
  `<alt+f>`) walk the blame history; `u` pops the commit message.
- `e` edits the selected file in nvim (hosting nvim when inside its float).
- `?` shows the context keybinding menu; `Ctrl+S` filters lists.

## Staging and commits

- `Space` toggles the selected file; `a` stages/unstages all; `c` commits;
  `w` commits without pre-commit hooks (`WIP`/`fixup!`/`squash!`/`amend!`).
- `<c-g>` generates an AI commit draft for the staged diff; `<c-c>`
  generates and commits (local model, staged diff only — see `bin/lazygit-ai`).

## Files

- `config.yml` — lazygit config (symlinked to `~/.config/lazygit/config.yml`).
- `prompt` — local-model commit prompt; `check-lazygit-ai.sh` verifies the
  read-only AI bridge.
