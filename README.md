# llm-inference-bench

Total AWS cost of every number in this repository: **$3.39** (GPU instance $3.22, disk $0.13, public IPv4 address $0.02, Cost Explorer queries $0.02), from AWS Cost Explorer, December 2026.

Reproducible LLM inference benchmark on a single NVIDIA L4 (AWS `g6.xlarge`, on-demand, us-east-1): **vLLM FP16 vs vLLM FP8 vs SGLang FP16** serving Qwen2.5-7B-Instruct, swept over request concurrency with one client (`vllm bench serve`) and one workload (1,024 input / 128 output tokens, closed loop). Plus a KV cache study (cache use sampled every second under load, context length, prefix caching) and four reproducible GPU failure drills with captured signatures and fixes.

## Results

Headline comparison, prefix caching off for every engine (output tokens per second):

| Configuration | 1 request | 32 concurrent | 64 concurrent | Time per output token, 1 request | TTFT p99 at 64 |
| --- | --- | --- | --- | --- | --- |
| vLLM FP16 | 17.1 | 232.7 | 283.2 | 56.8 ms | 18.1 s |
| vLLM FP8 (online weight quantization) | 28.1 | 348.3 | 403.8 | 34.4 ms | 12.8 s |
| SGLang FP16 | 17.2 | 232.5 | 290.4 | 56.6 ms | 17.6 s |

![throughput](results/figures/headline_throughput.png)
![ttft p99](results/figures/headline_ttft_p99.png)
![tpot p50](results/figures/headline_tpot_p50.png)

- **FP8 weights are 1.64x faster for one request and 1.43x at 64.** Generating one token reads every weight once, so a single stream is limited by memory bandwidth: 15.2 GB of FP16 weights at the L4's ~300 GB/s is ~51 ms per token (56.8 measured); 8.7 GB of FP8 weights is ~29 ms (34.4 measured).
- **FP8 also gives the KV cache 2.52x more room**: 72,704 tokens in FP16 vs 183,296 in FP8 at 90% GPU memory, because the ~6.5 GB freed by smaller weights goes to the cache (57,344 bytes per token for this model).
- **SGLang and vLLM FP16 deliver the same throughput but schedule differently.** SGLang keeps running streams smooth (worst gap between tokens, p99: 83 vs 579 ms at 32 concurrent) and makes new requests wait longer to start (median TTFT 4.6 vs 1.8 s at 32).
- With vLLM's default prefix caching on and repeated benchmark prompts, FP8 reached 597.6 tokens/s at 64 concurrent, 48% above its clean run: the larger cache also keeps more reusable prompts. Those sweeps are charted separately in `results/figures/sweep_*.png`.

Every run, both settings: [results/summary.md](results/summary.md). Raw JSON and server logs: `results/raw/`.

## Reproduce

    scripts/launch-any.sh        # finds L4 capacity; USE_SPOT=false for on-demand
    make push && make ssh        # then on the instance:
    bash scripts/bootstrap.sh    # uv + vLLM + model cache
    bench/serve.sh vllm-fp16-nopc vllm --no-enable-prefix-caching && bench/wait-ready.sh
    VER=$(.venv/bin/vllm --version | tail -1) CONC="1 32 64" bench/sweep.sh vllm-fp16-nopc
    # vllm-fp8-nopc: add --quantization fp8 to the serve line
    # sglang-fp16-nopc: bench/serve.sh sglang-fp16-nopc sglang --disable-radix-cache --disable-prefill-cuda-graph
    make pull && uv run scripts/plot.py   # back on the Mac

## Runbook drills

See [drills/README.md](drills/README.md): context too long for the KV cache, occupied GPU, preemption under load, node health baseline.

## Method notes

- Hardware: 1x NVIDIA L4 24 GB, 4 vCPUs, 16 GB RAM, NVIDIA driver 620.70.10, CUDA 13.5. The benchmark client runs on the same host.
- Engines: vLLM 0.35.0; SGLang image `lmsysorg/sglang@sha256:02dea624d027bf1ecd8bbab4638b7c8481f8bb90a882c5b187e609c6b7110c97`, run with `--disable-prefill-cuda-graph` to work around a startup crash on the L4.
- Same client, same request shape and `--ignore-eos` for every configuration; 5 warm-up requests; prompts = max(20, 5 x concurrency).
- The headline runs have prefix caching off. The full 1-to-64 vLLM sweeps ran with vLLM's default prefix caching on and the same random prompts at every level (the server logged 11-46% cache hits), so their absolute TTFT is optimistic.
- KV cache size varies slightly between server starts (FP16: 72,704 or 80,896 tokens); each run's own server log is the reference. SGLang reserved a larger KV cache than vLLM in the headline runs (100,368 vs 80,896 tokens).
- Single GPU, single node; numbers hold for this GPU and model only. FP8 is online weight quantization; accuracy impact not measured.
- Cost controls: a shutdown timer on every boot, a $25 budget alert, and the instance stopped between sessions. See `infra/`.
