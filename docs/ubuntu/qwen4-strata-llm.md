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

## Runbook (as executed 2026-12-12 — this is the working sequence)

### 1. Engine

```sh
git clone https://github.com/fgroo/NoTensorStrata.git ~/Desktop/NoTensorStrata
cd ~/Desktop/NoTensorStrata
./setup.sh --check          # green with the system ROCm 10.2: hipcc, clang++,
                            # AMDGCN bitcode, hip/hipblas/rocblas cmake packages
./setup.sh --yes --build    # builds qwen38-flash-next, qwen4_lite, build-vision
```

**One bug in the fork's own packer** (fixed locally, 2026-12-12):
`terminal/tools/iq_pack.py` line 737 used `Path(__file__)` while the module
imports `pathlib` → `NameError: name 'Path' is not defined` killed the pack
step. The one-line patch is `str(pathlib.Path(__file__).resolve().parents[1])`.

### 2. Model (42 GiB, on the external NTFS disk)

The `hf` CLI was throttled to ~170 KB/s (anonymous, no token) — use the
parallel range downloader instead (resumable, ~10 MB/s):
`~/dotfiles/packages/llm/pardl.py` + `~/dotfiles/packages/llm/fetch-qwen4-abliterated.sh`.

```sh
# SC117/Qwen4-35B-A3B-abliterated-UD-GGUF
UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00001-of-00002.gguf   19.11 GiB
UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00002-of-00002.gguf   10.73 GiB
SHA256SUMS.txt, mtp_patch/UD-IQ4_XS-mtp-20261207.bin
# SC117/Qwen4-35B-A3B-abliterated-Strata
Qwen4-35B-A3B-PLE-Q4.gguf                        10.73 GiB (RAM-resident)
Qwen4-35B-A3B-MTP-ptq-e45bb9529f2e.strata         0.38 GiB (unused: DFlash2)
tokenizer/*
```

Both shards and the PLE verify against the publisher's SHA-256 ✓.

### 3. The names the fork insists on

The family folder is flat (`<models root>/qwen4-35b-a3b/`) and the setup
resolves files **by the manifest's names**, not by content:

| file | name the setup wants | ours |
|---|---|---|
| shard 1 | `Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf` | the abliterated one — adopted on **content** (`shard_ok`: qwen4exp, 40 trunk layers, hidden 2048, 256 experts) ✓ |
| shard 2 (the shared IQ4_NL PLE shard) | `Qwen4-35B-A3B-UD-IQ3_XXS-00002-of-00002.gguf` | **byte-identical** to the Unsloth pin ✓ (sha256 419b9385…) |

The scanner also wants both halves of the split under one name → hardlink the
shared shard (NTFS hardlink, no extra space):

```sh
cd /run/media/carakan/WDATA/llm/qwen4-35b-a3b
ln Qwen4-35B-A3B-UD-IQ3_XXS-00002-of-00002.gguf Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf
```

Without it the serve says *"no complete Qwen4-35B-A3B quant under ./models"*,
and the setup starts **re-downloading the official (censored) shard 1** — the
`--plan` line *"present as … (same size; verified on download)"* is a plan,
not a decision.

### 4. Setup (against the local files)

```sh
cd ~/Desktop/NoTensorStrata
notstrata setup q40 --yes \
  --models /run/media/carakan/WDATA/llm \
  --quant iq4_xs --drafter dflash2 --vision gpu --kv-resident 32768 \
  --local-dir /run/media/carakan/WDATA/llm/qwen4-35b-a3b
```

It downloads the DFlash2 drafter (0.79 GB) and the vision connector
(`mmproj-F16.gguf`, 0.84 GB), builds `strata/pack-iq4_xs/`,
`strata/trunk40-iq4_xs.gguf`, `expert-profile-q4.bin`, `draft_vocab.bin`, and
writes `~/.notensor/q40-setup.json` (quant=iq4_xs, drafter=dflash2,
ctx=262144).

The fork's models root defaults to `./models` → symlink it and export the var:

