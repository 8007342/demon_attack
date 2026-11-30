# boss-bench-1 results — host doris (Radeon 890M iGPU, Vulkan sd-cpp), 2026-11-30

Run by doris-windows against host Lemonade (contract 2490-dalc). Evaluation only; nothing here ships
(licence record: work/model-licences; Flux-2-Klein-4B text encoder and VAE origin still UNRESOLVED).

Backend: Lemonade sd-cpp **vulkan** (`--vae-tiling --diffusion-fa`), model Flux-2-Klein-4B.
sd-server peak working set ~17.7 GB (shared iGPU memory). Lemonade cuts a backend request at **600 s**.

| endpoint | size | refs | n | steps | cfg | seed | result | wall s |
|---|---|---|---|---|---|---|---|---|
| /images/edits | 1024² | clay+depth+lineart | 4 | 8 | 1 | 2490001 | timeout (600 s cap) | 601 |
| /images/edits | 1024² | clay+depth+lineart | 1 | 8 | 1 | 2490001 | timeout (600 s cap) | 601 |
| /images/edits | 512² | clay | 1 | 8 | 1 | 2490001 | ok | 109 |
| /images/edits | 512² | clay+depth+lineart | 1 | 8 | 1 | 2490001 | ok | 202 |
| /images/edits | 1024² | clay | 1 | 8 | 1 | 2490001 | ok (PNG here) | 394 |
| /images/generations | 512² | — | 1 | 4 | default | 1 | ok | 48 |

The 1024² clay-only PNG used a SHORT test prompt ("Repaint as a dark violet alien organic carrier
warship, bone thorns, on flat green"), not bundle.json's prompt; negative_prompt not sent. Not gated.
Every reference image costs roughly +45 s at 512²; three refs at 1024² exceed the 600 s cap.
