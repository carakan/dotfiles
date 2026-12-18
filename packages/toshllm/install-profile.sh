#!/usr/bin/env bash
# install-profile.sh - install (or update) ToshLLM engine profiles from this repo.
#
#   packages/toshllm/install-profile.sh [profile.json ...] [--activate]
#
# ToshLLM keeps its engine profiles in the app's defaults domain
# `dev.engel.toshllm`, key `multiServerProfiles` (a JSON array, one object per
# profile, each with a `name`, an `id` and the engine knobs the app turns into
# llama-server flags). The UI edits that array; this script writes the same
# array so a profile can be versioned here and applied without clicking
# through the app.
#
# App 0.89.0 renamed that key: it now writes `multiServerProfiles` and ignores
# the older `profiles` key, so a profile installed under the old name silently
# disappears. The script detects which key the installed app uses (the one it
# already has in its plist) and writes that one.
#
# Without arguments every profile in packages/toshllm/profiles/ is installed
# and "qwen4" is activated when it is among them. With explicit files only
# those are installed, and --activate selects the last one.
#
# Idempotent: a profile with the same `name` is replaced in place and keeps its
# `id` (the app identifies profiles by id, so a stable id means the app's
# selection survives a re-install). The plist is backed up before every write.
#
# The app caches its defaults in memory: the profile only takes effect after
# ToshLLM is restarted, and the ENGINE has to be restarted for the new flags to
# reach llama-server (the engine command line is built when the engine starts).
# Install *after* quitting the app, or the app writes its cached copy back.
#
# Exit codes: 0 ok, 1 bad usage / missing file, 2 the app's plist is missing.
set -euo pipefail

DOMAIN="dev.engel.toshllm"
PLIST="$HOME/Library/Preferences/$DOMAIN.plist"
BACKUP_DIR="${BACKUP_DIR:-$HOME/.local/state/toshllm}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

profile_files=()
activate=0
for arg in "$@"; do
  case "$arg" in
    --activate) activate=1 ;;
    -h|--help) sed -n '2,26p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) profile_files+=("$arg") ;;
  esac
done
if [ "${#profile_files[@]}" -eq 0 ]; then
  while IFS= read -r f; do profile_files+=("$f"); done < <(ls -1 "$REPO_DIR"/profiles/*.json)
  activate_name="qwen4"
  activate=1
else
  activate_name="$(basename "${profile_files[${#profile_files[@]}-1]}" .json)"
fi

[ "${#profile_files[@]}" -gt 0 ] || { echo "no profile files found in $REPO_DIR/profiles" >&2; exit 1; }
for f in "${profile_files[@]}"; do
  [ -f "$f" ] || { echo "profile file not found: $f" >&2; exit 1; }
done
[ -f "$PLIST" ] || { echo "ToshLLM preferences not found: $PLIST" >&2; exit 2; }

mkdir -p "$BACKUP_DIR"
backup="$BACKUP_DIR/$DOMAIN.plist.$(date +%Y%m%d-%H%M%S).bak"
cp "$PLIST" "$backup"
echo "backup: $backup"

python3 - "$DOMAIN" "$activate" "$activate_name" "${profile_files[@]}" <<'PY'
import json, os, plistlib, subprocess, sys, uuid

domain, activate = sys.argv[1], sys.argv[2] == "1"
activate_name, paths = sys.argv[3], sys.argv[4:]
plist_path = os.path.expanduser("~/Library/Preferences/%s.plist" % domain)

with open(plist_path, "rb") as fh:
    plist = plistlib.load(fh)

key = "multiServerProfiles" if "multiServerProfiles" in plist else "profiles"
raw = plist.get(key) or plist.get("multiServerProfiles") or plist.get("profiles") or b"[]"
profiles = json.loads(raw.decode("utf-8") if isinstance(raw, bytes) else raw)

for path in paths:
    with open(path) as fh:
        new = json.load(fh)
    name = new["name"]
    existing = next((p for p in profiles if p.get("name") == name), None)
    if existing and existing.get("id"):
        new["id"] = existing["id"]      # keep the app's identity for this name
    else:
        new.setdefault("id", str(uuid.uuid4()).upper())
    profiles = [p for p in profiles if p.get("name") != name] + [new]
    print("profile %r installed" % name)

payload = json.dumps(profiles, separators=(",", ":")).encode()
subprocess.run(["defaults", "write", domain, key, "-data", payload.hex()], check=True)
print("written to key %r" % key)
print("%d profiles in the domain" % len(profiles))

if activate and any(json.load(open(p)).get("name") == activate_name for p in paths):
    subprocess.run(["defaults", "write", domain, "activeProfileName", "-string", activate_name], check=True)
    print("activeProfileName set to %r (restart ToshLLM to load it)" % activate_name)
PY

if pgrep -x ToshLLM >/dev/null 2>&1; then
  echo "note: ToshLLM is running - restart the app, then restart the engine, to apply."
fi
