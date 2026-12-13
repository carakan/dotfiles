#!/bin/bash
# Fetch the abliterated Qwen4-35B-A3B UD-IQ4_XS model + sidecars with the
# parallel range downloader (the `hf` CLI was throttled to ~170 KB/s).
set -uo pipefail

DEST=/run/media/carakan/WDATA/llm/qwen4
P=/home/carakan/upgrade-backup-20261212/pardl.py
A=https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-UD-GGUF/resolve/main
B=https://huggingface.co/SC117/Qwen4-35B-A3B-abliterated-Strata/resolve/main

mkdir -p "$DEST/UD-IQ4_XS" "$DEST/mtp_patch" "$DEST/tokenizer"

# --- model shards (parallel) ---
python3 "$P" "$A/UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00001-of-00002.gguf" \
  "$DEST/UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00001-of-00002.gguf" 6 16 &
p1=$!
python3 "$P" "$A/UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00002-of-00002.gguf" \
  "$DEST/UD-IQ4_XS/Qwen4-35B-A3B-abliterated-UD-IQ4_XS-00002-of-00002.gguf" 6 16 &
p2=$!
wait $p1 $p2
echo "=== [$(date +%T)] model shards done"

# --- PLE table (RAM-resident at load) + MTP draft sidecar ---
python3 "$P" "$B/Qwen4-35B-A3B-PLE-Q4.gguf" "$DEST/Qwen4-35B-A3B-PLE-Q4.gguf" 8 16 &
p3=$!
python3 "$P" "$B/Qwen4-35B-A3B-MTP-ptq-e45bb9529f2e.strata" \
  "$DEST/Qwen4-35B-A3B-MTP-ptq-e45bb9529f2e.strata" 4 8 &
p4=$!
wait $p3 $p4
echo "=== [$(date +%T)] sidecars done"

# --- small files ---
for f in mtp_patch/UD-IQ4_XS-mtp-20261207.bin mtp_patch/apply_mtp_patch.py; do
  curl -sL --retry 5 -o "$DEST/$f" "$A/$f"
done
for f in tokenizer/chat_template.jinja tokenizer/generation_config.json tokenizer/tiktoken.model \
         tokenizer/tokenizer.json tokenizer/tokenizer_config.json tokenizer/SHA256SUMS.txt; do
  curl -sL --retry 5 -o "$DEST/$f" "$B/$f"
done
echo "=== [$(date +%T)] ALL FILES DONE"
du -sh "$DEST" "$DEST"/*
find "$DEST" -name "*.parts" -o -name "*.incomplete" | head
