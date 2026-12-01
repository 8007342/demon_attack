# boss-bench-2 (host-side, Windows, 2026-12-01)

Run by doris-windows directly against host Lemonade (no forge relay), sd-cpp Vulkan on the iGPU.
Inputs: the bench-1 bundle (work/boss-bench-1 5bd7fa2b), hero view p45_h+000_b+000.

1. RealESRGAN-x4plus x4 of the three bench-1 Klein-4B candidates not yet upscaled: 21.7-22.7 s each.
2. Flux-2-Klein-9B-GGUF /images/edits: 512x512, image[] = clay, depth, lineart; steps 8, cfg 1, n=1;
   seeds 2490001/2490002; no negative_prompt. Each result upscaled x4 (22.4-24.7 s).
   - wall: 402.8 s (first, includes load), 356.6, 369.5, 373.5 s. Bench-1 4B, same settings: ~123 s.
   - peak working set of sd-server: ~17.6 GB (4B: 14.6 GB). None hit the 600 s cap.

All rows are in results.jsonl (model, endpoint, hull, view, seed, steps, wall_s, peak, input, output, sha256, error).

## 9B recipe components (Lemonade server_models.json), for origin checks
| part | file | sha256 | licence note |
|---|---|---|---|
| main | unsloth/FLUX.2-klein-9B-GGUF@6db9b2d0 flux-2-klein-9b-Q8_0.gguf | 68957129335ce59ddadcb771f9c375f0ceb587b9c03a104e427fe303d3aab4c6 | FLUX Non-Commercial v2.1 (LICENSE sha 468d9f43...); operator-approved for the FOSS game |
| text_encoder | unsloth/Qwen3-8B-GGUF@a6adef130ffb23ddaf1a62fec9dced968c9bc482 Qwen3-8B-Q8_0.gguf | 0cfbf745760f07a76ddeb358dd025a27f2e11d1ca9c9a4169a373d52990fe86e | GGUF re-host of Qwen/Qwen3-8B (Apache-2.0 upstream); a quant cannot hash-match the origin |
| vae | Comfy-Org/vae-text-encorder-for-flux-klein-9b@1138ce884c8e977cdacacbe779784fec4426bb3f split_files/vae/flux2-vae.safetensors | 868fe7b343cc8f3a19dbcfcafbc3d5f888802be3f89bd81b65b3621a066ce8f3 | origin NOT verified: BFL's vae hashes are behind gated repos |
