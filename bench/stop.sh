#!/usr/bin/env bash
# Stop the model server (tmux session + any sglang container) and show GPU memory in use.
set -uo pipefail
tmux kill-session -t serve 2>/dev/null || true
docker rm -f sglang 2>/dev/null || true
pkill -f 'vllm serve' 2>/dev/null || true
sleep 5  # let the CUDA context tear down before reading nvidia-smi
nvidia-smi --query-gpu=memory.used --format=csv,noheader
