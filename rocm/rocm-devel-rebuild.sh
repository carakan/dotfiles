#!/bin/bash
# Rebuild ~/rocm-devel (global hardlink copy of the venv's rocm-sdk-devel tree) for the
# currently installed SDK. Usage: rocm-devel-rebuild.sh [venv-site-packages-dir]
set -euo pipefail

SP="${1:-/home/carakan/Desktop/ComfyUI/venv/lib/python3.13/site-packages}"
SRC="$SP/_rocm_sdk_devel"
DEST="$HOME/rocm-devel"

[ -d "$SRC" ] || { echo "no _rocm_sdk_devel in $SP"; exit 1; }
echo "=== source: $SRC"
python3 - "$SP" <<'EOF'
import plistlib, pathlib, sys
sp = pathlib.Path(sys.argv[1])
for d in sorted(sp.glob('rocm_sdk_devel-*.dist-info')):
    print("installed:", d.name)
EOF

rm -rf "$DEST"
mkdir -p "$DEST"
cp -al "$SRC/." "$DEST"/

# internal relative symlinks must be resolved against the SOURCE tree, not $DEST
fixed=0
while read -r l; do
  tgt=$(readlink "$l")
  case "$tgt" in
    /*) continue ;;
  esac
  # A relative link target is relative to the LINK's own directory. After the
  # copy that directory is a different one, so resolve the ORIGINAL link (same
  # relative path inside $SRC) and point the copy at the absolute result.
  rel="${l#$DEST/}"
  src="$SRC/$rel"
  tgt=$(readlink "$src" 2>/dev/null || true)
  [ -n "$tgt" ] || continue
  resolved=$(readlink -f "$(dirname "$src")/$tgt" 2>/dev/null || true)
  if [ -n "$resolved" ] && [ -e "$resolved" ]; then
    rm "$l"; ln -s "$resolved" "$l"; fixed=$((fixed+1))
  fi
done < <(find "$DEST" -type l)
echo "=== fixed $fixed relative symlinks"

echo "=== dangling links:"
find "$DEST" -xtype l | head -5
echo "=== size:"; du -sh "$DEST"
echo "=== hip header present:"; ls "$DEST/include/hipblas/hipblas.h" 2>/dev/null || echo "MISSING hipblas.h"
