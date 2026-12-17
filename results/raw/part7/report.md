### KV cache capacity per server configuration

| Server configuration | GPU KV cache size (tokens) | Maximum concurrency |
|---|---|---|
| drill-03 | 23,552 | 5.75× at 4,096 tokens |
| p7-fp16-noprefix | 72,704 | 7.89× at 9,216 tokens |
| p7-fp16-prefix | 80,896 | 8.78× at 9,216 tokens |
| vllm-fp16-nopc | 80,896 | 19.75× at 4,096 tokens |
| vllm-fp16 | 72,704 | 17.75× at 4,096 tokens |
| vllm-fp8-kv8 | 339,968 | 83.00× at 4,096 tokens |
| vllm-fp8-nopc | 192,512 | 47.00× at 4,096 tokens |
| vllm-fp8 | 183,296 | 44.75× at 4,096 tokens |

### Load curve: 1,024-token prompts, KV cache use sampled every second

| Run | Concurrency | Prompt tokens per request | Completed | Output tokens/s | TTFT p50 (ms) | TTFT p99 (ms) | TPOT p50 (ms) | ITL p99 (ms) | Peak KV cache use (%) | Peak waiting requests | Preemptions | Prefix cache hit rate (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| load-c1 | 1 | 1024 | 20 | 17 | 278 | 293 | 56.9 | 57.4 | 2 | 0 | 0 | — |
| load-c8 | 8 | 1024 | 40 | 104 | 1329 | 2278 | 66.2 | 318.2 | 13 | 2 | 0 | — |
| load-c32 | 32 | 1024 | 160 | 234 | 1836 | 8932 | 120.9 | 569.8 | 51 | 25 | 0 | — |
| load-c64 | 64 | 1024 | 320 | 269 | 2507 | 18270 | 212.9 | 635.1 | 100 | 57 | 5 | — |

### Context length: 4 concurrent requests, prompt length varied

| Run | Concurrency | Prompt tokens per request | Completed | Output tokens/s | TTFT p50 (ms) | TTFT p99 (ms) | TPOT p50 (ms) | ITL p99 (ms) | Peak KV cache use (%) | Peak waiting requests | Preemptions | Prefix cache hit rate (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| len-0512 | 4 | 512 | 20 | 64 | 587 | 595 | 58.3 | 59.1 | 4 | 0 | 0 | — |
| len-2048 | 4 | 2048 | 20 | 52 | 1694 | 2257 | 63.5 | 534.0 | 12 | 2 | 0 | — |
| len-8192 | 4 | 8192 | 20 | 29 | 3776 | 9430 | 107.6 | 649.4 | 46 | 3 | 0 | — |

### Shared 2,048-token prefix: prefix caching off vs on

| Run | Concurrency | Prompt tokens per request | Completed | Output tokens/s | TTFT p50 (ms) | TTFT p99 (ms) | TPOT p50 (ms) | ITL p99 (ms) | Peak KV cache use (%) | Peak waiting requests | Preemptions | Prefix cache hit rate (%) |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| prefix-off | 4 | 2304 | 40 | 51 | 1782 | 2289 | 64.6 | 307.3 | 13 | 2 | 0 | — |
| prefix-on | 4 | 2304 | 40 | 65 | 401 | 790 | 58.8 | 59.7 | 12 | 2 | 0 | 77 |

### FP16 vs FP8 weights (Phases 4–5), concurrency 1 and 64

| Configuration | Concurrency | Output tokens/s | TTFT p99 (ms) | TPOT p50 (ms) |
|---|---|---|---|---|
| vllm-fp16-nopc | 1 | 17 | 289 | 56.8 |
| vllm-fp16-nopc | 64 | 283 | 18137 | 209.1 |
| vllm-fp8-nopc | 1 | 28 | 200 | 34.4 |
| vllm-fp8-nopc | 64 | 404 | 12814 | 146.9 |
| vllm-fp16 | 1 | 17 | 292 | 56.8 |
| vllm-fp16 | 64 | 274 | 18022 | 208.3 |
| vllm-fp8 | 1 | 28 | 199 | 34.2 |
| vllm-fp8 | 64 | 598 | 6158 | 101.5 |
| vllm-fp8-kv8 | 1 | 28 | 196 | 34.1 |
| vllm-fp8-kv8 | 64 | 651 | 6437 | 91.2 |

### Drill 03: KV cache too small for the load

| Run | TTFT p50 (ms) | TTFT p99 (ms) | Preemptions |
|---|---|---|---|
| drill-03 (small KV cache, 2048-token prompts, concurrency 64) | 111600 | 130606 | 12 |

