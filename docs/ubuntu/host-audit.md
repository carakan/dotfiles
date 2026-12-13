# Ubuntu host audit (2026-11-08)

Audit of every hand-applied tweak on this machine: systemd units, kernel
tuning, shell/session config, SSH and git, network exposure, scheduled jobs,
installed scripts and the Python runtime.

Host: `carakan-iMac20-2`, Ubuntu 24.04.5 LTS, kernel `7.0.0-42-generic`,
RX 6800 XT (gfx1030) on ROCm 10.1, GNOME + systemd (user and system units).

Method: eight parallel read-only audits (one per area), cross-checked against
the live system. Nothing was changed while auditing.

Classification used below:

| | |
|---|---|
| **CLEAN** | purposeful, still needed, works as intended |
| **STALE** | points at a path or target that no longer exists |
| **DEAD** | no longer does anything |
| **RISKY** | active and working, but likely to cause trouble |
| **BROKEN** | the intended effect is not being achieved right now |

---

## 1. Verdict

Most of the kernel and shell tuning is **vendor-default and clean**: all ten
`/etc/sysctl.d/10-*.conf` files are byte-identical to upstream Ubuntu, there
are no `tmpfiles.d` overrides, no custom udev rules, and `systemd-sysctl`
completes on every boot without errors. The real damage is concentrated in
three places:

1. SSH agent sprawl - four agents, keys land in an orphan one.
2. Two services bound to `0.0.0.0` with no authentication.
3. A `.zshrc` that is a macOS configuration which never fully runs here.

## 2. Open problems

Ordered by user impact. None of these are fixed yet except where noted.

### 2.1 ComfyUI (:8188) and SmartGallery (:8189) listen on 0.0.0.0 without auth - RISKY

`ss -tulpn` shows `0.0.0.0:8188` and `0.0.0.0:8189`. From the LAN:

- `http://192.168.0.4:8188/system_stats` -> 200 with the full server config.
- `http://192.168.0.4:8188/history` -> 200 with every prompt graph.
- `POST http://192.168.0.4:8189/galleryout/api/comfy_proxy/prompt` -> 200,
  unauthenticated remote GPU job submission.
- The gallery's `comfy_proxy` takes a caller-supplied `target_url`, so it also
  proxies to arbitrary hosts (SSRF) - unauthenticated.

The basic-auth proxies that are supposed to guard these listen on `127.0.0.1`
only, so their `192.168.0.0/24` LAN exemption is dead code: the LAN path to
the apps is the direct `0.0.0.0` bind, not the proxy.

Fix: bind both apps to `127.0.0.1` (the proxies are the intended door), or
accept the LAN as trusted and remove the unused proxies.

### 2.2 No host firewall - RISKY

`ufw.service` is enabled but `/etc/ufw/ufw.conf` has `ENABLED=no`;
`/etc/nftables.conf` is an empty accept-all table and `nftables.service` is not
enabled; `firewalld` is absent. Everything bound to `0.0.0.0` is reachable
from every device on the LAN.

### 2.3 Four SSH agents, keys in the wrong one - BROKEN

| mechanism | socket | holds the key? |
|---|---|---|
| systemd user `ssh-agent.service` | `/run/user/1000/ssh-agent.socket` | only after a manual `ssh-add` |
| GNOME `gcr-ssh-agent.service` | `/run/user/1000/gcr/ssh` | no |
| `gpg-agent-ssh.socket` | `/run/user/1000/gnupg/S.gpg-agent.ssh` | no (empty keyring) |
| `eval ssh-agent` per shell (`~/.zshrc`) | `/tmp/ssh-*/agent.NNNN` | yes - into an orphan |

`~/.zshrc` also exported `SSH_AUTH_SOCK` to the systemd socket *after* the
per-shell agent had taken the key, so the key lived in an agent nothing used.
That is the "ssh just stopped working" symptom.

**Resolved here**: the per-shell `eval ssh-agent` is gone, `ssh-agent.service`
is the single owner and is versioned in `packages/systemd/ssh-agent.service`, and the
GNOME keyring's advertised socket (`/run/user/1000/keyring/ssh`, which does
not exist) is no longer the one the shell points at.

