# ComfyUI on ROCm — operations runbook (RX 6800 XT / gfx1030)

Day-to-day operation, failure modes, thermal stack, and the measured performance
envelope of the ComfyUI install. Install/SDK/flash-attn internals live in
`pytorch-rocm.md`; this file covers everything that happens *while running*.
Last verified: 2026-10-08 on ComfyUI 0.39.2, torch 2.14.0+rocm10.1.0.

---

## Launch

```sh
./runme.sh     # or: systemctl-style supervisor / terminal
```

`runme.sh` is the single source of truth for the environment. What it sets, and
why it must stay:

| setting | reason |
|---|---|
| `HSA_ENABLE_SDMA=0` | SDMA queues unreliable on this ASIC/driver pairing |
| `MIOPEN_DEBUG_CONV_GEMM=0` | gfx1030 has no hipBLASLt Tensile kernels; MIOpen's GemmV2 solver creates a hipBLASLt handle whose init dies on missing `TensileLibrary_lazy_gfx1030.dat` → `miopenStatusInternalError`. Disabling the Gemm family makes find() pick HIP implicit-GEMM kernels |
| `TORCH_BLAS_PREFER_HIPBLASLT=0` | same missing-Tensile root cause |
| `GPU_ARCHS="gfx1030"` | aiter JIT rejects unlisted archs (`KeyError: Unknown GPU architecture`); also needs the site-packages patches in `pytorch-rocm.md` |
| `TORCHINDUCTOR_*` (CK,TRITON,ROCBLAS / BEST) | max-autotune GEMM search space for torch.compile |
| `CUPY_CACHE_DIR=~/.cache/cupy-jit-cache` | JIT cache; a stray `cupy-cuda12x` instead of the HIP build → `cudaErrorInsufficientDriver` (see `cupy-rocm.md`) |
| **no** `PYTORCH_HIP_ALLOC_CONF` | deliberately unset: `expandable_segments:True` caused nondeterministic solid-black renders on ROCm 10 nightly (same seed → sometimes clean, sometimes black). Defaults are correct |
| `--cache-none --disable-smart-memory --disable-pinned-memory` | RAM/VRAM policy tuned for 64 GB RAM + 16 GB VRAM video workloads |
| `--use-flash-attention` | SDPA (AOTriton/CK) is 4–6x slower on RDNA2 — see table in `pytorch-rocm.md` |
| `--enable-dynamic-vram --enable-manager --enable-manager-legacy-ui` | current staging policy + Manager with legacy UI |
| post-boot warmup render | first heavy GPU workload after cold boot can render corrupt (solid colors/torn bands); the throwaway 4-step render absorbs it. Images land in `output/warmup/` |
| `faulthandler` + SIGUSR1 | `kill -USR1 <pid>` dumps all thread stacks to the log (diagnoses CPU-spins) |

Session log: `logs/comfy_YYYYmmdd_HHMMSS.log` (every "Prompt executed" line).

---

## Failure modes (seen on this machine, with recovery)

**`hipErrorLaunchFailure` — session-wide teardown.** A device-side fault in one
process takes down the *entire desktop session* (driver-level, not
per-process). Confirmed 2026-10-08: a standalone benchmark process doing fp16
`conv3d` on the 512-ch upscaler shape killed the session; a fresh process ran
the identical conv cleanly minutes later — transient driver fault, not
hardware damage. Same signature explains earlier "mystery" ComfyUI deaths
(servers vanish without exit code, journald shows `kfd_process_wq_release`
cleanup). **Recovery:** log back in, `./runme.sh`, done. Verify GPU health
first with a fresh-process matmul+conv probe before blaming hardware.

**STANDING RULE: no standalone GPU test processes.** Ever. GPU experiments go
through the running server's render path (API prompt with changed seed), or
they can log off the desktop. This rule exists because of the event above.

**First render after cold boot corrupt** — absorbed by the runme.sh warmup.
If a render still comes out black/solid-color: run it a second time before
investigating anything else.

**Black renders, nondeterministic** — only ever seen with
`PYTORCH_HIP_ALLOC_CONF=expandable_segments:True`. Keep it unset.

**fp16 NaN in MiniMax H3 pass-1** — model-inherent activation overflow, not a
stack bug. Retested 2026-10-07 on ROCm 10.1/torch 2.14: still NaNs (upscaler
guard fires). Model runs fp32; `supported_inference_dtypes` note in
`comfy/supported_models.py`.

**MIOpen first-conv slowdown after a ROCm bump** — kernel cache rebuild, one
render ~2x slower once. Benign.

**Benign log lines** (ignore): `CK grouped conv library not found ...
libMIOpenCKGroupedConv_gfx1030.so`, `aiter Triton ops only: CK and HIP ops
skipped`, `comfyregistry` connect warnings with `--disable-api-nodes`.

**Diagnosis aids:** `kill -USR1 <pid>` (thread stacks), `gpu-fan status`
(temps/power/fan), `journalctl -k | grep -iE 'amdgpu|gpu fault|page fault'`,
`logs/comfy_*.log` for per-prompt timing.

---

## Thermal stack (scripts in `~/dotfiles/gpu/`)

