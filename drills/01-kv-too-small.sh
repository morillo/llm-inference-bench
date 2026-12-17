#!/usr/bin/env bash
# Drill 01: the requested context does not fit the KV cache. Expected outcome: the server refuses to start.
# Precondition: no server running (bench/stop.sh).
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
OUT=results/raw/drill-01.txt; export HF_HOME="$PWD/.hf"
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
# shellcheck disable=SC1091
source .venv/bin/activate
echo "== drill 01: --max-model-len 32768 at --gpu-memory-utilization 0.70 ==" | tee "$OUT"
timeout 600 vllm serve "$MODEL" --port 8001 --max-model-len 32768 --gpu-memory-utilization 0.70 2>&1 \
  | grep -E 'Error|KV cache|max seq len|max_model_len|memory' | tail -8 | tee -a "$OUT"
echo "== fix: --max-model-len 4096, or raise --gpu-memory-utilization, or --quantization fp8 ==" | tee -a "$OUT"
