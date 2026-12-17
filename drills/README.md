# Runbook: single-GPU inference failures

Each drill is a script in this directory that reproduces the condition and captures its signature to `results/raw/drill-0N.txt`. Captured on one L4 with vLLM 0.35.0 and Qwen2.5-7B-Instruct.

| # | Symptom you'd see in production | Where to look | Signature (from the capture) | Fix |
| --- | --- | --- | --- | --- |
| 01 | Server exits at startup after loading weights | server log | `ValueError: No available memory for the cache blocks` at `--gpu-memory-utilization 0.70`: the weights fill the memory share, leaving nothing for the KV cache | Raise `--gpu-memory-utilization`, lower `--max-model-len` or `--max-num-seqs`, or use FP8 weights |
| 02 | New replica never becomes ready | server log, `nvidia-smi --query-compute-apps` | Holder `VLLM::EngineCore` using 19,986 MiB; the second server loads ~2.2 GiB, then `torch.OutOfMemoryError: CUDA out of memory` with 89 MiB free (older vLLM: `Free memory on device`) | Stop the holder, or run the second server below the free fraction |
| 03 | TTFT jumps from seconds to minutes, throughput falls | `/metrics`: `vllm:num_preemptions_total`, `vllm:kv_cache_usage_perc` | KV cache of 23,552 tokens for 64 concurrent 2,304-token requests: 12 preemptions, TTFT p50 111.6 s and p99 130.6 s, 117 output tokens/s | More KV cache (FP8 weights or FP8 KV cache), lower `--max-num-seqs`, or a bigger GPU |
| 04 | Baseline for a healthy node | `dcgmi diag`, `dcgmi dmon`, `nvidia-smi -q`, `dmesg` | `dcgmi diag -r 1`: Pass; ECC enabled, all error counters 0; no Xid events | Anything else is a ticket |