**Still open**: the GNOME keyring itself is locked and cannot show a prompt
(`couldn't create system prompt: SystemPrompter exited with status 1` in
`/var/log/auth.log`). Until it is unlocked once, GUI applications that
inherit `SSH_AUTH_SOCK=/run/user/1000/keyring/ssh` from the session have a
dead socket. Unlock the keyring at login, or set
`SSH_AUTH_SOCK=$XDG_RUNTIME_DIR/ssh-agent.socket` in the session environment.

### 2.4 systemd-oomd killed the desktop, not the render - RISKY

`Nov 08 13:19:41 ... Killed .../org.gnome.Shell@wayland.service` - the user
slice hit its memory budget while a render was running. `MemoryMax=48G` and
`OOMPolicy=stop` on the ComfyUI unit do not isolate it from the desktop's
budget. Fix: give the render unit a slice below the user slice, or lower
`MemoryMax` so the unit is the one that gets stopped.

### 2.5 Undervolt pins the GPU to manual DPM and is lost on reset - RISKY

`gpu-undervolt.service` is a boot-time oneshot that writes
`power_dpm_force_performance_level = manual` and never restores `auto`, so
the GPU does not auto-scale clocks. The kernel log shows an amdgpu ring
timeout and a failed reset on 2026-11-08 00:45, and a reset reverts both the
OD voltage table and the power cap - the unit does not re-apply them.

Fix: write `auto` back after committing the OD table, and re-assert the
offset periodically the way `gpu-fan` re-asserts `pwm1_enable`.

### 2.6 `fs.file-max = 100000` - RISKY

`/etc/sysctl.conf:65` (mirrored in `/etc/sysctl.d/99-sysctl.conf`) sets a
2.4-era system-wide open-file ceiling; `fs.nr_open` allows 1M per process but
the shared pool is 100k. This is the most likely source of intermittent
`EMFILE` on a box that mmaps multi-GB models and runs Chromium.
Fix: `fs.file-max = 9223372036854775807` in `/etc/sysctl.conf` only.

### 2.7 `limits.conf` nproc contradiction - RISKY

`* soft nproc 81924096` against `* hard nproc 8192`: the kernel clamps to the
hard limit, so the effective cap is 8192 processes per UID - shared by
ComfyUI, Chromium and every snap.

### 2.8 The workstation is a router with redirects enabled - RISKY

`/etc/sysctl.d/99-tailscale.conf` (the only hand-written sysctl file on the
box) sets `net.ipv4.ip_forward=1` and `net.ipv6.conf.all.forwarding=1`.
ufw's `accept_redirects=0` is never applied because ufw is disabled, so
redirects are accepted and emitted. IPv6 forwarding sets `accept_ra=0` on the
physical NICs, so there is no global IPv6 address on them at all - which also
makes the vendor `10-ipv6-privacy.conf` pointless.

### 2.9 Git pager configured against a missing binary - BROKEN

`~/.gitconfig` sets `core.pager = delta` and `interactive.diffFilter = delta
--color-only`, but `delta` was not installed: paged diffs printed
`delta: not found` and `git add -p` failed. **Fixed here**: `git-delta` is
installed through linuxbrew.

### 2.10 ComfyUI's git remote cannot be pushed to - BROKEN

`~/Desktop/ComfyUI/.git/config` points `origin` at the *upstream*
`comfyanonymous/ComfyUI` over HTTPS, with no credential helper and no `gh`
token, so pushes fail on authentication. The local checkout is a detached HEAD
at `v0.39.2` with uncommitted local edits.

### 2.11 `gh` is not authenticated - BROKEN

`~/.config/gh/hosts.yml` has no `oauth_token`, and the two gh configs disagree
on protocol (`ssh` in `hosts.yml`, `https` in `config.yml`). Run
`gh auth login` and pick one protocol.

### 2.12 `taillog` followed a stale file - BROKEN (fixed here)

`tail -F ~/Desktop/ComfyUI/logs/comfy_*.log(.om[1])` resolves the file name
when the alias is expanded and `tail -F` re-opens *that name*, so after a
restart the alias kept watching the previous session's log. The launcher now
points `logs/comfy_latest.log` at the current log and the alias follows that
one path.

---

