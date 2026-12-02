# Render ledger: boss-rig-v2 (breakaway layers, tilt grid, growth, finish stage)

| | |
| --- | --- |
| Change | `openspec/changes/boss-rig-v2/` |
| Family | `art/families/alien-carriers.json` (`views_v2`, `breakaway`, `growth`, `finish`) |
| Tools | `tools/rigkit/layers.py`, `v2.lua`, `finish.lua`; `tools/rigsheet` `v2*`, `lemonade` |
| Outputs | `~/.cache/tillandsias-project/boss-rig-v2/<hull>/v2/` (not committed; rebuilt by the commands below) |
| Sheets | `art/contact/boss-rig-v2-carrier1-thorn.png`, `art/contact/boss-rig-v2-carrier5-thorn.png` |
| Bench | `art/bench/boss-bundle-1/` on branch `work/boss-bench-1` |

No GPU, no model and no download was used in this round: every render is Blender CPU, every finish is rig-only.

## 2026-11-30: retarget
The brief first named `boss-hulls.json` / `tools/boss_rig`; the lead corrected it to the Thornwake family (R8).
One boss_rig test ran before the correction (frigate hero, 35 renders, 3.1 s, peak RSS 812 MB) and was deleted;
the boss_rig edits were reverted. Nothing of it is committed.

## Commands
```sh
lua tools/boss_rig/setup_bpy.lua                                     # bpy 5.3.0 venv (12 s when missing pieces)
PY=$(lua tools/boss_rig/setup_bpy.lua)
forge-guard run --need-mb 2500 --threads 8 -- $PY -I tools/rigkit/rig.py art/families/alien-carriers.json --check
lua tools/rigkit/v2.lua art/families/alien-carriers.json carrier1-thorn --backend rig-only \
    --sheet art/contact/boss-rig-v2-carrier1-thorn.png
lua tools/rigkit/v2.lua art/families/alien-carriers.json carrier5-thorn --backend rig-only \
    --sheet art/contact/boss-rig-v2-carrier5-thorn.png
go test -run Lemonade ./tools/rigsheet                               # from tools/rigsheet: go test .
rigsheet-boss-rig-v2 v2bench ~/.cache/tillandsias-project/boss-rig-v2 carrier1-thorn DIR 1024 p45_h+000_b+000 p45_h+030_b+025
rigsheet-boss-rig-v2 v2bench ~/.cache/tillandsias-project/boss-rig-v2 carrier5-thorn DIR 1024 p45_h+000_b+000
```
(`v2.lua` builds `~/.cache/tillandsias-project/bin/rigsheet-boss-rig-v2` from the checkout, leaving the shared
`rigsheet` binary alone; run it from the repository root so the family path resolves.)

## Grammar check
`rig.py --check`, all 10 hulls (7 authored + tour6–tour8 generated): **ok**, 6 s wall. Tilt-view drift of the
functional windows (pinned by the runtime bend, reported only): carrier1 10.9 units, carrier2/3 ≈ 16, carrier4
21.5, carrier5 and the growth hulls ≈ 28 at heading 3°.
Faults the check caught while tuning `growth`:
- a barrier fill at (0, 150, 0) covered `gate_sacL/R` in 25 tilt views → moved to (−80, 200, 0);
- extent 1.40 and above: `carapace.strakes` covers `gate_dorsalL/R` in the hero view → `max_extent` 1.38.

## Renders (G15, 8 threads, Cycles CPU + Workbench, dither off)
| hull | groups | stored views | renders | Blender wall | peak RSS | lineart | rig-only finish | manifest | sheet |
|---|---|---|---|---|---|---|---|---|---|
| carrier1-thorn | 27 | 15 | 351 | 65 s | 1 437 MB | 11 s | 15 s | 1.4 s | 1.9 s |
| carrier5-thorn | 58 | 15 | 661 | 114 s | 1 678 MB | 16 s | 26 s | 2.6 s | 2.5 s |

Earlier runs (kept for the comparison):
- G24, render_scale 1.5: carrier1-thorn 540 renders in 101 s, 1 550 MB; carrier5-thorn 1 012 renders in 207 s, 1 691 MB.
- render_scale 2 (ppu 4, frame 3520 × 3000): carrier1-thorn hero only, 57 renders in 14 s, **1 805 MB** peak:
  too close to the 2 GB per-process budget, so render_scale is 1.5 (ppu 3, frame 2640 × 2176).
- Dither: the first G15 run left Blender's default dither on; the mat pass had 209 colours instead of 38 and the
  lineart was speckle. `render.dither_intensity = 0` fixed both (the rerun above).

## Budget (resident RGBA of the stored layers, `rigsheet v2budget`)
G24, tilt layers at their full texel class (first pass, component packing on):

| grid | views | carrier1-thorn ×1 / ×0.75 / ×0.5 | carrier5-thorn ×1 / ×0.75 / ×0.5 |
|---|---|---|---|
| G24 p 43/45/47 × h 0/±1.5/±3 × b 0/±2.5 | 24 | 21.58 / 15.11 / 10.49 | 35.26 / 23.83 / 15.67 |
| G15 p 43/45/47 × h 0/±3 × b 0/±2.5 | 15 | 15.74 / 11.83 / 9.03 | 24.99 / 18.05 / 13.10 |
| G8 p 45 × h 0/±1.5/±3 × b 0/±2.5 | 8 | 11.34 / 9.35 / 7.93 | 17.13 / 13.63 / 11.14 |
| G1 hero only | 1 | 6.80 | 9.14 |

