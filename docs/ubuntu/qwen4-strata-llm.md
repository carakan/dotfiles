# Local LLM: Qwen4-35B-A3B (abliterated) on the RX 6800 XT — Strata plan

> **Status: PLANNED 2026-12-12 — not installed yet.** This runbook was written
> while the Ubuntu 26.04.1 + ROCm 10.2 upgrade was still running. Nothing here
> has been executed on this box; every number below is quoted from the upstream
> repos and the community reports named next to it. Mark each step as verified
> as it happens.

Goal: run an **uncensored (abliterated) Qwen4-35B-A3B** locally, in a Q4-class
quantization, on this box — a 16 GB RX 6800 XT (gfx1030, RDNA2) with 64 GB
RAM, no training workload (the ai-toolkit stack was deleted on 2026-12-12, so
the GPU is free for inference).

Companion docs: install/SDK internals for the ROCm side live in
`pytorch-rocm.md`; the ComfyUI operations runbook in
`comfyui-rocm-operations.md` (the GPU is shared — see the footguns).

---

## Decision (2026-12-12)

| Choice | What | Why |
|---|---|---|
| **Engine** | [`fgroo/NoTensorStrata`](https://github.com/fgroo/NoTensorStrata) (fork of Niko1221/Strata) | The only one of the three candidates built for **consumer RDNA2**: EXPDEC expert kernels for the IQ quant families, Wave32 DFlash2 drafter (lossless — the verifier decides every token), one-command setup (`notstrata`), OpenAI-compatible API on `127.0.0.1:23420`. Its `engine/cmake/hip_backend.cmake` names **ROCm 10.2**'s new arches and lists `gfx1030` in the validated set, so it builds against the ROCm 10.2 this box now has |
| **Model** | [`SC117/Qwen4-35B-A3B-abliterated-UD-GGUF`](https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-UD-GGUF), tier **UD-IQ4_XS** | Rank-2 abliteration (52 dense writers + 6,656 routed `down_proj` blocks, byte-isolated from the official weights), audited refusal rate 0–2.5 %, and the UD-GGUF line is what the publisher recommends over the `.strata` packs ("native `.strata` packs currently experience noticeably slower prompt processing and engine-side feature limitations") |
| **Quant tier** | `UD-IQ4_XS` (29.8 GiB, 2 shards) | `IQ4_XS` is the **Q4-class tier with dedicated RDNA2 kernels** in the fork. Classic `UD-Q4_K_M` (32.8 GiB) is *not* in the fork's optimized list — it falls back to the default kernels, and it is bigger |
| **Storage** | `/media/carakan/WDATA1` (sdb5, NTFS, 602 GB, **128 GB free**) | The root fs cannot hold the model: the OS upgrade leaves ~35–45 GB free, the model + PLE table + MTP sidecar need ~42 GiB. WDATA1 is the shared Mac↔Linux data disk and is where ComfyUI's model zoo already lives |
| **Fallback** | GSQ-RCO **IQ3_XXS** abliterated (14.5 GiB + shard 2) | The fork's *fully validated* quant family (its SUPPORTED-HARDWARE row is exactly "GSQ-RCO IQ3_XXS two-shard GGUF + FP8 PLE sidecar"). Smaller, served at ~90–96 tok/s. Use it if IQ4_XS's "heavy RAM streaming on 16 GiB" hurts |

### The other two links (and why they are not the choice)

- **`RustingStudio/RustingStrata` PR #279** — not an engine to pick, it is a
  **merged upstream feature**: `--chunk dynamic` gives a per-prompt prefill slab
  in the expert arena, **20–27 % faster prefill for prompts ≥4 K** on an
  RX 6800 XT (HIP, Windows), at the cost of ~3.6 GB pinned host RAM and
  ~4.6 GB extra process RSS. The RDNA2 fork does **not** carry it (0 hits for
  `chunk dynamic` in its tree). Keep the PR in mind if long-document
  ingestion becomes the daily workload — then upstream becomes the base again.
- **`Niko1221/Strata` issue #9136** — a community **benchmark report**, not an
  engine: upstream Strata 0.1.75 built from source on an RX 6800 (gfx1030,
  Linux, ROCm 7.2.4) with `unsloth/Qwen4-35B-A3B-GGUF` UD-IQ4_XS → ~84 tok/s
  decode, 1013–1051 tok/s prefill from 10 K to 128 K context, flat 14.5 GiB
  VRAM, PLE table RAM-resident, `LimitMEMLOCK=infinity`. It is the reference
  for the manual upstream route (below) and the honest baseline for what this
  card class delivers.

---

## Expected envelope (quoted, not measured here)

| Source | Card / stack | Decode | Prefill | VRAM peak |
|---|---|---|---|---|
| NoTensorStrata README (optimized stack) | RX 6800 16 GB + Ryzen 7 5800X3D + 64 GB | ~113 tok/s (short), ~104 @16 K | ~2,080 tok/s @32 K | 15.57 GiB |
| NoTensorStrata SUPPORTED-HARDWARE (validated, pre-optimization stack) | RX 6800 16 GB | 46–50 tok/s | 224 tok/s | — |
| Strata issue #9136 (upstream 0.1.75, UD-IQ4_XS) | RX 6800, ROCm 7.2.4 | ~84 tok/s | ~1,030 tok/s | 14.5 GiB |

So: **50–110 tok/s decode** is the realistic band for this card class, and the
fork's own two rows disagree with each other by 2× — measure, do not promise.

## Disk / RAM budget (UD-IQ4_XS path)

| Item | Size | Where |
|---|---|---|
| `UD-IQ4_XS` 2 shards | 29.8 GiB | WDATA1 |
| PLE / engram n-gram table (Q4) | 11.5 GiB | WDATA1 file, **RAM-resident at load** (0 VRAM) |
| MTP draft sidecar (2026-12-07) | 0.4 GiB | WDATA1 |
| Engine caches (JIT, calibration, expert profiles) | ~1–2 GiB | Linux disk (`~/.cache`) |
| Expert arena (pinned host memory) | up to ~16 GiB pinned (upstream measured 16.25 GiB; the fork speaks of a 40 GiB bank) | RAM |

Total disk ≈ **42 GiB** (WDATA1 has 128 GiB free → fine). Total RAM pressure
≈ 11.5 (PLE) + up to 16–40 GiB pinned + page cache → **the Q8 PLE table
(21.8 GiB) is out** on a 64 GB box; use the Q4 table.

## Prerequisites

- ROCm 10.2 for ubuntu2604 **with dev headers** (`amdrocm-core-dev10.2-gfx1030`)
  → gives `hipcc`, `hipblas`, `thrust/`, `rocprim/`, `hipcub/`.
- `cmake` (present), `git`, a C++17 toolchain.
- Python 3.10+ that can create a venv **with pip** (the fork's `setup.sh`
  provisions this itself; on Debian/Ubuntu install `python3-venv`).
- Hugepages (the fork's `doctor` checks them).
- `hf` CLI for the download: `uv tool install "huggingface_hub[cli]"` (uv is
  installed at `~/.local/bin/uv`).
- `LimitMEMLOCK=infinity` in the unit that runs the server (the PLE table is
  pinned; issue #9136 hit "not locked" without it).

## Runbook

```sh
# 1. engine
cd ~/Desktop
git clone https://github.com/fgroo/NoTensorStrata.git
cd NoTensorStrata
./setup.sh --check        # ROCm/HIP runtime + build packages + cmake; names what is missing
./setup.sh                # builds the engine binaries and runs the Qwen4 setup

# 2. model (onto WDATA1 — the root fs cannot hold it)
mkdir -p /media/carakan/WDATA1/llm/qwen4
hf download SC117/Qwen4-35B-A3B-abliterated-UD-GGUF \
  --include "UD-IQ4_XS/*" "SHA256SUMS.txt" \
  --local-dir /media/carakan/WDATA1/llm/qwen4
# plus the official sidecars from SC117/Qwen4-35B-A3B-abliterated-Strata:
#   Qwen4-35B-A3B-PLE-Q4.gguf        (11.52 GiB, RAM-resident)
#   Qwen4-35B-A3B-MTP-ptq-e45bb9529f2e.strata  (0.38 GiB, Strata 0.2.29+)
#   tokenizer/*

# 3. setup against the local files (NOT the pinned official download)
notstrata setup q40 --offline --path /media/carakan/WDATA1/llm/qwen4
#   if it refuses because the file is not one of its pinned SHA-256s, use the
#   upstream-style custom import instead:
#   strata setup --family qwen4-35b-a3b --model Balanced \
#     --gguf-dir "/media/carakan/WDATA1/llm/qwen4/UD-IQ4_XS/<file>.gguf" \
#     --custom-label "Qwen4-35B-A3B-abliterated-UD-IQ4_XS"

# 4. verify, then serve
notstrata doctor q40
notstrata q40            # OpenAI-compatible API on http://127.0.0.1:23420/v1
notstrata stop
```

## Footguns

1. **The GPU is shared with ComfyUI.** The engine takes ~15 GiB of the 16 GiB
   card. Stop the ComfyUI service before serving the LLM, and vice versa.
   `~/Desktop/ComfyUI/runme.sh` is the ComfyUI side.
2. **NTFS has no symlinks.** WDATA1 is NTFS: keep the *engine's* writable
   state (packs it re-links, calibration files, expert profiles) on the Linux
   disk; only the big read-mostly model files belong on WDATA1.
3. **The setup wizard wants its own pinned files.** Our abliterated GGUF is
   not in the fork's pin table — expect the wizard to re-download the official
   pack unless the custom-import path is used. Do not let it pull 30 GiB of
   official weights by accident.
4. **MTP sidecar version pairing**: the 2026-12-07 MTP weights need Strata
   0.2.29+ / Control 0.1.77+; the legacy `MTP.strata` is for ≤0.2.28.
5. **RAM, not VRAM, is the limit.** The PLE table plus the pinned expert bank
   must fit in 64 GB alongside the OS and (optionally) ComfyUI.
6. **Long-context prefill**: the fork lacks upstream's `--chunk dynamic`, so
   prompts ≥16 K prefill slower here than upstream would do them. If that
   bites, switch the base to upstream RustingStrata (PR #279) with the same
   GGUF — the upstream GGUF path is what issue #9136 ran.
7. **Never trust the fork's speed table over a local measurement**: its README
   and its SUPPORTED-HARDWARE page disagree by 2× on the same card.

## Verification checklist (what "done" means here)

- [ ] `notstrata doctor q40` reports the shards, the pack, the engram/PLE and
      the vision tower as present, with no missing files.
- [ ] The server answers `http://127.0.0.1:23420/v1/chat/completions` and the
      engine's own counters report the decode rate (tok/s) — recorded here.
- [ ] VRAM peak and the pinned host memory are recorded (the fork prints
      both), so the next model choice is informed.
- [ ] A refusal probe returns an answer instead of a refusal (abliteration
      check): ask one clearly-refused prompt and one benign prompt.
- [ ] ComfyUI still starts afterwards (`./runme.sh` + warmup render), i.e. the
      two workloads did not leave the card in a bad state.

## Result log

_(fill in after the first successful run)_
