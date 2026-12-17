#!/usr/bin/env python3
"""One row per results/raw/*-c*.json (stdlib only, runs on the instance or the Mac)."""
import glob
import json

rows = []
for path in sorted(glob.glob("results/raw/*-c*.json")):
    with open(path) as f:
        r = json.load(f)
    rows.append((r.get("config", "?"), r["max_concurrency"], r["completed"],
                 r["request_throughput"], r["output_throughput"],
                 r["p50_ttft_ms"], r["p99_ttft_ms"], r["p50_tpot_ms"], r["p99_itl_ms"]))
rows.sort(key=lambda x: (x[0], x[1]))
print(f"{'config':12} {'conc':>4} {'done':>5} {'req/s':>7} {'out tok/s':>10} "
      f"{'TTFT p50':>9} {'TTFT p99':>9} {'TPOT p50':>9} {'ITL p99':>8}")
for cfg, c, done, rps, ops, t50, t99, p50, i99 in rows:
    print(f"{cfg:12} {c:>4} {done:>5} {rps:7.2f} {ops:10.1f} {t50:9.0f} {t99:9.0f} {p50:9.1f} {i99:8.1f}")
