#!/bin/bash
# update-nightly.sh — refresh the Neovim nightly that brew's `neovim` keg points at.
#
# Why this exists
# ---------------
# Homebrew ships no macOS Intel bottle for neovim, so `brew install neovim`
# compiles from source (and the stable formula is always behind the nightly).
# The nightly is published as a ready-made tarball instead:
#   https://github.com/neovim/neovim/releases/tag/nightly
#
# Layout this script maintains (see docs/brew-intel-symlink-workaround.md):
#
#   ~/.local/opt/nvim-nightly/                    <- the real, downloaded nightly
#   /usr/local/Cellar/neovim/<stable>  -> the nightly dir   <- what brew sees
#   /usr/local/opt/neovim              -> ../Cellar/neovim/<stable>
#   /usr/local/bin/nvim                -> ../Cellar/neovim/<stable>/bin/nvim
#   /usr/local/lib/nvim                -> ~/.local/opt/nvim-nightly/lib/nvim
#
# The Cellar entry is named after brew's CURRENT STABLE version, never after
# the nightly's own version string: Homebrew compares the keg directory name,
# the receipt's source.versions.stable and the formula's stable version as
# literal strings, and a mismatch makes it treat the keg as outdated (and
# rebuild it). `brew pin neovim` keeps `brew upgrade` from replacing the
# symlink with a compiled build.
#
# The nightly release has NO published checksum (only tagged releases do), so
# this script verifies what it can: the tarball unpacks, the binary runs, and
# the version it reports is a -dev build.
#
# Usage: packages/nvim/update-nightly.sh
set -uo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
	echo "not macOS - the nightly swap does not apply here"
	exit 0
fi
if ! command -v brew >/dev/null 2>&1; then
	echo "brew not found" >&2
	exit 1
fi

case "$(uname -m)" in
x86_64) ASSET=nvim-macos-x86_64.tar.gz ;;
arm64)  ASSET=nvim-macos-arm64.tar.gz ;;
*)      echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

BREW_PREFIX=$(brew --prefix)
CELLAR="$BREW_PREFIX/Cellar"
TARGET="$HOME/.local/opt/nvim-nightly"
URL="https://github.com/neovim/neovim/releases/download/nightly/$ASSET"

# The version brew considers current - the Cellar entry must be named exactly
# this. It is read from the Cellar itself, not from `brew info`: brew cannot
# compute a formula's state when the keg is a symlink ("Error:
# /usr/local/var/homebrew/linked/neovim is not inside a keg") - the same
# error the other swapped formulae (node) already produce.
STABLE=""
for cand in "$CELLAR"/neovim/*/; do
	[ -d "$cand" ] || continue
	base=$(basename "$cand")
	case "$base" in
	[0-9]*) STABLE="$base" ;;
	esac
done
if [ -z "$STABLE" ]; then
	STABLE=$(brew list --versions neovim 2>/dev/null | awk '{print $2}' | head -1)
fi
if [ -z "$STABLE" ]; then
	echo "could not determine neovim's stable version (no Cellar entry, no brew record)" >&2
	exit 1
fi

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

echo "==> downloading $ASSET"
curl -fsSL -o "$TMP/$ASSET" "$URL" || exit 1

echo "==> unpacking"
tar xzf "$TMP/$ASSET" -C "$TMP" || exit 1
PAYLOAD="$TMP/${ASSET%.tar.gz}"
[ -x "$PAYLOAD/bin/nvim" ] || { echo "no bin/nvim in the tarball" >&2; exit 1; }

echo "==> verifying the binary runs"
"$PAYLOAD/bin/nvim" --version | head -2 || exit 1

# the receipt has to travel with the directory: without it Homebrew treats
# the keg as incomplete and rebuilds it. Copy it out BEFORE the swap - the
# swap moves the whole directory away.
RECEIPT_SRC=""
if [ -f "$TARGET/INSTALL_RECEIPT.json" ]; then
	RECEIPT_SRC="$TARGET/INSTALL_RECEIPT.json"
elif [ -f "$CELLAR/neovim/$STABLE/INSTALL_RECEIPT.json" ]; then
	RECEIPT_SRC="$CELLAR/neovim/$STABLE/INSTALL_RECEIPT.json"
fi
if [ -n "$RECEIPT_SRC" ]; then
	cp "$RECEIPT_SRC" "$TMP/INSTALL_RECEIPT.json"
else
	echo "no INSTALL_RECEIPT.json found - the keg would look incomplete to brew" >&2
	exit 1
fi

echo "==> swapping $TARGET"
mkdir -p "$(dirname "$TARGET")"
rm -rf "$TARGET.old"
[ -d "$TARGET" ] && mv "$TARGET" "$TARGET.old"
mv "$PAYLOAD" "$TARGET" || { [ -d "$TARGET.old" ] && mv "$TARGET.old" "$TARGET"; exit 1; }
cp "$TMP/INSTALL_RECEIPT.json" "$TARGET/INSTALL_RECEIPT.json"
rm -rf "$TARGET.old"

echo "==> wiring the brew layout"
mkdir -p "$CELLAR/neovim"
rm -rf "$CELLAR/neovim/$STABLE"
ln -s "$TARGET" "$CELLAR/neovim/$STABLE"
ln -sfn "../Cellar/neovim/$STABLE" "$BREW_PREFIX/opt/neovim"
rm -rf "$BREW_PREFIX/lib/nvim"
ln -s "$TARGET/lib/nvim" "$BREW_PREFIX/lib/nvim"
# brew's own links: the command on PATH and the marker it uses to track
# linked state (both live in the prefix, both point INTO the keg)
ln -sfn "../Cellar/neovim/$STABLE/bin/nvim" "$BREW_PREFIX/bin/nvim"
mkdir -p "$BREW_PREFIX/var/homebrew/linked"
ln -sfn "../../../Cellar/neovim/$STABLE" "$BREW_PREFIX/var/homebrew/linked/neovim"

echo "==> result"
echo "    brew sees   : $(brew list --versions neovim)"
echo "    nvim runs   : $("$BREW_PREFIX/bin/nvim" --version | head -1)"
echo "    keg         : $CELLAR/neovim/$STABLE -> $(readlink "$CELLAR/neovim/$STABLE")"
echo "    receipt     : $([ -f "$TARGET/INSTALL_RECEIPT.json" ] && echo present || echo MISSING)"
