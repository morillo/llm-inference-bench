#!/usr/bin/env bash
# Start a model server in tmux session "serve", logging to results/raw/server-<cfg>.log.
# Usage: bench/serve.sh <cfg> <vllm|sglang> [extra server args...]
set -euo pipefail
cd "$(dirname "$0")/.."
CFG=$1; ENGINE=$2; shift 2
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}
PORT=${PORT:-8000}
LOG=results/raw/server-$CFG.log
if tmux has-session -t serve 2>/dev/null; then
  echo "tmux session 'serve' already exists; run bench/stop.sh first" >&2
  exit 1
fi
case $ENGINE in
  vllm)
    CMD="export HF_HOME=$PWD/.hf && source .venv/bin/activate && vllm serve $MODEL --served-model-name bench --port $PORT --max-model-len 4096 --gpu-memory-utilization 0.90 $*" ;;
  sglang)
    CMD="docker run --rm --name sglang --gpus all --ipc=host --network host -v $PWD/.hf:/root/.cache/huggingface lmsysorg/sglang:latest python3 -m sglang.launch_server --model-path $MODEL --served-model-name bench --host 0.0.0.0 --port $PORT --context-length 4096 --mem-fraction-static 0.90 $*" ;;
  *) echo "unknown engine: $ENGINE" >&2; exit 1 ;;
esac
tmux new-session -d -s serve "bash -lc '$CMD 2>&1 | tee $LOG'"
echo "server '$CFG' ($ENGINE) starting in tmux session 'serve'; log: $LOG"
