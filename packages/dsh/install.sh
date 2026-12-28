#!/usr/bin/env bash
# install.sh - install the DeepSeek Harness (DSH) desktop app and wire local qwen4.
#
#   packages/dsh/install.sh
#
# Installs DSH as the *standalone desktop app* (the user-facing deliverable) and
# points it at the local qwen4 model served by NoTensorStrata (strata-q40,
# OpenAI-compatible at http://127.0.0.1:23420/v1).
#
# Every step is idempotent - safe to re-run:
#
#   1. Download the DSH AppImage to ~/.local/opt/dsh/dsh.AppImage if absent
#      (https://download.deepseek.com/desktop/dsh-latest-linux-x64.AppImage).
#   2. Extract it to ~/.local/opt/dsh/squashfs-root/ if absent. FUSE *mounting*
#      is blocked in this host's shell context (fusermount: "Operation not
#      permitted"), so the raw .AppImage will not launch; `--appimage-extract`
#      does not need FUSE and unpacks the app, which then runs from the
#      extracted AppRun. Never launch the raw .AppImage on this host.
#   3. Symlink ~/.dsh/cordis.patch.yml -> this repo's cordis.patch.yml. That is
#      the HOME patch: it applies to EVERY profile (desktop/web/headless),
#      inserting the qwen4-local provider and overriding the default model.
#   4. Ensure ~/.dsh/.credentials.yaml has `version: 1` and a
#      `refs: STRATA_API_KEY: <key>` entry, sourced from ~/.config/strata-q40/env.
#      The managed store is what the GUI app authenticates with (a GUI launch
#      inherits no shell env; only the headless route reads launch env). The app
#      also writes `records:` there at runtime; this script preserves them.
#   5. Write ~/.local/share/applications/deepseek-harness.desktop with absolute
#      Exec/Icon paths into the extracted app, so it appears in the app menu and
#      handles dsh:// links.
#
# The npm route (`npm i -g @deepseek-ai/dsh`, needs --allow-scripts for native
# modules like node-pty) is a supported headless/CLI alternative; both routes
# read the same ~/.dsh config. The desktop AppImage is the primary route here.
#
# Verify:
#   - Desktop: launch "DeepSeek Harness" from the app menu, or run
#     ~/.local/opt/dsh/squashfs-root/AppRun. The model selector must read
#     "Qwen4-35B-A3B (local)".
#   - Headless proof (uses launch env, NOT the store):
#       set -a; . ~/.config/strata-q40/env; set +a
#       dsh --profile headless --json "Reply with exactly: OK"
#
# Exit codes: 0 ok, 1 missing prerequisite, 2 download failed.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPT_DIR="$HOME/.local/opt/dsh"
APPIMAGE="$OPT_DIR/dsh.AppImage"
SQUASH="$OPT_DIR/squashfs-root"
APPRUN="$SQUASH/AppRun"
APPIMAGE_URL="https://download.deepseek.com/desktop/dsh-latest-linux-x64.AppImage"
STRATA_ENV="$HOME/.config/strata-q40/env"
DSH_HOME="$HOME/.dsh"
CRED="$DSH_HOME/.credentials.yaml"
DESK_DIR="$HOME/.local/share/applications"
DESK="$DESK_DIR/deepseek-harness.desktop"

command -v curl >/dev/null 2>&1    || { echo "curl not found" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "python3 not found" >&2; exit 1; }

# 1. AppImage ---------------------------------------------------------------
mkdir -p "$OPT_DIR"
if [ ! -f "$APPIMAGE" ]; then
  echo "downloading DSH AppImage (~412 MB) from $APPIMAGE_URL ..."
  curl -fL --retry 3 -o "$APPIMAGE.part" "$APPIMAGE_URL" || { echo "download failed" >&2; exit 2; }
  mv "$APPIMAGE.part" "$APPIMAGE"
fi
chmod +x "$APPIMAGE"

