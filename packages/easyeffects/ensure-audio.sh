#!/usr/bin/env bash
#
# packages/easyeffects/ensure-audio.sh
#
# Autostart helper for EasyEffects. Two jobs, both idempotent:
#
#   1. Start EasyEffects if it is not already running.
#   2. Keep its virtual sink ("Easy Effects Sink") as the default playback
#      device, so media audio is routed through the effect chain that the
#      "Media" preset defines (equalizer -> bass_enhancer -> maximizer).
#
# Why job 2 is needed: EasyEffects creates the sink but never makes it the
# default, and `wpctl set-default` only accepts a numeric node id -- an id
# that changes every time the sink is recreated (an EasyEffects restart). So
# a background poller watches for the sink's id and re-points the default at
# it whenever that id changes. The poller is forked before this script execs
# EasyEffects, so it lives in the login session's cgroup and dies on logout.
#
# The poller only acts when the sink id CHANGES, so it never fights a manual
# default-device switch; it re-asserts after an EasyEffects restart, which is
# the case that silently drops audio back to the un-enhanced hardware sink.
#
# Safe to re-run by hand: if audio stops being enhanced after you restart
# EasyEffects, running this again re-points the default immediately.
#
# Referenced by packages/easyeffects/easyeffects.desktop (symlinked into
# ~/.config/autostart/ by install-linux.yaml).

set -u

SINK_NAME="Easy Effects Sink"

# Background poller: wait for the sink node, then (re)make it the default.
(
    last=""
    while :; do
        id=$(wpctl status 2>/dev/null \
             | grep -oE "[0-9]+\. ${SINK_NAME}" \
             | grep -oE '^[0-9]+' | head -n1)
        if [ -n "$id" ] && [ "$id" != "$last" ]; then
            wpctl set-default "$id" 2>/dev/null && last="$id"
        fi
        sleep 2
    done
) >/dev/null 2>&1 &

# Become EasyEffects so the process is tied to the login session. If one is
# already running, leave it be; the poller above still fixes the default.
if pgrep -x easyeffects >/dev/null 2>&1; then
    exit 0
fi
exec easyeffects
