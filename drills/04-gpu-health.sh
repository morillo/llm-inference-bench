#!/usr/bin/env bash
# Drill 04: node health baseline with DCGM and nvidia-smi. Safe to run with or without a server up.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
OUT=results/raw/drill-04.txt
sudo systemctl start nvidia-dcgm 2>/dev/null || sudo nv-hostengine >/dev/null 2>&1
{
  echo "== dcgmi discovery =="; dcgmi discovery -l
  echo "== dcgmi diag -r 1 (quick) =="; dcgmi diag -r 1
  echo "== 10 samples at 1 s: GPU util, FB used MiB, GR engine active, DRAM active =="; dcgmi dmon -e 203,252,1001,1005 -c 10 -d 1000
  echo "== ECC / retired pages / row remapper =="; nvidia-smi -q -d ECC,PAGE_RETIREMENT,ROW_REMAPPER | head -40
  echo "== Xid events in the kernel log (expected: none) =="; sudo dmesg | grep -i xid || echo "none"
} 2>&1 | tee "$OUT"
