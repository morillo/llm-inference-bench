#!/usr/bin/env bash
# One-time, safely repeatable setup on the GPU instance:
# uv + project venv + vLLM, and the benchmark model cached under the project dir.
set -euo pipefail
cd "$(dirname "$0")/.."
PROJECT=$PWD
MODEL=${MODEL:-Qwen/Qwen2.5-7B-Instruct}

if ! command -v uv >/dev/null 2>&1; then
  curl -LsSf https://astral.sh/uv/install.sh | sh
fi
export PATH="$HOME/.local/bin:$PATH"

[ -d .venv ] || uv venv --python 3.12 .venv
# shellcheck disable=SC1091
source .venv/bin/activate
uv pip install vllm --torch-backend=auto

export HF_HOME="$PROJECT/.hf"
grep -q 'HF_HOME' "$HOME/.profile" || echo "export HF_HOME=$PROJECT/.hf" >> "$HOME/.profile"
hf download "$MODEL"

mkdir -p results/raw
echo "bootstrap OK: vllm $(vllm --version 2>/dev/null | tail -1); model cached under $HF_HOME/hub"