## 3. Dead and stale (safe to remove)

| item | why |
|---|---|
| `~/dotfiles/services/` (old copies of the sender, the auth proxy, `workflow_to_api.py`, `quick-workflows/`, `tailwind.*.css`, a 111 MB `tailwindcss` binary) | superseded by the other repo's `scripts/` and `workflows/`; the stale units pointed at `~/dotfiles/services/...` and would have resurrected the old layout. **Removed here.** |
| `~/dotfiles/packages/gpu/thermal-guard` | no unit anywhere, never runs, only logs. The 255 W clamp it is credited with is done by `gpu-undervolt`. |
| `~/.ssh/known_hosts.old` | leftover from `ssh-keygen -R` |
| `~/.config/glib-2.0/settings/keyfile` | only read with `GSETTINGS_BACKEND=keyfile`; dconf is the active backend, so it is inert |
| `/etc/sysctl.d/10-bufferbloat.conf` | its only assignment is upstream-disabled and equals the kernel default anyway |
| macOS leftovers in `~/.zshrc` / `~/.aliases` | `mcfly`, `ERL_AFLAGS`, `~/.asdf/shims`, `ioreg`, `imgur-screenshot.sh`, the Ruby/Elixir alias block, `ROCM_HOME`, `TMUX_FZF_OPTIONS`, `v=$VISUAL` |
| 22 removed kernels (6.11 - 7.0.0-31) | `deinstall ok config-files`; only `/boot` and `/lib/modules` residue is left |

## 4. Broken shell entries (fixed here by fixing the cause, not by deleting)

| entry | cause | fix |
|---|---|---|
| `~/.zshrc` per-shell `eval ssh-agent` | spawned an agent per shell, then had its socket overridden | removed; the systemd unit owns the agent |
| `~/.zshrc` `ZSH_TMUX_AUTOSTART=true` | the plugin dropped the outer shell into tmux and quit it, so everything below that line (PATH, ROCm vars, `taillog`) only ran inside tmux panes | set to `false`; start tmux explicitly |
| `~/.zshrc` fzf key bindings | `~/.fzf.zsh` never existed, so Ctrl-R / Ctrl-T had no bindings | source linuxbrew's `key-bindings.zsh` |
| `~/.aliases` `tree`, `htop`, `xclip`, `fd`, `nvr` | the binaries were missing | installed via linuxbrew (`tree`, `htop`, `xclip`, `fd`, `neovim-remote`) |
| `~/.aliases` `fd` | an alias named `fd` shadowed the real `fd(1)`, so the `fo` alias never saw the binary | renamed to `cdf` |
| `~/.aliases` `d`, `dt`, `dot` | `~/develepment` and `~/.dotfiles` do not exist (typos) | point at `~/Desktop` and `~/dotfiles` |
| `~/.tmux.conf` copy-mode yank | tmux runs the command through `sh`, where `pbcopy` is only a shell alias, so the yank copied nothing | one helper, `bin/clipcopy`, that picks the clipboard tool at run time — see §7 |
| `~/.bashrc` | `eval "$(/bin/brew shellenv)"` printed an error in every interactive bash | removed (linuxbrew is the next line) |
| `~/.profile` | sourced a non-existent `~/.asdf/asdf.sh` in every login shell | guarded with `[ -f ... ]` |
| `install.conf.yaml` shell steps | `~/.dotfiles/tmuxterm`, `~/.vim` and `~/.vimrc` do not exist; the `LaunchDaemons` link was macOS-only | corrected to `~/dotfiles/tmuxterm` |

## 5. Verified clean - do not touch

- All ten `/etc/sysctl.d/10-*.conf` files: byte-identical to upstream Ubuntu.
- `systemd-sysctl.service`: completes on every boot, no errors.
- No `/etc/modprobe.d/amdgpu*`: all GPU tuning is kernel-cmdline only
  (`amdgpu.ppfeaturemask=0xffffffff`, `iommu=pt`).
- `gpu-fan.service`: active, self-healing, installed copy identical to
  `~/dotfiles/packages/gpu/gpu-fan`.
