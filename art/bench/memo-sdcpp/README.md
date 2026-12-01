# memo: Flux-2-Klein-4B on the Radeon 780M, sd.cpp over Vulkan

EVALUATION ONLY. The Klein-4B text encoder licence is unresolved (plan/licences-round-3.md), so nothing here ships.

- Host: memo, Ryzen 9 8945HS, Radeon 780M (RADV PHOENIX, Mesa 26.2.7) with a 3 GB carveout plus GTT, 59 GB RAM, Fedora Silverblue 45 toolbox.
- Engine: stable-diffusion.cpp built with SD_VULKAN (rev in results.jsonl, `engine_rev`).
- Weights: Comfy-Org/Flux-2-Klein-4B @ 5b3abca5, verified against images/imagegen/models.tsv sha256 pins
  (flux-2-klein-4b.safetensors, qwen_3_4b.safetensors, flux2-vae.safetensors).
- Job: bench-1 option (a). carrier1-thorn and carrier5-thorn at p45_h+000_b+000; refs clay, depth and lineart
  (1024² inputs from work/boss-bench-1); prompt and negative from each bundle.json; 512², 8 steps, cfg 1, euler;
  seeds 2490001 and 2490002. One warm-up run is discarded; the `warm` rows are the measurement.
- Result: 120 s wall per image (113 s sampling), the same on all 4 warm runs. Peak 2.78 GB VRAM plus 6.37 GB GTT,
  1.8 GB RSS. For comparison, doris (Lemonade, sd-cpp Vulkan) measured about 123 s at the same settings.