# 2. Extract (no FUSE needed for --appimage-extract) ------------------------
if [ ! -d "$SQUASH" ]; then
  echo "extracting AppImage -> $SQUASH ..."
  (cd "$OPT_DIR" && "$APPIMAGE" --appimage-extract >/dev/null)
fi
[ -x "$APPRUN" ] || { echo "AppRun missing after extract: $APPRUN" >&2; exit 1; }

# 3. Home patch symlink (the repo copy is the source of truth) -------------
PATCH_SRC="$REPO_DIR/cordis.patch.yml"
PATCH_DST="$DSH_HOME/cordis.patch.yml"
mkdir -p "$DSH_HOME"
[ -f "$PATCH_SRC" ] || { echo "missing $PATCH_SRC" >&2; exit 1; }
if [ ! -L "$PATCH_DST" ] || [ "$(readlink "$PATCH_DST")" != "$PATCH_SRC" ]; then
  rm -f "$PATCH_DST"
  ln -s "$PATCH_SRC" "$PATCH_DST"
  echo "linked $PATCH_DST -> $PATCH_SRC"
fi

# 4. Credentials store: version + refs STRATA_API_KEY, preserving records ---
[ -f "$STRATA_ENV" ] || { echo "missing $STRATA_ENV (strata-q40 key)" >&2; exit 1; }
STRATA_KEY="$(sed -nE 's/^export[[:space:]]+STRATA_API_KEY=//p; s/^STRATA_API_KEY=//p' "$STRATA_ENV" | head -1)"
[ -n "$STRATA_KEY" ] || { echo "STRATA_API_KEY not found in $STRATA_ENV" >&2; exit 1; }
python3 - "$CRED" "$STRATA_KEY" <<'PY'
import sys, re
cred, key = sys.argv[1], sys.argv[2]
try:
    lines = open(cred).read().splitlines()
except FileNotFoundError:
    lines = []
has_ver = any(re.match(r'^version:', l) for l in lines)
has_key = any(re.match(r'^\s+STRATA_API_KEY:', l) for l in lines)
if has_key and has_ver:
    sys.exit(0)  # already wired; leave the app's records untouched
out = []
refs_i = next((i for i, l in enumerate(lines) if re.match(r'^refs:\s*$', l)), None)
if not has_key:
    if refs_i is not None:
        for i, l in enumerate(lines):
            out.append(l)
            if i == refs_i:
                out.append('  STRATA_API_KEY: ' + key)
    else:
        ver_i = next((i for i, l in enumerate(lines) if re.match(r'^version:', l)), None)
        if ver_i is not None:
            for i, l in enumerate(lines):
                out.append(l)
                if i == ver_i:
                    out.append('refs:')
                    out.append('  STRATA_API_KEY: ' + key)
        else:
            out = ['refs:', '  STRATA_API_KEY: ' + key] + lines
else:
    out = list(lines)
if not has_ver:
    out = ['version: 1'] + out
with open(cred, 'w') as f:
    f.write('\n'.join(out) + '\n')
PY
chmod 600 "$CRED"

# 5. Desktop entry (absolute paths into the extracted app) -----------------
mkdir -p "$DESK_DIR"
cat > "$DESK" <<EOF
[Desktop Entry]
Name=DeepSeek Harness
Comment=DeepSeek Harness desktop (local qwen4 via strata-q40)
Exec=$APPRUN %U
Terminal=false
Type=Application
Icon=$SQUASH/deepseek-harness.png
StartupWMClass=deepseek-harness
MimeType=x-scheme-handler/dsh;
Categories=Development;
EOF
command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$DESK_DIR" 2>/dev/null || true

echo "DSH installed."
echo "  app:    $APPRUN"
echo "  config: $PATCH_DST -> $PATCH_SRC"
echo "  creds:  $CRED (STRATA_API_KEY ref present)"
echo "  menu:   $DESK"