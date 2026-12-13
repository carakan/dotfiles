#!/usr/bin/env bash
# install-fff-mcp.sh — install the fff-mcp MCP server binary (dmtrKovalenko/fff).
#
# Why: packages/omp/agent/mcp.json launches the MCP server by the bare name
# "fff-mcp" (PATH-resolved) so one config serves macOS (/usr/local/bin) and
# Linux (~/.local/bin). On Linux crates.io is unreachable (AGENTS.md §1), so
# `cargo install fff-mcp` cannot build here; this fetches the prebuilt release
# binary from GitHub releases instead and verifies its sha256.
#
# Idempotent: re-running re-downloads and overwrites; it skips the download
# when the installed binary already reports the latest release tag.
#
# Usage: bash packages/omp/install-fff-mcp.sh
set -euo pipefail

case "$(uname -s)" in
  Linux) ;;
  *) echo "fff-mcp installer: not applicable on $(uname -s) (macOS keeps /usr/local/bin/fff-mcp)"; exit 0 ;;
esac

case "$(uname -m)" in
  x86_64)        arch="x86_64-unknown-linux-gnu" ;;
  aarch64|arm64) arch="aarch64-unknown-linux-gnu" ;;
  *) echo "fff-mcp installer: unsupported arch $(uname -m)"; exit 1 ;;
esac

repo="dmtrKovalenko/fff"
tag="$(curl -sL --max-time 20 "https://api.github.com/repos/$repo/releases/latest" \
  | sed -n 's/.*"tag_name": "\([^"]*\)".*/\1/p' | head -1)"
[ -n "$tag" ] || { echo "fff-mcp installer: could not resolve latest release tag"; exit 1; }
base="https://github.com/$repo/releases/download/$tag"
dest="$HOME/.local/bin/fff-mcp"

have="$(command -v fff-mcp || true)"
if [ -n "$have" ] && "$have" --version 2>/dev/null | grep -qF "${tag#v}"; then
  echo "fff-mcp already at $tag ($have) — nothing to do"
  exit 0
fi

mkdir -p "$HOME/.local/bin"
tmp="$(mktemp)"
curl -sL --max-time 120 -o "$tmp"       "$base/fff-mcp-$arch"
curl -sL --max-time 30  -o "$tmp.sha256" "$base/fff-mcp-$arch.sha256"
pub="$(awk '{print $1}' "$tmp.sha256")"
got="$(sha256sum "$tmp" | awk '{print $1}')"
[ "$pub" = "$got" ] || { echo "fff-mcp installer: sha256 mismatch"; exit 1; }
install -m 755 "$tmp" "$dest"
rm -f "$tmp" "$tmp.sha256"
echo "installed fff-mcp $tag -> $dest"
"$dest" --version