| unit | job | install |
|---|---|---|
| `gpu-undervolt.service` | boot-time v/f curve fix (stock curve hits thermal limit at 2.5 GHz); also writes the 255 W cap | see `OS-TWEAKS.md` |
| `gpu-fan.service` | junction-driven fan curve; **self-healing**: re-asserts `pwm1_enable=1` every 2 s cycle — amdgpu driver resets flip the control back to auto and silently ignore pwm writes (symptom: `amdgpu: manual fan speed control should be enabled first` in journald + stock fan behavior) | `sudo install -m755 ~/dotfiles/gpu/gpu-fan /usr/local/sbin/ && sudo install -m644 ~/dotfiles/gpu/gpu-fan.service /etc/systemd/system/ && sudo systemctl enable --now gpu-fan` |

There is no `thermal-guard.service`: `~/dotfiles/gpu/thermal-guard` is a
standalone script that only logs temperatures, it has no unit and never runs.
The render-time 255 W clamp is the `power1_cap` write in `gpu-undervolt`.

Check state: `gpu-fan status` must show `mode=manual`. If `mode=auto` with the
service active, the installed copy predates the pwm1_enable fix — reinstall.

---

## Performance envelope (measured 2026-10-08, warm, MiniMax H3 video pipeline)

Per-node timing of a Pro render (5 frames @ 0.6 MP, 102 s total):

| node | time | share |
|---|---|---|
| pass-1 + refine sampling | 66 s | 65% |
| VAE video decode | 19.3 s | 19% |
| learned latent upscaler | 8.2 s | 8% |
| RIFE VFI + audio decode + mux | 4.6 s | 4% |

Closed questions — do not re-run these experiments:

- **fp16 DiT compute**: NaNs, model-inherent (see above). fp16 accumulation:
  gated to fp16-whitelisted models; no effect here.
- **VAEDecodeTiled**: 17.9 s vs 19.3 s full decode at 5 frames — no speed win
  (it exists for VRAM, not speed).
- **torch.compile on the upscaler**: benchmark attempt crashed the session
  (see hipErrorLaunchFailure). Off the table on this stack.
- **INT8 GEMM**: gfx1030 assumed to lack working INT8 GEMM;
  `ComfyUI-INT8-Fast-ROCM` patches it to a Triton fallback that measured 5x
  slower.
- **Cache**: `--cache-none` trades ~46 s/render of node-cache savings for RAM
  headroom — deliberate for video-sized latents.
- Remaining open lever (untested): `VAEDecodeTiled` with
  `temporal_size: 32` on 73-frame renders only — plausibly wins if the 75-frame
  decode is memory-bound; costs one 22-minute render to measure.

---

## Services inventory

| what | where | persistence |
|---|---|---|
| ComfyUI | `~/Desktop/ComfyUI/runme.sh` | manual / terminal |
| SmartGallery DAM (gallery, favorites, ratings; http://127.0.0.1:8189/galleryout/) | `~/Desktop/SmartGallery` + `~/dotfiles/services/smartgallery.service` | systemd (optional install) |
| fan / undervolt / thermal guard | `~/dotfiles/gpu/` | systemd |
| rocm-devel headers (`~/rocm-devel`, env.sh in ~/.zshrc) | see `pytorch-rocm.md` | files on disk |

SmartGallery notes: watches a single root (`output/`) and follows symlinks —
external archives are attached via `ln -s /media/.../outputs output/WDATA`.
Deletes are permanent (trash disabled) and hit the real file.

---

## Ubuntu 26.04 LTS upgrade runbook (planned, NOT executed)

Decision 2026-10-08: stay on 24.04 for now; this is the plan for later.

1. **Backup with real rollback** — `do-release-upgrade` has no undo.
   Timeshift snapshot, or `rsync -a` of `/home/carakan` (dotfiles, venv,
   ComfyUI repo; `models/` optional) + `/etc`.
2. **Python 3.13 via asdf** (user decision — not apt): install asdf, add
   python plugin, `asdf install python 3.13.9`, recreate/retarget the venv
   against the asdf interpreter. The venv is 3.13-specific; 26.04 defaults to
   3.14 but 3.13 stays in the archive if apt is preferred instead.
3. **`/opt/rocm` orphan audit** (pre-flight, read-only): 32 dpkg
   rocm/amdgpu packages with the AMD apt repo already removed — the release
   upgrader will offer to delete them. Audit what actually loads from
   `/opt/rocm` at runtime (expected: nothing; the venv's TheRock wheels bundle
   their own libs). Strip `ROCM_PATH`/`hipconfig` lines from `runme.sh` if
   confirmed unused.
4. **Kernel**: no DKMS here (in-tree amdgpu) — nothing to rebuild, but KFD/
   amdgpu behavior changes. The hipErrorLaunchFailure instability exists on
   the current kernel; the new one may improve or worsen it. Unknown until
   tested.
5. **Post-upgrade smoke sequence, in order**: `./venv/bin/python -c "import
   torch; print(torch.cuda.is_available())"` → `./runme.sh` → warmup render
   succeeds → one real video render → `gpu-fan status` shows `mode=manual`
   → journalctl shows no new amdgpu faults.
