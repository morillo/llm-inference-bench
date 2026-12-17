#!/usr/bin/env python3
"""Sample vLLM's /metrics once a second into a CSV file until stopped (stdlib only).

Usage: sample_metrics.py <metrics URL> <output CSV>
"""
import csv
import signal
import sys
import time
import urllib.request

# CSV column -> metric names to try, current vLLM name first, older name second.
WANTED = {
    "running": ["vllm:num_requests_running"],
    "waiting": ["vllm:num_requests_waiting"],
    "kv_usage": ["vllm:kv_cache_usage_perc", "vllm:gpu_cache_usage_perc"],
    "preemptions": ["vllm:num_preemptions_total"],
    "prefix_queries": ["vllm:prefix_cache_queries_total", "vllm:gpu_prefix_cache_queries_total"],
    "prefix_hits": ["vllm:prefix_cache_hits_total", "vllm:gpu_prefix_cache_hits_total"],
}


def read_metrics(url):
    """Return one CSV row: each wanted metric summed over its label sets, or blank if absent."""
    totals = {}
    with urllib.request.urlopen(url, timeout=2) as response:
        for line in response.read().decode().splitlines():
            if not line or line.startswith("#"):
                continue
            name_and_labels, value = line.rsplit(" ", 1)
            name = name_and_labels.split("{", 1)[0]
            totals[name] = totals.get(name, 0.0) + float(value)
    return {
        column: next((totals[name] for name in names if name in totals), "")
        for column, names in WANTED.items()
    }


def main():
    url, path = sys.argv[1], sys.argv[2]
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    start = time.time()
    with open(path, "w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=["seconds", *WANTED])
        writer.writeheader()
        while True:
            try:
                row = read_metrics(url)
            except OSError:
                row = {column: "" for column in WANTED}
            writer.writerow({"seconds": round(time.time() - start, 1), **row})
            f.flush()
            time.sleep(1)


if __name__ == "__main__":
    main()
