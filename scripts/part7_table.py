#!/usr/bin/env python3
"""Part 7 numbers as markdown tables (stdlib only; runs on the instance or the Mac).

  part7_table.py            every table, ready to paste into the article
  part7_table.py --one X    one row for run X, printed right after that run finishes
"""
import csv
import glob
import json
import os
import re
import sys

RAW = "results/raw"
PART7 = os.path.join(RAW, "part7")
RUN_HEADER = [
    "Run", "Concurrency", "Prompt tokens per request", "Completed", "Output tokens/s",
    "TTFT p50 (ms)", "TTFT p99 (ms)", "TPOT p50 (ms)", "ITL p99 (ms)",
    "Peak KV cache use (%)", "Peak waiting requests", "Preemptions", "Prefix cache hit rate (%)",
]


def fmt(value, pattern):
    return "—" if value is None else pattern.format(value)


def table(header, rows):
    lines = ["| " + " | ".join(header) + " |", "|" + "---|" * len(header)]
    lines += ["| " + " | ".join(str(cell) for cell in row) + " |" for row in rows]
    return "\n".join(lines)


def metrics_summary(label):
    """Peak KV-cache use, peak waiting queue, preemptions and prefix-cache hit rate during one run."""
    empty = {"kv_peak": None, "waiting_peak": None, "preemptions": None, "hit_rate": None}
    path = os.path.join(PART7, f"{label}-metrics.csv")
    if not os.path.exists(path):
        return empty
    with open(path) as f:
        rows = [row for row in csv.DictReader(f) if row["kv_usage"] != ""]
    if not rows:
        return empty

    def number(row, column):
        return float(row[column]) if row[column] != "" else 0.0

    queries = number(rows[-1], "prefix_queries") - number(rows[0], "prefix_queries")
    hits = number(rows[-1], "prefix_hits") - number(rows[0], "prefix_hits")
    return {
        "kv_peak": max(number(row, "kv_usage") for row in rows) * 100,
        "waiting_peak": max(number(row, "waiting") for row in rows),
        "preemptions": number(rows[-1], "preemptions") - number(rows[0], "preemptions"),
        "hit_rate": hits / queries * 100 if queries > 0 else None,
    }


def run_row(label):
    with open(os.path.join(PART7, f"{label}.json")) as f:
        result = json.load(f)
    m = metrics_summary(label)
    completed = result["completed"]
    prompt_tokens = round(result["total_input_tokens"] / completed) if completed else 0
    return [
        label, result["max_concurrency"], prompt_tokens, completed,
        f'{result["output_throughput"]:.0f}',
        f'{result["p50_ttft_ms"]:.0f}', f'{result["p99_ttft_ms"]:.0f}',
        f'{result["p50_tpot_ms"]:.1f}', f'{result["p99_itl_ms"]:.1f}',
        fmt(m["kv_peak"], "{:.0f}"), fmt(m["waiting_peak"], "{:.0f}"),
        fmt(m["preemptions"], "{:.0f}"), fmt(m["hit_rate"], "{:.0f}"),
    ]


def labels(prefix):
    paths = sorted(glob.glob(os.path.join(PART7, f"{prefix}*.json")))
    found = [os.path.basename(p)[:-len(".json")] for p in paths]
    if prefix == "load-":
        found.sort(key=lambda name: int(name.split("-c")[1]))
    return found


def kv_capacity_rows():
    """GPU KV cache size and maximum concurrency, as each server logged them at startup."""
    rows = []
    for path in sorted(glob.glob(os.path.join(RAW, "server-*.log"))):
        with open(path, errors="replace") as f:
            text = f.read()
        size = re.search(r"GPU KV cache size: ([\d,]+) tokens", text)
        conc = re.search(r"Maximum concurrency for ([\d,]+) tokens per request: ([\d.]+)", text)
        if size:
            config = os.path.basename(path)[len("server-"):-len(".log")]
            rows.append([config, size.group(1),
                         f"{conc.group(2)}× at {conc.group(1)} tokens" if conc else "—"])
    return rows


def fp16_vs_fp8_rows():
    rows = []
    for config in ("vllm-fp16-nopc", "vllm-fp8-nopc", "vllm-fp16", "vllm-fp8", "vllm-fp8-kv8"):
        for c in (1, 64):
            path = os.path.join(RAW, f"{config}-c{c}.json")
            if os.path.exists(path):
                with open(path) as f:
                    r = json.load(f)
                rows.append([config, c, f'{r["output_throughput"]:.0f}',
                             f'{r["p99_ttft_ms"]:.0f}', f'{r["p50_tpot_ms"]:.1f}'])
    return rows


def drill03_rows():
    path = os.path.join(RAW, "drill-03-bench.json")
    if not os.path.exists(path):
        return []
    with open(path) as f:
        r = json.load(f)
    preemptions = "—"
    metrics = os.path.join(RAW, "drill-03-metrics.txt")
    if os.path.exists(metrics):
        with open(metrics) as f:
            found = re.findall(r"^vllm:num_preemptions_total\S*\s+([\d.e+]+)", f.read(), re.MULTILINE)
        if found:
            preemptions = f"{float(found[-1]):.0f}"
    return [["drill-03 (small KV cache, 2048-token prompts, concurrency 64)",
             f'{r["p50_ttft_ms"]:.0f}', f'{r["p99_ttft_ms"]:.0f}', preemptions]]


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--one":
        print(table(RUN_HEADER, [run_row(sys.argv[2])]))
        return
    sections = [
        ("KV cache capacity per server configuration",
         ["Server configuration", "GPU KV cache size (tokens)", "Maximum concurrency"], kv_capacity_rows()),
        ("Load curve: 1,024-token prompts, KV cache use sampled every second",
         RUN_HEADER, [run_row(x) for x in labels("load-")]),
        ("Context length: 4 concurrent requests, prompt length varied",
         RUN_HEADER, [run_row(x) for x in labels("len-")]),
        ("Shared 2,048-token prefix: prefix caching off vs on",
         RUN_HEADER, [run_row(x) for x in labels("prefix-")]),
        ("FP16 vs FP8 weights (Phases 4–5), concurrency 1 and 64",
         ["Configuration", "Concurrency", "Output tokens/s", "TTFT p99 (ms)", "TPOT p50 (ms)"], fp16_vs_fp8_rows()),
        ("Drill 03: KV cache too small for the load",
         ["Run", "TTFT p50 (ms)", "TTFT p99 (ms)", "Preemptions"], drill03_rows()),
    ]
    for title, header, rows in sections:
        if rows:
            print(f"### {title}\n\n{table(header, rows)}\n")


if __name__ == "__main__":
    main()
