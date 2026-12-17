#!/usr/bin/env bash
# Concurrency sweep against whatever is serving on $PORT; one JSON per level.
# Usage: VER=<engine version> [GPU=L4 INSTANCE=g6.2xlarge CONC="1 4 8"] bench/sweep.sh <cfg>
set -euo pipefail
cd "$(dirname "$0")/.."
CFG=$1
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
PORT=${PORT:-8000}
VER=${VER:-unknown}
# GPU model and EC2 instance type are detected, so results are labeled correctly on any instance.
GPU=${GPU:-$(nvidia-smi --query-gpu=name --format=csv,noheader | head -1 | sed 's/NVIDIA //; s/ .*//')}
IMDS_TOKEN=$(curl -s -m 2 -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60" || true)
INSTANCE=${INSTANCE:-$(curl -s -m 2 -H "X-aws-ec2-metadata-token: $IMDS_TOKEN" http://169.254.169.254/latest/meta-data/instance-type || echo unknown)}
export HF_HOME="$PWD/.hf"
CONC=${CONC:-"1 4 8 16 32 64"}
# shellcheck disable=SC1091
source .venv/bin/activate
for C in $CONC; do
  N=$(( C * 5 > 20 ? C * 5 : 20 ))
  echo "== $CFG  concurrency=$C  prompts=$N =="
  vllm bench serve \
    --backend openai --base-url "http://127.0.0.1:$PORT" \
    --model bench --tokenizer "$MODEL" \
    --dataset-name random --random-input-len 1024 --random-output-len 128 \
    --num-prompts "$N" --max-concurrency "$C" --ignore-eos --num-warmups 5 \
    --percentile-metrics ttft,tpot,itl,e2el --metric-percentiles 50,90,99 \
    --metadata "config=$CFG" "engine_version=$VER" "gpu=$GPU" "instance=$INSTANCE" \
    --save-result --result-dir results/raw --result-filename "$CFG-c$C.json" \
    --disable-tqdm
done
echo "sweep $CFG done: $(find results/raw -maxdepth 1 -name "$CFG-c*.json" | wc -l) result files"