- The four basic-auth proxies: loopback-only, fail closed (401 on every path).
- ROCm 10.1 system install and the pip ROCm 10.1 stack agree.
- The INT8 comfy-kitchen patch in `custom_nodes/ComfyUI-INT8-Fast-ROCM`: a
  deliberate, documented fix for an upstream path that is genuinely broken on
  gfx1030 (`torch._int_mm` -> hipblasLt returns `HIPBLAS_STATUS_INVALID_VALUE`).

## 6. Deliberately not changed

- The Python runtime in `~/Desktop/ComfyUI/venv`: `flash-attn`, `cupy`,
  `cuda-pathfinder` and `nvidia-ml-py` are CUDA packages on a ROCm box, and
  `opencv-python`, `opencv-contrib-python` and `opencv-python-headless` are
  all installed at once (they clobber each other). `triton-kernels` is pinned
  at `+amd.rocm7.2.0` while everything else is `rocm10.1.0`. Removing packages
  from a working venv risks breaking imports for no visible gain, so this is
  left for a deliberate pass.
- `~/.zshrc` still sources `~/rocm-devel/env.sh` (sets `CPATH`/`LIBRARY_PATH`
  globally) and sets `LD_LIBRARY_PATH=/opt/rocm/lib`, which can shadow the
  venv's own ROCm libraries for anything built from an interactive shell.

## 7. tmux on tmux 3.8a (2026-12-12)

Verified on this host (Ubuntu 26.04.1, tmux 3.8a, Wayland session with XWayland
on `DISPLAY=:0`, kitty): `tmux -f ~/.tmux.conf` in a scratch server loads with no
errors, and a copy-mode yank lands in the clipboard.

Options that were at their tmux defaults and are now set:

| option | tmux default | now | why |
|---|---|---|---|
| `set-clipboard` | `external` | `on` | also accepts OSC 52 from applications, so a yank inside vim/less reaches a tmux buffer and the terminal clipboard |
| `extended-keys` | `off` | `on` | lets programs inside a pane request CSI-u modified keys; kitty supports them |
| `history-file` | empty | `~/.tmux_history` | `prefix :` command history survives a server restart |
| `renumber-windows` | `off` | `on` | closing a window leaves no gap in the index list |
| `@yank_selection_mouse` | `primary` | `clipboard` | mouse-drag copies go where paste targets read |
| `switch-mode-match-style` | `bg=cyan fg=black` | theme green | the built-in fuzzy switcher matches the onedark palette |

Copy path: `bin/clipcopy` (linked to `~/.local/bin/clipcopy`) picks pbcopy →
wl-copy → xclip → xsel at run time, and is referenced by absolute path
(`~/.local/bin/clipcopy`) from the copy-mode `Enter`, `y` and `MouseDragEnd1Pane`
bindings, which the config re-binds after the TPM line so they win over
tmux-yank's defaults. The absolute path is required, not cosmetic: tmux
runs copy-pipe commands through `sh` with the *server's* environment, frozen at
server start. The running server's `PATH` has no `~/.local/bin`, so a bare
`clipcopy` exits 127 and the copy is silently lost. (The helper this replaced was
`services/tmux-clip`; its xsel fallback now lives in `bin/clipcopy`.)

Keys added — `B` and `F` were free, and the built-in floating-pane keys are
unreachable here (`prefix *` is tmux-cowboy's kill-window, `prefix Tab` is
tmux-fzf's pane picker):

- `prefix F` — new floating pane, 60 % × 40 %.
- `prefix B` — float the current pane (`break-pane -W`); `B` again tiles it back
  (`join-pane`).
- `prefix g` — tmux 3.8's built-in `move` table: `1`-`4` and arrows move a
  floating pane, Meta resizes it, `,` and `.` open the move and move+resize menus.

Status bar: no battery widgets at all. This box is a desktop with no battery,
so tmux-battery's scripts printed
`find: '/sys/class/power_supply/…': No such file or directory` into the status
line on every refresh; the plugin, the `#{battery_*}` placeholders and the
`if-shell` gate that made them conditional are all gone, and
`@onedark_widgets` is `"#(prefix_highlight)"`.

`@resurrect-processes` — three macOS `rails` entries that match nothing here — is
gone. tmux-resurrect's defaults cover what this box runs, and ComfyUI and the LLM
server are systemd units, not pane processes.
