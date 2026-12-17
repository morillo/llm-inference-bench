#!/usr/bin/env python3
"""Charts and a markdown table from results/raw/*-c*.json.

Two chart sets, because the runs differ in one setting that changes the numbers:
  headline_*.png  prefix caching off: vllm-fp16-nopc, vllm-fp8-nopc, sglang-fp16-nopc (concurrency 1, 32, 64)
  sweep_*.png     prefix caching on (vLLM default): vllm-fp16, vllm-fp8, vllm-fp8-kv8 (concurrency 1 to 64)
Runs on any other GPU (Phase 11) get their own set, named after the GPU, for example h100_*.png.
Writes results/figures/*.png, results/summary.csv and results/summary.md.
"""
import glob
import json
import os

import matplotlib
import matplotlib.ticker as mticker
import pandas as pd

matplotlib.use("Agg")
import matplotlib.pyplot as plt

os.makedirs("results/figures", exist_ok=True)

rows = []
for path in glob.glob("results/raw/*-c*.json"):
    with open(path) as f:
        r = json.load(f)
    if "config" not in r or r["config"].startswith("drill"):
        continue
    rows.append({
        "config": r["config"],
        "prefix_caching": "off" if r["config"].endswith("-nopc") else "on",
        "concurrency": r["max_concurrency"],
        "req_s": r["request_throughput"],
        "out_tok_s": r["output_throughput"],
        "ttft_p50_ms": r["p50_ttft_ms"],
        "ttft_p99_ms": r["p99_ttft_ms"],
        "tpot_p50_ms": r["p50_tpot_ms"],
        "itl_p99_ms": r["p99_itl_ms"],
        "gpu": r.get("gpu", "") or "unknown",
        "engine_version": r.get("engine_version", ""),
    })
df = pd.DataFrame(rows).sort_values(["prefix_caching", "config", "concurrency"])
df.to_csv("results/summary.csv", index=False)

WORKLOAD = "Qwen2.5-7B-Instruct on one NVIDIA L4, 1,024 tokens in / 128 out"
# One fixed color per engine and precision, so the same configuration looks the same in every chart.
COLORS = {
    "vllm-fp16": "#1f77b4",
    "vllm-fp16-nopc": "#1f77b4",
    "vllm-fp8": "#ff7f0e",
    "vllm-fp8-nopc": "#ff7f0e",
    "vllm-fp8-kv8": "#2ca02c",
    "sglang-fp16-nopc": "#9467bd",
    "h100-qwen25-7b-fp16-nopc": "#1f77b4",
    "h100-llama31-8b-fp16-nopc": "#d62728",
    "h100-llama31-8b-fp8-nopc": "#8c564b",
}
# The L4 charts are the original project; every other GPU (Phase 11) gets its own set, so no chart mixes GPUs.
l4 = df[df["gpu"] == "L4"]
CHART_SETS = {
    "headline": (l4[l4["prefix_caching"] == "off"], "prefix caching off", WORKLOAD),
    "sweep": (l4[l4["prefix_caching"] == "on"], "prefix caching on (vLLM default)", WORKLOAD),
}
for gpu in sorted(set(df["gpu"]) - {"L4"}):
    CHART_SETS[gpu.lower()] = (
        df[(df["gpu"] == gpu) & (df["prefix_caching"] == "off")],
        "prefix caching off; the model is in each line's name",
        f"One NVIDIA {gpu}, 1,024 tokens in / 128 out",
    )


def chart(data, column, ylabel, filename, subtitle, heading, log=False):
    fig, ax = plt.subplots(figsize=(7, 4.2))
    for config, group in data.groupby("config"):
        ax.plot(group["concurrency"], group[column], marker="o", label=config, color=COLORS.get(config))
    ax.set_xscale("log", base=2)
    ax.set_xticks(sorted(data["concurrency"].unique()))
    ax.xaxis.set_major_formatter(mticker.ScalarFormatter())
    if log:
        ax.set_yscale("log")
    ax.set_xlabel("concurrent requests")
    ax.set_ylabel(ylabel)
    ax.set_title(f"{heading}\n{subtitle}", fontsize=10)
    ax.grid(alpha=0.3)
    ax.legend()
    fig.tight_layout()
    fig.savefig(f"results/figures/{filename}", dpi=150)
    plt.close(fig)


for name, (data, subtitle, heading) in CHART_SETS.items():
    if data.empty:
        continue
    chart(data, "out_tok_s", "output tokens / s", f"{name}_throughput.png", subtitle, heading)
    chart(data, "ttft_p99_ms", "TTFT p99 (ms, log scale)", f"{name}_ttft_p99.png", subtitle, heading, log=True)
    chart(data, "tpot_p50_ms", "TPOT p50 (ms per token)", f"{name}_tpot_p50.png", subtitle, heading)

table = df.drop(columns=["engine_version", "gpu"])
with open("results/summary.md", "w") as f:
    f.write(table.to_markdown(index=False, floatfmt=".1f"))
    f.write("\n")
print(table.to_string(index=False))
