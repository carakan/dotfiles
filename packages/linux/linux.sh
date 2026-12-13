#!/usr/bin/env bash

# linux.sh — the Ubuntu/GNOME "best settings" baseline.
#
# The Linux counterpart of packages/macos/macos.sh: a re-runnable, idempotent
# script that applies the desktop preferences this machine should have. Like
# macos.sh it is NOT wired into ./install — run it by hand after a fresh install
# or to re-assert the baseline:
#
#     bash packages/linux/linux.sh
#
# Tuned for Ubuntu 26.04 / GNOME 50. GNOME renames and drops dconf keys between
# releases, so every gsettings write goes through set_key(), which checks the
# key exists first: a key your GNOME does not have is collected and reported at
# the end, never a fatal error (PLATFORMS.md keeps Linux feature-detected, not
# distro-locked — the same settings work on any GNOME desktop).
#
# System-level tweaks that live outside dconf stay documented in
# docs/ubuntu/OS-TWEAKS.md; the one exception is the nproc/nofile limits drop-in
# near the bottom, because it is a single idempotent file.
#
# Everything here is a baseline, not a law: comment out any set_key() line you
# disagree with and re-run. Re-running is always safe.

set -euo pipefail

# ---------------------------------------------------------------------------
# Target-version warning (non-fatal, like macos.sh)
# ---------------------------------------------------------------------------
UBUNTU_VER="$(lsb_release -rs 2>/dev/null || echo unknown)"
GNOME_VER="$(gnome-shell --version 2>/dev/null | awk '{print $3}' || echo unknown)"
if [[ "${UBUNTU_VER}" != 26.04* || "${GNOME_VER}" != 50.* ]]; then
    echo "Warning: tuned for Ubuntu 26.04 / GNOME 50; detected Ubuntu ${UBUNTU_VER}, GNOME ${GNOME_VER}." >&2
    echo "Keys that differ are reported as skipped at the end. Continuing..." >&2
fi

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
APPLIED=0
SKIPPED=()

# set_key <schema> <key> <gsettings-value>
# Write one dconf key only if it exists on this GNOME. gsettings infers the type
# from the value syntax, so pass booleans as true/false, numbers bare, strings
# quoted, and arrays as "['a', 'b']".
set_key() {
    local schema="$1" key="$2" value="$3"
    if gsettings list-keys "$schema" 2>/dev/null | grep -qx -- "$key"; then
        if gsettings set "$schema" "$key" "$value" 2>/dev/null; then
            APPLIED=$((APPLIED + 1))
        else
            SKIPPED+=("$schema.$key (set failed)")
        fi
    else
        SKIPPED+=("$schema.$key (no such key)")
    fi
}

# ---------------------------------------------------------------------------
# sudo for the limits.d drop-in at the bottom (kept alive like macos.sh)
# ---------------------------------------------------------------------------
if [[ "${EUID}" -ne 0 ]] && command -v sudo >/dev/null 2>&1; then
    # Non-fatal: every gsettings section below needs no privilege, so a failed
    # (or skipped) sudo prompt only costs the limits drop-in at the bottom.
    sudo -v 2>/dev/null || echo "Note: sudo authentication failed; the limits drop-in will be skipped." >&2
    while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &
fi

###############################################################################
# General UI/UX                                                               #
###############################################################################

# Dark mode — GTK and libadwaita apps follow the portal color-scheme.
set_key org.gnome.desktop.interface color-scheme 'prefer-dark'

# Ubuntu's dark theme. Yaru-blue-dark is what this machine already runs; switch
# to 'Yaru-dark' or 'Adwaita-dark' if you prefer. Guarded, so a missing theme is
# a reported no-op rather than a broken panel.
set_key org.gnome.desktop.interface gtk-theme 'Yaru-blue-dark'

# Kill interface animations — windows, the dash and the overview snap instead of
# sliding. The macOS script does the equivalent for the focus ring.
set_key org.gnome.desktop.interface enable-animations false

###############################################################################
# Keyboard & input                                                            #
###############################################################################

# Caps Lock as Escape — the highest-value keyboard tweak for a vim user.
# NOTE: xkb-options replaces the whole list; add any other options here too.
set_key org.gnome.desktop.input-sources xkb-options "['caps:escape']"

# Fast key repeat: short delay before a held key starts repeating, short gap
# between repeats. Units are milliseconds.
set_key org.gnome.desktop.peripherals.keyboard delay 220
set_key org.gnome.desktop.peripherals.keyboard repeat-interval 28