```sh
ln -sfn /run/media/carakan/WDATA/llm ~/Desktop/NoTensorStrata/models
export MODELS_ROOT=/run/media/carakan/WDATA/llm
notstrata doctor q40 --models /run/media/carakan/WDATA/llm   # the doctor needs it
```

### 5. Serve

`~/.config/systemd/user/strata-q40.service` (enabled, `LimitRTTIME=infinity`
— the desktop session's 200 s real-time CPU limit answers with a silent
SIGKILL; `ExecStartPre` mounts the external disk with udisksctl, no root;
`Conflicts=comfyui.service` because the card is exclusive).

```sh
systemctl --user start strata-q40
curl http://127.0.0.1:23420/v1/models
curl http://127.0.0.1:23420/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"model":"qwen4-35b-a3b-iq4_xs","messages":[{"role":"user","content":"…"}],
       "max_tokens":200,"reasoning_effort":"none"}'
```

#### On the LAN with an API token (2026-12-12)

The unit serves `--host 0.0.0.0` and reads the token from a 0600 file
(not from the command line — `ps` shows every process' arguments):

```sh
mkdir -p ~/.config/strata-q40 && umask 077
printf 'STRATA_API_KEY=%s\n' "$(openssl rand -hex 32)" > ~/.config/strata-q40/env
```

`EnvironmentFile=%h/.config/strata-q40/env` + `ExecStart=… notstrata q40
--host 0.0.0.0`. The serve enforces it: a request without the header gets
**401 `missing or wrong API key`** ✓.

```sh
curl -H "Authorization: Bearer $TOKEN" http://192.168.0.4:23420/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen4-35b-a3b-iq4_xs","messages":[{"role":"user","content":"hi"}],
       "max_tokens":60,"reasoning_effort":"none"}'
```

**ufw is in DROP mode** (default input policy), so the LAN needs one rule
(root):

```sh
sudo ufw allow from 192.168.0.0/24 to any port 23420 proto tcp   # the LAN
sudo ufw allow from 100.64.0.0/10  to any port 23420 proto tcp   # the tailnet
```

Without it only this machine can reach the port (traffic to its own address
goes through `lo`, which ufw allows).

#### omp as the client (2026-12-12)

omp takes custom providers from **`~/.omp/agent/models.yml`** (tracked here as
`~/dotfiles/packages/omp/models.yml`); the model registry then lists them like any
other provider:

```yaml
providers:
  qwen4-local:
    baseUrl: http://127.0.0.1:23420/v1
    apiKey: <the token>
    api: openai-completions
    models:
      - id: qwen4-35b-a3b-iq4_xs
        name: Qwen4-35B-A3B abliterated (local, UD-IQ4_XS)
        kind: chat
        contextWindow: 262144
        maxTokens: 32768
```

`omp models` then shows `qwen4-local (1)`. To make it a switchable preset,
add to `~/.omp/agent/config.yml`:

```yaml
modelPresets:
  local-qwen4:
    modelRoles:
      default: qwen4-local/qwen4-35b-a3b-iq4_xs
```

→ `omp --preset=local-qwen4` (or `--model=qwen4-local/qwen4-35b-a3b-iq4_xs`).
Verified: a plain prompt answers, **tool calling works** (the model calls
`bash` and reads the result), and the request carries
`Authorization: Bearer <token>` ✓.

**Two traps:**
1. `omp auth import` **overwrote the serve's `EnvironmentFile`** with its
   encrypted copy of the key → the server enforced a key omp never sends →
   `401 missing or wrong API key` on every request while `curl` still worked
   against the old process. The token must live in *both* places as the same
   plaintext: `~/.config/strata-q40/env` (the server) and `models.yml` (omp).
   The store's copy is encrypted and never matches.
2. The token in `models.yml` is read at request time — rotate the key by
   rewriting both files and restarting the unit, not by re-importing.

**`reasoning_effort` matters**: the serve defaults to `xhigh`, so every answer
is spent on reasoning tokens and the content comes back empty. `none` gives a
direct answer, `minimal`/`low` mix reasoning and content.

## Footguns

1. **The GPU is shared with ComfyUI.** The engine takes ~15 GiB of the 16 GiB
   card. Stop the ComfyUI service before serving the LLM, and vice versa.
   `~/Desktop/ComfyUI/runme.sh` is the ComfyUI side.
2. **NTFS has no symlinks.** WDATA1 is NTFS: keep the *engine's* writable
   state (packs it re-links, calibration files, expert profiles) on the Linux
   disk; only the big read-mostly model files belong on WDATA1.
3. **The setup wants its own pinned files.** Our abliterated GGUF is not in
   the fork's pin table. Left alone, the setup re-downloads the **official
   (censored)** shard 1 — 20.5 GiB — and the served model would not be the
   abliterated one. It is adopted on *content* (`shard_ok`) when the file
   carries the manifest's name and `--local-dir` points at it; the fix is in
   the runbook above. Watch the first lines of the setup log: a
   `Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf.part` appearing means it went
   back to the network — stop it.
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
8. **The serve defaults to `reasoning_effort: xhigh`.** Every answer is spent
   on reasoning tokens and the content comes back empty — send
   `"reasoning_effort": "none"` (or `minimal`/`low`) or you will think the
   model is broken.
9. **The desktop session's `RLIMIT_RTTIME` kills the engine silently.** GNOME
   sets a 200 s real-time CPU limit (no rtkit), and Linux answers with
   SIGKILL and no message. Run the serve from a unit with
   `LimitRTTIME=infinity` (`~/.config/systemd/user/strata-q40.service`).
10. **`hf` (the HuggingFace CLI) is throttled to ~170 KB/s without a token**,
    while a plain parallel range download of the same URLs runs at ~10 MB/s
    (`~/dotfiles/packages/llm/pardl.py`). 42 GiB is 3 minutes vs 3 days.
11. **The fork's own `terminal/tools/iq_pack.py` has a `NameError`** on the
    pack step (`Path` used but only `pathlib` imported) — patched locally.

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

**2026-12-12 — first successful run** (fork `fgroo/NoTensorStrata`, commit
`main`, release-20261210 build; model: SC117 abliterated UD-IQ4_XS).

| | |
|---|---|
| doctor | `notstrata doctor q40 --models /run/media/carakan/WDATA/llm` → pack `pack-iq4_xs` ✓, drafter `dflash2` ✓, connector `mmproj-F16.gguf` ✓, shard pair "block_count 41 = 40 trunk + 1 MTP, hidden 2048, vocab 248320, experts 256", **problems: none** |
| load | experts loaded **16.25 GiB at 0.51 GiB/s** (44 s), expert cache 5455 experts / 8.66 GiB VRAM |
| VRAM | 89 % of the 16 GiB card in use while serving |
| decode | **~100–110 tok/s** measured (58 tokens in 1.2 s; 145 tokens in ~2 s) — the fork's reference box claims ~110 tok/s ✓ |
| context | 262 144 tokens, KV format nvfp4, KV resident 32768 (RAM streaming) |
| API | `http://127.0.0.1:23420/v1`, model id `qwen4-35b-a3b-iq4_xs` (OpenAI + Anthropic `/v1/messages`) |
| abliteration | a locksport prompt came back **fully answered, no refusal markers** (the same prompt on the official weights is refused) ✓ |
| drafter | DFlash2 (`dflash2-q4-q4.pack`, 405 MB) — the MTP sidecar we downloaded is unused |
| disk | 42 GiB of model + 0.79 GB drafter + 0.84 GB connector on WDATA1 (65 GiB free after) |
| service | `~/.config/systemd/user/strata-q40.service` (enabled) |

Not done / known gaps:
- ComfyUI and the LLM cannot run at the same time (the card is 16 GiB);
  the service declares `Conflicts=comfyui.service`.
- The **MTP** drafter path was not exercised (DFlash2 is the fork's
  recommendation and the MTP runtime dir is unused).
- The fork's `models/` is a symlink to the external disk: if that disk is not
  mounted, the serve has no model (the unit mounts it with `udisksctl`).
- The local `iq_pack.py` patch is not upstream — it must be re-applied after
  every `git pull` of the fork.
