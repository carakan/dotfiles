#!/usr/bin/env bash
# apply-settings.sh — apply the repo's FineTune audio configuration.
#
# FineTune (MinecraftNerrd1337 fork, v2.x) stores its settings in
#   ~/Library/Application Support/FineTune/settings.json
# and only reads it at launch; the app caches settings in memory and rewrites
# the file on change/quit. Quit FineTune first, run this, then launch it.
#
# What it sets:
#   - Loudness Compensation + Loudness Equalization (ISO 226:2023 dynamic
#     bass/treble correction at low volume) on
#   - the built-in "Acoustic" 10-band preset (gentle warm low-mids + natural
#     sparkle; gains [0,1,2,2,1,0,1,2,2,1]) for every installed audio app
#   - the AutoEQ Super Review preset for Sony WH-1000XM6 (stored as a user
#     preset with a stable id, not an imported file) attached to the
#     headset's CoreAudio UID (58-18-62-3B-DD-48:output), using the Exact
#     biquad engine (no latency, exact at the device rate)
#
# Idempotent: existing app volumes/routes/presets are preserved and a backup
# of the previous settings.json is written to ~/.local/state/finetune/.
# Launch at Login is not writable here: toggle Settings -> General once (it
# goes through SMAppService and the app mirrors it into settings.json).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETTINGS="$HOME/Library/Application Support/FineTune/settings.json"
STATE_DIR="$HOME/.local/state/finetune"

if pgrep -x FineTune >/dev/null 2>&1; then
  echo "FineTune is running — quit it from the menu bar panel (Quit), then rerun." >&2
  exit 1
fi

if [[ ! -f "$SETTINGS" ]]; then
  echo "No $SETTINGS yet — launch FineTune once, quit it, then rerun." >&2
  exit 1
fi

command -v jq >/dev/null 2>&1 || { echo "jq is required" >&2; exit 1; }

mkdir -p "$STATE_DIR"
cp "$SETTINGS" "$STATE_DIR/settings-$(date +%Y%m%d-%H%M%S).json"

# Acoustic preset (FineTune/Models/EQPreset.swift): 31.25,62.5,125,250,500,1k,2k,4k,8k,16k Hz
ACOUSTIC='[0,1,2,2,1,0,1,2,2,1]'

# Sony WH-1000XM6 AutoEQ profile (Super Review, the profile FineTune's catalog
# dedup picks since Super Review outranks Kuulokenurkka in its priority list).
# Stored as a "created" user preset under a stable id: an "imported" entry
# would be re-parsed from the txt at launch with float32 Q values and the app
# would split it into a fresh UUID preset on every launch.
# Source profile text: packages/finetune/$XM6_ID.txt
XM6_ID="sony-wh-1000xm6-super-review"
XM6_NAME="Sony WH-1000XM6"
XM6_UID="58-18-62-3B-DD-48:output"

# Bundle IDs (FineTune persistenceIdentifier = bundleID) of installed apps that play audio.
APPS=(
  com.apple.Music
  com.apple.Safari
  com.apple.TV
  com.apple.podcasts
  com.colliderli.iina
  com.google.Chrome
  com.hnc.Discord
  com.spotify.client
  company.thebrowser.Browser
  net.whatsapp.WhatsApp
  org.mozilla.firefox
  org.mozilla.firefoxdeveloperedition
  org.videolan.vlc
  us.zoom.xos
)

apps_json=$(printf '%s\n' "${APPS[@]}" | jq -R . | jq -s .)

tmp=$(mktemp "${TMPDIR:-/tmp}/finetune-settings.XXXXXX")
trap 'rm -f "$tmp"' EXIT

jq --argjson apps "$apps_json" --argjson gains "$ACOUSTIC" \
   --arg pid "$XM6_ID" --arg pname "$XM6_NAME" --arg uid "$XM6_UID" '
  .appSettings.loudnessCompensationEnabled = true
  | .appSettings.loudnessEqualizationEnabled = true
  | reduce $apps[] as $app (.; .appEQSettings[$app] = {bandGains: $gains, isEnabled: true})
  | .autoEQUserProfiles[$pid] = {
      id: $pid,
      name: $pname,
      source: "created",
      preampDB: -4.6,
      measuredBy: "Super Review",
      optimizedSampleRate: 44100,
      kind: "parametric",
      engine: "matchedBiquad",
      curve: [],
      filters: [
        {type:"lowShelf", frequency:105,   gainDB:-8.3, q:0.70},
        {type:"peaking",  frequency:171,   gainDB:-4.9, q:0.99},
        {type:"peaking",  frequency:648,   gainDB:2.5,  q:0.63},
        {type:"peaking",  frequency:2499,  gainDB:-5.2, q:1.50},
        {type:"peaking",  frequency:5689,  gainDB:4.1,  q:0.40},
        {type:"highShelf",frequency:10000, gainDB:3.3,  q:0.70},
        {type:"peaking",  frequency:4137,  gainDB:1.3,  q:3.44},
        {type:"peaking",  frequency:6747,  gainDB:-2.2, q:3.84},
        {type:"peaking",  frequency:1496,  gainDB:-1.5, q:3.88},
        {type:"peaking",  frequency:1151,  gainDB:1.4,  q:4.07}
      ]
    }
  | .deviceAutoEQ[$uid] = {profileID: $pid, isEnabled: true}
' "$SETTINGS" > "$tmp"
# Drop a stale imported-file template with the same id (older script version)
# and any UUID preset the app split from it; deviceAutoEQ now points to $pid.
jq --arg pid "$XM6_ID" '
  .autoEQUserProfiles |= with_entries(select(
    .key == $pid or (.value.templateID // "") != $pid
  ))
  | .unopenedAutoEQProfiles -= [$pid]
' "$tmp" > "$tmp.clean" && mv "$tmp.clean" "$tmp"
mv "$tmp" "$SETTINGS"
trap - EXIT

echo "Applied: Loudness Compensation on; Acoustic EQ on ${#APPS[@]} apps; Sony WH-1000XM6 AutoEQ preset attached."
echo "Backup: $STATE_DIR/"
echo "Next: launch FineTune and grant Screen & System Audio Recording if prompted."
