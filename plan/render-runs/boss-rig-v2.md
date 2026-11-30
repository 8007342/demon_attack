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
