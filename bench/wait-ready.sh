#!/usr/bin/env bash
# Block until the server answers /v1/models (up to 15 min), then print the served model id.
set -euo pipefail
PORT=${PORT:-8000}
for _ in $(seq 1 180); do
  if curl -fsS "http://127.0.0.1:$PORT/v1/models" >/dev/null 2>&1; then
    curl -sS "http://127.0.0.1:$PORT/v1/models" | python3 -m json.tool | grep '"id"'
    exit 0
  fi
  sleep 5  # poll interval; the loop exits as soon as the server is up
done
echo "server not ready after 15 min; inspect with: tail -50 results/raw/server-*.log" >&2
exit 1
