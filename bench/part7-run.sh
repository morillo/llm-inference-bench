#!/usr/bin/env bash
# Part 7: one benchmark run with a once-a-second /metrics sampler running beside it.
# Usage: bench/part7-run.sh <label> <input_tokens> <shared_prefix_tokens> <concurrency> <prompts>
# Writes results/raw/part7/<label>.json and results/raw/part7/<label>-metrics.csv.
set -euo pipefail
cd "$(dirname "$0")/.."
LABEL=$1; INLEN=$2; PREFIX=$3; C=$4; N=$5
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
PORT=${PORT:-8000}
OUTDIR=results/raw/part7
mkdir -p "$OUTDIR"
export HF_HOME="$PWD/.hf"
# shellcheck disable=SC1091
source .venv/bin/activate
python3 scripts/sample_metrics.py "http://127.0.0.1:$PORT/metrics" "$OUTDIR/$LABEL-metrics.csv" &
SAMPLER=$!
trap 'kill "$SAMPLER" 2>/dev/null || true' EXIT  # stop the sampler even if the benchmark fails
echo "== part7 $LABEL: input=$INLEN shared_prefix=$PREFIX concurrency=$C prompts=$N =="
vllm bench serve \
  --backend openai --base-url "http://127.0.0.1:$PORT" \
  --model bench --tokenizer "$MODEL" \
  --dataset-name random --random-input-len "$INLEN" --random-prefix-len "$PREFIX" --random-output-len 128 \
  --num-prompts "$N" --max-concurrency "$C" --ignore-eos --num-warmups 5 \
  --percentile-metrics ttft,tpot,itl,e2el --metric-percentiles 50,90,99 \
  --metadata "config=$LABEL" "shared_prefix=$PREFIX" \
  --save-result --result-dir "$OUTDIR" --result-filename "$LABEL.json" \
  --disable-tqdm | tail -22
kill "$SAMPLER" 2>/dev/null || true
wait "$SAMPLER" 2>/dev/null || true
python3 scripts/part7_table.py --one "$LABEL"
