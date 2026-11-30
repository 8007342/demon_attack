# Option (a): 512², 3 refs, full bundle prompt (doris, 2026-11-30)

Flux-2-Klein-4B, Lemonade sd-cpp **vulkan** on the Radeon 890M iGPU, /images/edits, image[] = [clay, depth, lineart],
the full bundle.json prompt, n=1, steps 8, cfg 1, run one after another. Evaluation only; nothing here ships.
sd-server peak working set 14.6 GB.

| hull | seed | negative_prompt | wall s | sha256 (first 12) |
|---|---|---|---|---|
| carrier1-thorn | 2490001 | sent | 128.7 | 2ddd4d00638d |
| carrier1-thorn | 2490002 | sent | 122.9 | 8bc4aa0923e5 |
| carrier5-thorn | 2490001 | sent | 122.0 | e0e5973ff37c |
| carrier5-thorn | 2490002 | sent | 123.1 | 4f43eb35c74d |
| carrier1-thorn | 2490001 | **not sent** | 122.7 | 2ddd4d00638d |

- **negative_prompt is ignored.** With and without it, the output at the same seed is byte-identical (sha256 2ddd4d00638d…).
- **RealESRGAN-x4plus** /images/upscale 512 → 2048: 24.2 s (LemonadeServer peak 93 MB; the upscaler runs in a separate process).
- About 123 s per image once the model is warm. The earlier 202 s figure included the first-request model load.
  So option (a) is roughly 2.5 min per hull candidate including the upscale.
