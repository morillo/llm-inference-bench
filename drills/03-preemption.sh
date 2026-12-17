#!/usr/bin/env bash
# Drill 03: a KV cache too small for the offered load -> scheduler preemptions and TTFT collapse.
# Precondition: no server running. Starts its own low-KV server and stops it at the end.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
OUT=results/raw/drill-03.txt; export HF_HOME="$PWD/.hf"
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
# shellcheck disable=SC1091
source .venv/bin/activate
bench/serve.sh drill-03 vllm --gpu-memory-utilization 0.76 --max-model-len 4096
bench/wait-ready.sh
grep -E 'KV cache size|Maximum concurrency' results/raw/server-drill-03.log | tee "$OUT"
( for _ in $(seq 1 60); do
    date +%T
    curl -s http://127.0.0.1:8000/metrics | grep -E '^vllm:(num_preemptions_total|kv_cache_usage_perc|gpu_cache_usage_perc|num_requests_(running|waiting))'
    sleep 5  # metrics sample interval
  done ) > results/raw/drill-03-metrics.txt &
SAMPLER=$!
vllm bench serve --backend openai --base-url http://127.0.0.1:8000 --model bench --tokenizer "$MODEL" \
  --dataset-name random --random-input-len 2048 --random-output-len 256 \
  --num-prompts 128 --max-concurrency 64 --ignore-eos --disable-tqdm \
  --percentile-metrics ttft,tpot,itl --metric-percentiles 50,99 \
  --metadata config=drill-03 --save-result --result-dir results/raw --result-filename drill-03-bench.json \
  2>&1 | tail -25 | tee -a "$OUT"
kill "$SAMPLER" 2>/dev/null
echo "== preemption counter, last sample ==" | tee -a "$OUT"
grep num_preemptions_total results/raw/drill-03-metrics.txt | tail -1 | tee -a "$OUT"
echo "preemption log lines: $(grep -ci preempt results/raw/server-drill-03.log)" | tee -a "$OUT"
bench/stop.sh