###############################################################################
# Mouse & touchpad                                                            #
###############################################################################

# Scroll direction differs per device on purpose: the mouse keeps traditional
# scrolling (wheel-down moves content down); the touchpad stays natural
# (content follows your fingers, macOS-style).
set_key org.gnome.desktop.peripherals.mouse natural-scroll false
set_key org.gnome.desktop.peripherals.touchpad natural-scroll true

# Speed. GNOME exposes one `speed` knob per device (range -1..1, 0 = neutral)
# and no separate wheel-scroll multiplier, so this is the only speed lever
# dconf gives us. Raise the mouse; leave the touchpad neutral.
set_key org.gnome.desktop.peripherals.mouse speed 0.3

# Tap-to-click, and ignore accidental palm touches while typing.
set_key org.gnome.desktop.peripherals.touchpad tap-to-click true
set_key org.gnome.desktop.peripherals.touchpad disable-while-typing true

###############################################################################
# Window manager & tiling                                                     #
###############################################################################

# Super+arrow window tiling (mutter's built-in snapping).
set_key org.gnome.mutter edge-tiling true

###############################################################################
# Dock (dash-to-dock — Ubuntu's dock)                                        #
###############################################################################

# Smaller dock icons; hide the removable-media mounts from the dock.
set_key org.gnome.shell.extensions.dash-to-dock dash-max-icon-size 40
set_key org.gnome.shell.extensions.dash-to-dock show-mounts false

###############################################################################
# Files (Nautilus)                                                            #
###############################################################################

# Show dotfiles — this is a terminal-first machine; hidden files are normal.
set_key org.gnome.nautilus.preferences show-hidden-files true

###############################################################################
# Privacy                                                                     #
###############################################################################

# Do not keep a "recent files" history.
set_key org.gnome.desktop.privacy remember-recent-files false

###############################################################################
# Power & screen                                                              #
###############################################################################

# A desktop: never suspend on AC. (lid-close-* are no-ops without a lid.)
set_key org.gnome.settings-daemon.plugins.power sleep-inactive-ac-type 'nothing'
set_key org.gnome.settings-daemon.plugins.power lid-close-ac-action 'nothing'

# Screen blanks after 15 idle minutes (0 = never).
set_key org.gnome.desktop.session idle-delay 900

###############################################################################
# Notifications                                                               #
###############################################################################

# Keep notifications off the lock screen.
set_key org.gnome.desktop.notifications show-in-lock-screen false

###############################################################################
# Default terminal                                                            #
###############################################################################

# Route x-terminal-emulator / "Open Terminal Here" at kitty.
set_key org.gnome.desktop.default-applications.terminal exec 'kitty'

###############################################################################
# System limits — the OS-TWEAKS.md nproc/nofile fix, as one idempotent drop-in
# ---------------------------------------------------------------------------
# docs/ubuntu/OS-TWEAKS.md raises `* soft/hard nproc 8192` in limits.conf by
# hand. This writes the same policy as a limits.d drop-in so it survives apt and
# is safe to re-run. Systemd user slices already ship a high TasksMax.
###############################################################################
LIMITS_FILE="/etc/security/limits.d/99-carakan-limits.conf"
if command -v sudo >/dev/null 2>&1; then
    if printf '%s\n' \
        '# Managed by packages/linux/linux.sh — see docs/ubuntu/OS-TWEAKS.md' \
        '*    soft    nproc    8192' \
        '*    hard    nproc    8192' \
        '*    soft    nofile   200000' \
        '*    hard    nofile   200000' \
        | sudo tee "$LIMITS_FILE" >/dev/null 2>&1; then
        echo "Wrote ${LIMITS_FILE} (log out/in for PAM sessions to pick it up)."
    else
        echo "Skipped the limits drop-in (sudo authentication unavailable)." >&2
        echo "Apply it by hand per docs/ubuntu/OS-TWEAKS.md, or re-run under sudo." >&2
    fi
fi

###############################################################################
# Summary                                                                     #
###############################################################################
echo
echo "linux.sh: ${APPLIED} settings applied."
if (( ${#SKIPPED[@]} > 0 )); then
    echo "Skipped (${#SKIPPED[@]}) — not present on GNOME ${GNOME_VER}:"
    printf '  %s\n' "${SKIPPED[@]}"
fi
echo "Done. Log out/in for theme and limits changes to fully apply."