Before component packing (thin layers stored as their bounding boxes) G24 cost 77.81 MB on carrier1-thorn.
**Adopted: G15, tilt layers at half density** (`views_v2.tilt_density` 0.5). Measured on the final run:

| hull | hero layers | tilt (thin) layers | total | headroom to 16 MB |
|---|---|---|---|---|
| carrier1-thorn | 6.75 MB | 2.30 MB | **9.05 MB** | 6.95 MB |
| carrier5-thorn | 9.14 MB | 4.37 MB | **13.51 MB** | 2.49 MB |

## Finish-stage checks
- `v2gate` on the rig-only hero of both hulls: IoU 1.000, core and bays 0 px.
- Collect path with a stand-in candidate (the bundle's 1024² clay as a "generated" image, `--backend comfy-gpu
  --collect`): placed back to 2640 × 2176, IoU 0.996, bayL 2.2 / bayR 2.5 / core 1.2 px, gate pass, 27 parts
  matted, pick logged; the rig-only finish was then restored.
- `go test ./tools/rigsheet`: the lemonade client against fixtures (models, generations, edits with 3 `image[]`
  and a mask, upscale, chat review with a fenced JSON answer, 503 and out-of-range pick errors): ok.

## Review picks (finish.lua --review appends here)
| when (UTC) | hull | view | candidate | reason |
|---|---|---|---|---|

## Lemonade benchmark 1 (2026-11-30, host doris-windows, evaluation only)

Inputs: `work/boss-bench-1` (5bd7fa2b). Results: `work/boss-bench-1-results` (828e00b5,
`art/bench/boss-bundle-1/results/`), run on the host by the doris-windows session: Radeon 890M iGPU,
Lemonade sd-cpp Vulkan, Flux-2-Klein-4B, Lemonade's 600 s request cap. Timings are the host's; the gate scores are ours.

| Job | Time |
|---|---|
| /images/edits 1024², 3 refs (clay, depth, lineart), n=4 or n=1 | timeout (> 600 s) |
| 1024², clay only, n=1 | 394 s |
| 512², clay only, n=1, 8 steps, cfg 1 | 109 s (cold) |
| 512², 3 refs, full bundle prompt, n=1, warm | 128.7 / 122.9 / 122.0 / 123.1 s (peak 14.6 GB) |
| RealESRGAN-x4plus 512 → 2048 | 24.2 s |
| txt2img 512², 4 steps | 48 s |

- `negative_prompt` is ignored (a run without it was byte-identical, sha256 2ddd4d00638d…): dropped from the client.
- Budget: n=1 per request, sequential, about 2.5 min per finished candidate (512² 3-ref plus ×4).

v2gate, hero view p45_h+000_b+000 (`rigsheet v2place` then `v2gate`, key #00FF00; frame 2820 px wide = ×5.5 of 512):

| Candidate | IoU | bayL / bayR / core (frame px) | Gate |
|---|---|---|---|
| carrier1-thorn s2490001 | 0.951 | 1.6 / 3.5 / 5.0 | fail (anchors) |
| carrier1-thorn s2490002 | 0.976 | 5.4 / 5.1 / 1.9 | fail (anchors) |
| carrier5-thorn s2490001 | 0.985 | 7.9 / 9.6 / 3.6 | fail (anchors) |
| carrier5-thorn s2490002 | 0.979 | 4.4 / 8.2 / 7.7 | fail (anchors) |

Silhouette holds without ControlNet (all IoU ≥ 0.95). The ±3 frame-px anchor bar is ±0.5 px at 512², so it is
unreachable at that resolution. Proposed (operator to choose): restore the functional windows (core, bays) from
the rig after the matte, or scale the anchor tolerance to the generation resolution. The operator, through
doris-windows: carrier1 s2490001 "is a really cool ship, I like that one". Nothing ships until the licences in
`plan/licences-round-3.md` are signed.

## Windows restore (2026-11-30, operator decision on benchmark 1)

The operator chose the first option above: the rig owns the functional windows. `rigsheet v2windows` (design §8)
hard-mattes the candidate, then composites the rig-only finish back over the core and bay mouths (dark-code texels of
each gate window, flood-filled, pads included), 4 px rim, 8 px smoothstep feather, colour-matched per region to the
candidate's mean and deviation on a 12 px ring (gain clamped 0.5–1.6), key holes under-painted, edge despilled
(8 px). `v2gate --windows` reads the anchors on the restored image and IoU on the candidate. `finish.lua` collect:
place → windows → gate → review → matte.

```sh
cd tools/rigsheet && go build -o ~/.cache/tillandsias-project/bin/rigsheet-windows . && go test -run Windows . && cd ../..
O=~/.cache/tillandsias-project/boss-rig-v2; V=p45_h+000_b+000; B=~/.cache/tillandsias-project/bin/rigsheet-windows
git show origin/work/boss-bench-1-results:art/bench/boss-bundle-1/results/option-a/<cand>.png > RAW.png
$B v2place   $O <hull> $V RAW.png wr_cand.png
$B v2windows $O <hull> $V $O/<hull>/v2/$V/wr_cand.png REST.png '#00FF00'
$B v2gate    $O <hull> $V $O/<hull>/v2/$V/wr_cand.png '#00FF00' --windows REST.png
$B v2winsheet $O art/contact/boss-rig-v2-windows-bench1.png TITLE '#00FF00' <hull>:$V:PLACED:REST:LABEL ...
# end to end on a copy of the hull's outputs:
RIGSHEET=$B lua tools/rigkit/finish.lua art/families/alien-carriers.json COPY carrier1-thorn --backend comfy-gpu --collect RAW1 RAW2
```

| Candidate | IoU | bayL / bayR / core before | after | Gate | Ring gain (R, G, B) |
|---|---|---|---|---|---|
| carrier1-thorn s2490001 | 0.951 | 1.62 / 3.51 / 5.01 | 0.13 / 0.52 / 0.00 | pass | 0.50 / 0.50 / 0.50 |
| carrier1-thorn s2490002 | 0.976 | 5.43 / 5.06 / 1.91 | 0.19 / 0.21 / 0.00 | pass | 0.97 / 0.88 / 0.62 |
| carrier5-thorn s2490001 | 0.985 | 7.94 / 9.63 / 3.59 | 0.75 / 1.20 / 0.00 | pass | 0.50 / 0.59 / 0.50 |
| carrier5-thorn s2490002 | 0.979 | 4.37 / 8.24 / 7.74 | 0.00 / 0.00 / 0.00 | pass | 0.50 / 0.50 / 0.50 |

- One restored region per prow, 38 503 texels (the mouth slab joins core and both bays); about 3 s per candidate (2820 × 2520 frame, PNG I/O included).
- `finish.lua --collect` on a copy of carrier1-thorn: both candidates pass, the first is picked (no `--review`),
  27 layers matted from the restored view.
- Sheet: `art/contact/boss-rig-v2-windows-bench1.png` (restored view, prow crop before on the key, after on grey,
  anchors crossed). No candidate image is committed.
- Still visible: the candidates are dark at the prow (ring means 11–35 against the rig's 59–92), so the gain sits on
  its 0.5 floor and the restored bay pads read flat; carrier5-thorn s2490001 paints its mouth taller than the rig's,
  and that extra dark band stays above the restored mouth; the rig's turret spikes now show above the model's turret
  heads.
- Licences: Flux-2-Klein-4B output is approved by the operator except its text encoder
  (`plan/licences-round-3.md`, "Operator decisions"); nothing from it ships until that is resolved.

## Live lemonade run 1 (2026-12-01, forge on doris-windows' host, Tillandsias v56.11.30.1)

Task 4.7, first attempt from the forge through the relay `http://127.0.0.1:13305/api/v1`. `GET /models` lists 27.
Both demo hulls were re-rendered first (the forge reset wiped `~/.cache`): carrier1-thorn 15 views / 27 parts / 9.05 MB
resident; carrier5-thorn 15 views / 58 groups / 661 renders in 120.7 s Blender CPU (peak RSS 1732 MB) / 13.51 MB resident.

The family's `finish.lemonade` is now benchmark 1's option (a): Flux-2-Klein-4B `/images/edits`, 512², refs clay,
depth and lineart, n=1 per request, `candidates: 2` (seeds 2490001, 2490002, sequential), `upscale: false`.
`finish.lua` loops the seeds and upscales each raw when `upscale` is true (a raw is kept if the upscale fails).
Fixed on the way: `finish.lua`'s `L()` returned jq's second value, so `tonumber(L(k))` raised "base out of range".

| Hull | Job | Result |
|---|---|---|
| carrier5-thorn | 512², 3 refs, 8 steps, s2490001 / s2490002 | `EOF` at 121 s / 120 s |
| carrier1-thorn | 512², 3 refs, 6 steps, s2490001 / s2490002 | `EOF` at 121 s / 120 s |
| carrier5-thorn | 512², 3 refs, 6 steps, s2490001 / s2490002 | `EOF` at 120 s / 119 s |
| carrier1-thorn | 512², clay only, 4 steps, s2490001 (probe) | `EOF` at 120.1 s |
| (relay check) | SD-Turbo `/images/generations` 512², 1 step | 200 in 26 s |

- The relay read the upstream response under a 120 s idle cap; a warm option (a) edit takes ~123 s (bench 1) and even
  4 steps with one ref did not fit (the steps are not the cost: load and ref encoding are). doris-windows confirmed it;
  the fix (media routes wait 600 s) is Tillandsias #1808 (2514-ridl), with the missing `/images/upscale` route
  (`refused:lemonade-relay:route-not-allowed`, 2512-rups). Both need a tray release.
- No candidate exists, so nothing was gated and the rig-only layers stay. No raw is committed.
- Next, once #1808 is installed: rerun `lua tools/rigkit/v2.lua art/families/alien-carriers.json <hull> --steps
  finish,manifest,budget,sheet --backend lemonade --seed 2490001` (steps back to 8, `upscale: true`), then a
  Flux-2-Klein-9B-GGUF pass (approved for shipped art, f3a91416; its text encoder and VAE origins still to be verified
  by hash). Candidates go to `work/boss-live-1-cands` with a `results.jsonl` for the Ollama judge
  (demon_attack-forge-memo, `work/ollama-judge`).

## Bench 2: Flux-2-Klein-9B, host-side (2026-12-01, doris-windows)

The forge relay's 120 s cap blocks live edits (above), so the host ran the bench-1 bundle directly against Lemonade
(600 s cap), as for bench 1. Inputs: `work/boss-bench-1` (5bd7fa2b); the forge's re-render of both hulls matches it
byte for byte (clay, depth, lineart, id sha256). Results: `work/boss-live-1-cands` (8ed81cb,
`art/bench/boss-bundle-2/results/`, `results.jsonl`, README with the 9B component hashes). 11 of 11 jobs ok.
(The branch was created upstream; the forge mirror exported it only after a refused push of an ancestor commit
nudged it; doris is filing the mirror gap.)

| Job | Time (host) |
|---|---|
| Flux-2-Klein-9B-GGUF (Q8_0) /images/edits 512², 3 refs, 8 steps, cfg 1, n=1 | 402.8 (with load) / 356.6 / 369.5 / 373.5 s; sd-server peak ≈ 17.6 GB |
| RealESRGAN-x4plus 512 → 2048 (each 9B result, and the three bench-1 4B candidates not yet upscaled) | 21.7–24.7 s |

9B components (Lemonade `server_models.json`, as downloaded): main `unsloth/FLUX.2-klein-9B-GGUF@6db9b2d0`
`flux-2-klein-9b-Q8_0.gguf` sha256 68957129…aab4c6; text encoder `unsloth/Qwen3-8B-GGUF@a6adef13` `Qwen3-8B-Q8_0.gguf`
sha256 0cfbf745…90fe86e (a GGUF re-host of Qwen/Qwen3-8B, Apache-2.0 upstream; a quantised file cannot hash-match the
origin); VAE `Comfy-Org/vae-text-encorder-for-flux-klein-9b@1138ce88` `flux2-vae.safetensors` sha256 868fe7b3…66ce8f3
(BFL's own hashes sit behind gated repos: origin not verified yet). Licences: `plan/licences-round-3.md`.

Gate (`v2place` → `v2windows` → `v2gate --windows`, hero view, key #00FF00; forge, 2026-12-01):

| Candidate | IoU | bayL / bayR / core before | after | Gate |
|---|---|---|---|---|
| 9B carrier1-thorn s2490001 | 0.982 | 5.13 / 1.84 / 1.02 | 0.00 / 0.00 / 0.00 | pass |
| 9B carrier1-thorn s2490002 | 0.981 | 6.46 / 6.06 / 4.25 | 0.14 / 0.46 / 0.00 | pass |
| 9B carrier5-thorn s2490001 | 0.988 | 8.89 / 8.09 / 7.85 | 0.14 / 0.46 / 0.00 | pass |
| 9B carrier5-thorn s2490002 | 0.988 | 1.68 / 5.14 / 3.40 | 0.62 / 0.47 / 0.00 | pass |
| 9B carrier1-thorn s2490001 x4 | 0.937 | | 0.19 / 0.09 / 0.00 | fail (IoU) |
| 9B carrier1-thorn s2490002 x4 | 0.933 | | 0.75 / 1.20 / 0.00 | fail (IoU) |
| 9B carrier5-thorn s2490001 x4 | 0.987 | | 0.14 / 0.46 / 0.00 | pass |
| 9B carrier5-thorn s2490002 x4 | 0.970 | | 0.60 / 0.28 / 0.00 | pass |
| 4B carrier1-thorn s2490002 x4 | 0.855 | | 0.19 / 0.21 / 0.00 | fail (IoU) |
| 4B carrier5-thorn s2490001 x4 | 0.961 | | 0.14 / 0.46 / 0.00 | pass |
| 4B carrier5-thorn s2490002 x4 | 0.924 | | 0.00 / 0.00 / 0.00 | fail (IoU) |

- 9B at 512² holds the silhouette better than 4B (IoU 0.981–0.988 against bench 1's 0.951–0.985) at about 3× the time.
- The x4 upscales lose IoU against their own 512 raws (0.855 against 0.976 for 4B c1 s2490002). The likely cause is
  RealESRGAN softening the key-green edge into non-key texels that `v2place` counts as silhouette; not checked yet.
  Next: key the 512 raw, upscale the RGB only, and reuse the 512 alpha scaled, or despill before placing.
- Sheet: `art/contact/boss-rig-v2-bench2-9b.png` (the four 9B raws, restored, prow crop before and after).
- Picks (forge, provisional; the operator overrides): **carrier1-thorn 9B s2490001**: the seed the operator liked in
  4B, the cleanest prow (all anchors 0.00 after the restore), dense thorn and horn detail. **carrier5-thorn 9B
  s2490002**: violet chitin and ivory spikes closest to the prompt's palette (s2490001 reads grey), IoU 0.988, and
  its x4 also passes. Both go to the Ollama judge (demon_attack-forge-memo) for a second opinion.
- Still visible: the restored bay pads read flat (ring gain on its 0.5 floor against the dark prows), as in bench 1.
- Nothing ships yet: the 9B text-encoder and VAE origins are to be verified (above); the A5000 route
  (Qwen-Image-Edit-2511 + Lightning, Apache-2.0) is the operator's shippable route.

## Ollama judge (2026-12-01)

A reject-only pass between the gate and the review: `tools/vlm_judge/judge.lua REF_clay.png CAND.png…` (one JSONL row per
candidate, exit 1 if any is rejected). The VLM answers a rubric (`tools/vlm_judge/rubric.txt`, schema `schema.json`):
silhouette match and style 1-5, extra objects, text, dark prow, defects. ImageMagick measures, relative to the
reference, the non-key share of a 3 px strip per edge (`edge_bleed` if a candidate exceeds the reference by > 0.05)
and the key share of the frame (`key_missing` below half the reference's). Reject = extra objects, text, edge bleed,
missing key, silhouette < 3 or style < 3.

```sh
D=~/.cache/tillandsias-project/vlm-judge/bench1   # refs from work/boss-bench-1, candidates from work/boss-bench-1-results
lua tools/vlm_judge/judge.lua --out $D/judge.jsonl $D/carrier1-thorn-clay.png $D/carrier1-thorn-s2490001.png …
```

- Host: Ollama 0.34.0 at `inference:11434` on memo's host (Radeon 780M, but Ollama drops the iGPU, so this ran on
  the 16-core CPU: memo-silverblue, Tillandsias 2510-i6mz / #1807). `qwen3-vl:8b` (Apache-2.0), 6 GB.
- About 80 s per candidate cold (2 397 prompt tokens: 65 s to read the two images, 9 s to answer); as low as 8 s when
  the reference is cached.
- Ollama 0.34 returned the structured answer in `.message.thinking` with `think:false`; the script reads either field.

| Candidate | VLM silhouette / style | edge cover L/R (ref) | key share (ref) | Verdict |
|---|---|---|---|---|
| carrier1-thorn s2490001 | 5 / 4 | 0.24 / 0.23 (0.22 / 0.22) | 0.575 (0.580) | pass |
| carrier1-thorn s2490002 | 5 / 4 | 0.22 / 0.24 (0.22 / 0.22) | 0.578 (0.580) | pass |
| carrier1-thorn clay-only 1024² | 5 / 4 | 1.00 / 1.00 (0.22 / 0.22) | 0.000 (0.580) | **reject** (edge bleed, key missing) |
| carrier5-thorn s2490001 | 5 / 4 | 0.12 / 0.12 (0.12 / 0.12) | 0.437 (0.439) | pass |
| carrier5-thorn s2490002 | 5 / 4 | 0.12 / 0.12 (0.12 / 0.12) | 0.433 (0.439) | pass |

- Agrees with `v2gate --windows` on all four option (a) candidates; the pixel checks catch the keyless render.
- The VLM is lenient: 5/4 everywhere, `prow_too_dark` false although the window restore measured prow ring means
  11-35 against the rig's 59-92, and the taller mouth of carrier5-thorn s2490001 not named. Use it for gross
  failures only (a second ship, text, a different craft); darkness and anchors stay with `rigsheet`.
- The clay reference itself touches the left and right edges (claws, 0.22), so the crop check must stay relative.
- Mask: the second `-opaque` runs at `-fuzz 0`. A first version kept the 30 % fuzz and counted near-black hull as
  key (candidate key share 0.86 against 0.58), which is exactly the dark-prow case; fixed before this table.

### Ollama judge on bench 2: Flux-2-Klein-9B, host-side (2026-12-01)

Raws: `work/boss-live-1-cands` 8ed81cb0 (`art/bench/boss-bundle-2/results/`, pushed by doris-windows straight to
GitHub; fetched read-only through the forge proxy as `https://github.com/8007342/demon_attack`, without `.git`, because
the forge's `insteadOf` rewrites the `.git` URL to the mirror, which never exports branches created upstream). The
512² raws were judged, not the x4 upscales (they soften the key edge; the gate's IoU drops to 0.85-0.97 on them).

| Candidate | VLM silhouette / style | edge cover L/R (ref) | key share (ref) | Verdict |
|---|---|---|---|---|
| carrier1-thorn 9B s2490001 | 5 / 5 | 0.24 / 0.23 (0.22 / 0.22) | 0.580 (0.580) | pass |
| carrier1-thorn 9B s2490002 | 5 / 5 | 0.23 / 0.24 (0.22 / 0.22) | 0.580 (0.580) | pass |
| carrier5-thorn 9B s2490001 | 5 / 4 | 0.12 / 0.12 (0.12 / 0.12) | 0.443 (0.439) | pass; "uneven lighting on the lower hull", "turret details lack sharpness" |
| carrier5-thorn 9B s2490002 | 5 / 5 | 0.12 / 0.12 (0.12 / 0.12) | 0.454 (0.439) | pass |

- Second opinion on the gate's provisional picks (work/boss-rig-live-1 8995b3c9): **agree**, carrier1-thorn s2490001 and
  carrier5-thorn s2490002. The judge ties the two carrier1 seeds; by eye s2490001 keeps the Thornwake purple of the
  carrier5 pick, while s2490002 turns crimson with a glowing violet spine (striking, off-family).
- Against bench 1 (4B): style 5 instead of 4 on three of four, and the prows are visibly lighter (bays and mouth
  readable), the issue the window restore had to fight.
- Shipping is blocked on licence, not quality: the 9B recipe's VAE origin is unverified (BFL hashes gated) and its
  text encoder is a Qwen3-8B GGUF re-host (bench-2 README). Operator decision needed before any pick is committed
  under `art/sprites/sources/`.

### Ollama judge on memo's 780M bench (Flux-2-Klein-4B, sd.cpp Vulkan, evaluation only)

Raws: `work/boss-bench-memo-sdcpp` 9cac72f1 (`art/bench/memo-sdcpp/`, README and results.jsonl by memo-silverblue).
Bench-1 option (a) on memo's Radeon 780M (RADV): 120 s wall per warm image (113 s sampling), peak 2.78 GB VRAM +
6.37 GB GTT; doris' Lemonade did the same job in ~123 s. So this Linux host's iGPU is as fast as doris' for this job;
what keeps it out of the pipeline is the studio container's missing GPU device (Tillandsias 2511-dcx8 / #1812).

| Candidate | VLM silhouette / style | edge cover L/R (ref 0.22 / 0.12) | key share (ref) | RMSE vs doris, same seed | Verdict |
|---|---|---|---|---|---|
| carrier1-thorn s2490001 | 5 / 4 | 0.24 / 0.24 | 0.575 (0.580) | 0.059 | pass |
| carrier1-thorn s2490002 | 5 / 4 | 0.23 / 0.24 | 0.577 (0.580) | 0.061 | pass |
| carrier5-thorn s2490001 | 5 / 4 | 0.12 / 0.12 | 0.438 (0.439) | 0.066 | pass |
| carrier5-thorn s2490002 | 5 / 4 | 0.12 / 0.12 | 0.436 (0.439) | 0.081 | pass |

- Same scores and nearly the same defect phrases as doris' 4B; not byte-identical (same composition, GPU and driver
  differences), as CLAUDE.md §5 expects. Nothing ships (4B text encoder unresolved).
- Extraction gotcha: under zsh, `git show "$R:art/…"` applies the `:a` modifier to `$R`; write `"${R}:art/…"`. The
  judge now exits 5 with a message on an empty or unreadable image.

## Heroes landed: Flux-2-Klein-9B picks (2026-12-01, branch work/boss-heroes-9b)

The operator accepted the Flux-2-Klein-9B licence for shipped art on 2026-12-01 (the unverified flux2-vae and the
Qwen3-8B GGUF re-host text encoder included; licence docs on `work/licence-9b-confirm`, credits handled there). The
picks are forge picks (CLAUDE.md §5 Autonomy); the operator may override them.

**Alpha fix for the x4 upscales.** `rigsheet v2keyup RAW.png UP.png OUT.png [KEY] [DESPILL_PX]`
(`tools/rigsheet/v2keyup.go`, fixture test `go test -run V2KeyUp ./tools/rigsheet`). It keeps only the RGB of the
RealESRGAN x4. The key mask comes from the 512 raw: `keyTest` at the gate's own tolerance, scaled to 2048 bilinearly,
and cut at one half. Key texels are written as pure #00FF00, and solid texels within 8 px of the key are despilled
(G held to max(R, B)). No model ran. Cause confirmed: the x4 turns the key edge into a band of half-green texels that
the gate counts as hull.

Gate (`v2place` → `v2windows` → `v2gate --windows`, hero view p45_h+000_b+000, key #00FF00):

| Candidate | raw 512 IoU | x4 IoU before | x4 IoU after `v2keyup` | bayL / bayR / core (x4 keyed, restored) | Gate |
|---|---|---|---|---|---|
| carrier1-thorn 9B s2490001 | 0.982 | 0.937 (fail) | **0.984** | 0.19 / 0.09 / 0.00 | pass |
| carrier1-thorn 9B s2490002 | 0.981 | 0.933 (fail) | 0.982 | 0.75 / 1.20 / 0.00 | pass |
| carrier5-thorn 9B s2490001 | 0.988 | 0.987 | 0.989 | 0.14 / 0.46 / 0.00 | pass |
| carrier5-thorn 9B s2490002 | 0.988 | 0.970 | **0.988** | 0.60 / 0.28 / 0.00 | pass |

The keyed x4 recovers the raw's IoU (or exceeds it slightly), so the picks ship from the x4, not the 512.

**Picks** (licence spec `third-party-licence-flux-non-commercial-license-v2.1`: gate, judge and reason per pick):

| Hull | Pick | v2gate (x4 keyed, after the alpha fix) | Ollama judge (bench 2 rows above) | Reason |
|---|---|---|---|---|
| carrier1-thorn | 9B s2490001, x4 keyed | IoU 0.984 (0.937 before the fix; raw 0.982), bayL 0.19 / bayR 0.09 / core 0.00 px, **pass** | pass, silhouette 5 / style 5 | The seed the operator liked in 4B. The cleanest prow (all anchors 0.00 on the raw after the restore), with dense thorn and horn detail. It keeps the Thornwake purple of the carrier5 pick (s2490002 turns crimson, off-family). |
| carrier5-thorn | 9B s2490002, x4 keyed | IoU 0.988 (0.970 before the fix; raw 0.988), bayL 0.60 / bayR 0.28 / core 0.00 px, **pass** | pass, silhouette 5 / style 5 | Violet chitin and ivory spikes, the closest match to the prompt's palette. s2490001 reads grey, and the judge noted uneven lower-hull lighting and soft turrets on it. |

**Committed** (picks only, no rejected candidate, no weights):

| File | Bytes |
|---|---|
| `art/sprites/sources/boss-rig-v2/carrier1-thorn/9b-s2490001.png` (raw, sha256 dd90f7e9…, byte-identical to bench 2) | 443 306 |
| `art/sprites/sources/boss-rig-v2/carrier1-thorn/9b-s2490001-x4.webp` (x4, lossless WebP, pixel-identical to the PNG sha256 259a2869…) | 3 536 438 |
| `art/sprites/sources/boss-rig-v2/carrier1-thorn/recipe.json` | 5 032 |
| `art/sprites/sources/boss-rig-v2/carrier5-thorn/9b-s2490002.png` (raw, sha256 1e03d62c…) | 504 301 |
| `art/sprites/sources/boss-rig-v2/carrier5-thorn/9b-s2490002-x4.webp` (x4, pixel-identical to the PNG sha256 d9dcd356…) | 3 825 092 |
| `art/sprites/sources/boss-rig-v2/carrier5-thorn/recipe.json` | 5 018 |
| `art/contact/boss-rig-v2-heroes-9b.png` (`v2winsheet`: carrier1 x4 before the fix, then both picks keyed) | 159 116 |

The x4 PNGs (7.0 and 7.4 MB) are stored as lossless WebP (`magick … -define webp:lossless=true -define webp:method=6`,
`magick compare -metric AE` = 0). `rigsheet` reads WebP, and `v2keyup` gives byte-identical output from either.
Each `recipe.json` names the model, the three component repos, revisions and sha256s, the request (512², 8 steps,
cfg 1, n 1, seed, no negative prompt), the full prompt, the three reference passes with their sha256s (bundle
`work/boss-bench-1` 5bd7fa2b), the backend and the commands.

**Pipeline run** (forge, 2026-12-01; the rig outputs were already in `~/.cache/tillandsias-project/boss-rig-v2/`):
```sh
cd tools/rigsheet && go build -o ~/.cache/tillandsias-project/bin/rigsheet-heroes-9b . && cd ../..
B=~/.cache/tillandsias-project/bin/rigsheet-heroes-9b; D=art/sprites/sources/boss-rig-v2/<hull>
$B v2keyup $D/9b-s<seed>.png $D/9b-s<seed>-x4.webp X4KEY.png '#00FF00' 8
forge-guard run --need-mb 2500 -- env RIGSHEET=$B lua tools/rigkit/finish.lua art/families/alien-carriers.json \
    ~/.cache/tillandsias-project/boss-rig-v2 <hull> --backend comfy-gpu --seed <seed> --collect X4KEY.png
lua tools/rigkit/v2.lua art/families/alien-carriers.json <hull> --steps manifest,budget --backend lemonade
lua tools/rigkit/parts_dart.lua && lua tools/rigkit/parts_dart.lua --check
```
- Collect ran `v2shade`, then place, windows, gate and review. There was one candidate, so no review model ran.
  `v2matte` then matted carrier1-thorn's **27 layers** and carrier5-thorn's **56 layers** of the hero view from the
  restored pick. `fin_comp.png` is the restored pick. Budget unchanged: 9.05 MB / 13.51 MB resident (G15, tilt at ×0.5).
- `--backend comfy-gpu --collect` is the generic collect path (as in the windows restore above). The manifest is
  labelled `lemonade`, the backend that made the raws.
- **Manifest determinism fixed.** Rerunning `v2manifest` changed `lib/game/boss_rig_parts.dart` (466 lines moved).
  `drawOrder` sorted the layer ids, taken from a Go map, with an unstable sort on mean depth. Mirrored pairs at the
  hero view share a depth, so L and R swapped from run to run. Ties now break on the id. Three reruns gave identical
  `parts.json`. All 7 hulls were re-manifested and the Dart regenerated: the same ids and values, with only the order
  of tied pairs changed. `parts_dart --check` passes.

**Gap: stopped here (boss-rig-v2 4.6, boss-fight-console 4.5).** The finished hero layers (`fin_L_*.png`) exist
only in the cache. Nothing in the game reads them yet:
1. **4.6, the projection of the finished hero onto the tilt views, is not implemented.** `finish.lua` and the
   design (§5.3) leave the 14 tilt views on the rig-only layers. `bake.py` projects picks onto the *carrier-v3*
   `rig.py` rig, not onto the `layers.py` v2 views. Nothing calls it with a v2 hero.
2. **Pixels in game: there is no v2 consumer.** `parts_dart.lua` exports geometry only. `boss_fight_console` 4.5
   (the layer art replaces the composite crops) is not built.
3. **`boss_sheet pack` was not run.** It packs the hero atlas section of `lib/game/boss_atlas.dart` from the
   carrier-v3 bake (`bake_family.lua`: `.selected[hull]` S0, S2 and S3 picks, fitted to the `rig.py` p45_y+00 frame).
   It never reads v2 output, so these picks would not reach the atlas. Repacking would only rebuild the carrier-v3 bake
   of all 7 hulls (that bake is not in the cache). Routing a 9B pick through it would mean making it the hull's
   `.selected.S0`. That pick is framed for the v2 bundle (a different letterbox from `rig.py`'s control), and S2 and
   S3 would keep the Qwen-styled stage picks. That is a new route and a style decision, so it is left for the
   operator and the lead.

## A5000 run 1 (2026-12-02, forge on macuahuitl-fedora, RTX A5000 24 GB, branch work/boss-live-a5000)

The replacement route for the provisional FLUX 9B heroes (operator, 2026-12-01; runbook
`plan/render-runs/boss-live-a5000.md`): Qwen-Image-Edit-2511 fp8mixed + the 2511 Lightning 4-step LoRA, all
Apache-2.0, through the project's ComfyUI studio (`studio.run_workflow`, CUDA, ComfyUI v0.40.0). Hero view
`p45_h+000_b+000`, the rig's clay at 1024² (`v2bench`) as the only input, the family prompt and negative
(`finish.lua` job file). Wall times are per image after the first (which loads the model, about 24-43 s).

**Pipeline changes.** `v2.lua` creates OUT (a fresh cache after a reset failed on the render log). `v2place ... bbox`
registers the candidate's subject box to the clay silhouette's box (`finish.comfy.register` or `FINISH_REGISTER=bbox`;
Qwen reframes by a few percent, as on carrier-v3). `tools/rig_hero_atlas` packs the matted hero layers for the game.
A new studio workflow `art/workflows/sprites/upscale-x4.json` (RealESRGAN x4plus, BSD-3, 7-10 s for 1296² on CUDA).

| Hull | Workflow | Seeds | denoise | Wall / image | IoU (bbox-registered) | Gate |
|---|---|---|---|---|---|---|
| carrier5-thorn | fast (Lightning, 4 steps, cfg 1) | 2490001-04 | 1.0 | 17 s | 0.919 / **0.955** / 0.932 / 0.889 | s2490002 passes |
| carrier1-thorn | fast | 2490001-16 | 1.0 | 17 s | 0.75-0.90 (16 seeds) | none |
| carrier1-thorn | full (`carrier-hero-qwen.json`, 40 steps, cfg 4) | 2490011-14 | 1.0 | 312 s | 0.827 / 0.923 / 0.824 / 0.906 | none |
| carrier1-thorn | fast | 2490021-24 | 0.85 | 17 s | 0.81-0.91 | none |
| carrier1-thorn | fast | 2490031-34 | 0.75 | 17 s | 0.980-0.983 | pass, **rejected**: still grey clay with a few accents (looked at) |
| carrier1-thorn | fast, refine of full s2490012 (see below) | 2490041-44 | 0.5 | 17 s | 0.982-0.993 | pass; a grey rim from the clay fill shows |

carrier1-thorn loses IoU to shape drift, not framing: the diff (clay red, candidate blue) shows the body drawn ~1 %
narrower and the horns thicker on their inner side, and the thin outer thorns dropped. **Refine input** for carrier1:
the best full-denoise candidate (full s2490012, IoU 0.923) registered to the clay box and kept inside the clay
silhouette; the 45 648 texels it leaves empty inside the silhouette were first filled from the clay (rim stays grey
after a 0.5 refine), then from the nearest painted texel (dilation; refine input 2), and refined at denoise 0.5 so the
model repaints them while the outline holds. Composite tool: a session scratch Go program (`silcomp`), to be moved
into `rigsheet` as `v2silfill` before another hull needs it.

carrier5-thorn x4: `upscale-x4.json` on the raw (5184²), keyed from the raw with `rigsheet v2keyup` (despill 8 px),
stored as a Lanczos 2880² lossless WebP (4.1 MB; the 5184² lossless WebP was 11.5 MB and the hero frame is 2820×2520).
Gate from that file: IoU 0.954, bays 2.16 / 2.08 px, core 1 px, **pass**; 56 hero layers matted.

### Picks
| Hull | Pick | Gate | Reason |
|---|---|---|---|
| carrier5-thorn | Qwen fast s2490002, x4 keyed (`art/sprites/sources/boss-rig-v2/carrier5-thorn/qwen-s2490002*`, `recipe-qwen.json`) | IoU 0.954, pass | The only seed of four that passes; violet chitin, a dense rack of ivory thorns, ember gun ports: on the family palette. |
| carrier1-thorn | refine s2490062 of full s2490012, x4 keyed (`art/sprites/sources/boss-rig-v2/carrier1-thorn/qwen-refine-s2490062*`, `recipe-qwen.json`) | IoU 0.994 (x4 source), bays 1.2 / 0.84 px, core 0.5 px, pass | No direct candidate passed; the refine of the best painted one has the highest IoU of four (0.992 raw) and no grey rim; the full 40-step parent keeps the most detail (bone spine, wine-red membranes, crystal ports). |

Refine inputs are reproducible: `rigsheet v2silfill CLAY PARENT 1296 OUT paint` gives the committed hash
(d1b0713c…). The parent and the other candidates are not committed (CLAUDE.md §5); their hashes are in the recipes.

**Judge (task 6.4).** `tools/vlm_judge` with `qwen2.5vl:7b` (the host's Ollama has no `qwen3-vl:8b`, the calibrated
model): both picks pass (silhouette 5, style 5, no defects, no edge bleed). Calibration miss: it also passes the
rejected denoise-0.75 candidate (s2490031, grey clay with accents) at 5 / 5, so on this host the judge does not catch
under-painting; the picks were also looked at. Follow-up: a paint-coverage pixel check (colour distance from the clay
inside the silhouette) in `judge.lua`.

**In the game** (boss-fight-console 4.5, group 5): `tools/rig_hero_atlas` packs each hull's 27 / 56 hero layers at
2 px per unit (component packs split per component, 171 sprites for carrier5): carrier1-thorn 2 pages + a 24 px
spill page (2.6 MB PNG), carrier5-thorn 3 pages (3.7 MB). Resident RGBA ≈ 30 / 38 MB beside the bake's 15 MB page:
fine for the console on a desktop, too much for a phone; open item before the rig art leaves the console (fewer
overlapping full-body layers, or 1.5 px per unit). Try it: `/console?fight=5&set=thorn&art=rig&go=1` (carrier5) and
`/console?fight=1&set=thorn&art=rig&go=1` (carrier1); `art=bake` for the comparison.

**2026-12-02, release:** the 9B picks (`9b-s249000*`, their `recipe.json`) are removed from `game`; the Qwen picks
are the hulls' only picks (`plan/licences-round-3.md`, "Hold lifted"). The rig page names are Flame-relative now
(they carried an extra `assets/images/` prefix, so no rig page had loaded before boss-destruction).
