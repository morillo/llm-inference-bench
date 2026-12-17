#!/usr/bin/env bash
# Drill 02: start a second server on a GPU that another server already holds at 90%.
# Precondition: bench/serve.sh vllm-fp16 vllm is running and ready.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
OUT=results/raw/drill-02.txt; export HF_HOME="$PWD/.hf"
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
# shellcheck disable=SC1091
source .venv/bin/activate
echo "== drill 02: who holds the GPU ==" | tee "$OUT"
nvidia-smi --query-compute-apps=pid,process_name,used_memory --format=csv | tee -a "$OUT"
echo "== second server on port 8001 ==" | tee -a "$OUT"
timeout 300 vllm serve "$MODEL" --port 8001 --max-model-len 4096 2>&1 \
  | grep -E 'Error|Free memory|memory utilization' | tail -5 | tee -a "$OUT"
echo "== fix: stop the holder (bench/stop.sh), or start the second server with --gpu-memory-utilization below the free fraction ==" | tee -a "$OUT"
