#!/bin/bash
# Rebuild cupy from source against the ROCm 10.2 venv SDK (HIP mode, gfx1030).
# Requires: system ROCm installed (for /opt/rocm/bin/hipcc) and ~/rocm-devel rebuilt.
set -euo pipefail

VENV="${1:-/home/carakan/Desktop/ComfyUI/venv}"
SP="$VENV/lib/python3.13/site-packages"
export CUPY_INSTALL_USE_HIP=1
export ROCM_HOME="$HOME/rocm-cupy"
export CUPY_CACHE_DIR="$HOME/.cache/cupy-jit-cache"

mkdir -p "$HOME/rocm-cupy"
ln -sfn "$HOME/rocm-devel/include" "$HOME/rocm-cupy/include"
# The SYSTEM ROCm is required: the HIP device library (libdevice/ocml.bc) and
# the bitcode live only there — the pip rocm-sdk-core wheel has no libdevice,
# and hipcc then fails with "cannot find ROCm device library". The venv SDK
# supplies the headers/libs, the system install supplies the device library.
ROCM_BIN=/opt/rocm/bin
ROCM_LIB=/opt/rocm/lib
if [ ! -x "$ROCM_BIN/hipcc" ]; then
  echo "ERROR: no system ROCm at /opt/rocm — install ROCm 10.2 first:"
  echo "  sudo bash /home/carakan/upgrade-backup-20261212/post-upgrade-system.sh"
  exit 1
fi
ln -sfn "$ROCM_BIN" "$HOME/rocm-cupy/bin"
ln -sfn "$ROCM_LIB" "$HOME/rocm-cupy/lib"

export HIP_PATH="$("$ROCM_BIN/hipconfig" -p 2>/dev/null || echo "$SP/_rocm_sdk_core")"
export CPATH="$SP/_rocm_sdk_devel/include:$SP/_rocm_sdk_core/include:${CPATH:-}"
export LIBRARY_PATH="$SP/_rocm_sdk_devel/lib:$SP/_rocm_sdk_libraries/lib:$SP/_rocm_sdk_core/lib:${LIBRARY_PATH:-}"

echo "=== unversioned .so symlinks in the core lib dir"
cd "$SP/_rocm_sdk_core/lib"
for f in *.so.*; do base="${f%%.*}"; [ -e "$base.so" ] || ln -s "$f" "$base.so"; done

echo "=== uninstall existing cupy"
"$VENV/bin/pip" uninstall -y cupy cupy-cuda12x || true

echo "=== build cupy (source, HIP)"
cd "$VENV"
"$VENV/bin/pip" install --no-binary cupy --no-cache-dir cupy -v

echo "=== import test"
"$VENV/bin/python" -c "import cupy; print('cupy', cupy.__version__)"
echo "=== DONE"
