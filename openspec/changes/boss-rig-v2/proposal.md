# Proposal: boss-rig-v2, the high-definition boss asset pipeline

## Why
The operator asked for a pipeline that renders high-definition boss ship assets and their composable variants:
later runs will show larger, more complex carriers, and sprites at a few slightly different angles should make
the winglets, antennae, horns and spikes tilt with the ship (faked 3D). Today:
- The live boss art is the Thornwake carriers (R8, `plan/operator-feedback-2026-11-15b.md`; family
  `art/families/alien-carriers.json`, built by `tools/rigkit` and `tools/rigsheet`). carrier-v3 stores one view
  (45, 0) and bends it at runtime, so thin protrusions never show real parallax.
- A component breaks off as a hand-cut piece of a module layer (carrier-hatches C5); there is no per-part sprite,
  pivot or release stage that a debris system can read.
- Tours stop at five; R8 item 4 asks for hulls that keep growing (more cannons, spikes, barriers; sets per run).
- The only generative finish ran on a big GPU on another host. This host has an NPU and an iGPU, and the host
  agent is preparing a local OpenAI-compatible endpoint (Lemonade, contract 2490-dalc), which has no ControlNet.

The first brief named `art/families/boss-hulls.json` and `tools/boss_rig`; the lead corrected it on 2026-11-30
(that gargoyle-face direction is superseded by R8). Everything here targets the Thornwake family and rigkit.
Nothing was kept on `tools/boss_rig`: the generic parts (the layer render, the normal+depth pass, the fracture
rules, the tilt basis) were ported into `tools/rigkit`.

## What Changes
- **Breakaway part layers** (`tools/rigkit/layers.py`, family `breakaway`): per hull, every module instance yields
  a body, an armour and a spikes group (or authored groups). Each is rendered alone per stored view, cropped, with
  its pivot, root and debris components (one per array element), and the damage stage that releases it (shield,
  hatch tiers, armour steps, collapse). The manifest `parts.json` (`demon-attack.boss-parts/v1`, design §1) is
  the interface for `boss-fight-console`'s debris.
- **Tilt grid** (family `views_v2`): pitch 43/45/47 × heading −3/0/+3 × bank −2.5/0/+2.5 (G15: 27 views, 15
  stored), spanning the carrier-v3 bend. The hero view stores every layer; the other views store only the thin
  layers, at half density. Measured 13.51 MB (carrier5-thorn) and 9.05 MB (carrier1-thorn) against 16 MB.
- **Composable growth** (family `growth`): tours 6+ by rule from carrier5-thorn (slot fills, set swaps, extent
  step and caps); `rig.py --check` validates them, plus the breakaway coverage, the hatch rows against
  `CarrierHatches` and the tilt views' windows.
- **Backend-neutral finish** (`tools/rigkit/finish.lua`, `rigsheet v2*`, `rigsheet lemonade`): one interface,
  backends `rig-only` (runs today, CPU), `comfy-gpu` (job specs for the studio) and `lemonade` (client against the
  draft contract, fixture-tested, pending). Silhouette fidelity is the pipeline's: the projection bake with the id
  mask as the hard matte, gated by IoU ≥ 0.95 and the windows within 3 px. Optional vision review logs picks.
- **Benchmark bundle** for the host (`rigsheet v2bench`): clay, depth, lineart and id at 1024² + `bundle.json`.

Not in this round: no change to `lib/`, the shipped atlases or packs; the runtime that crossfades tilt views and
the debris interface belong to later changes (`boss-fight-console`, a carrier runtime change).

## Impact
- New: `tools/rigkit/layers.py`, `finish.lua`, `v2.lua`; `tools/rigsheet/v2.go`, `lemonade.go` (+ test, fixtures).
- Changed: `tools/rigkit/rigkit.py` (growth, fracture groups, tilt basis), `tools/rigkit/rig.py` (`--check`),
  `art/families/alien-carriers.json` (`views_v2`, `breakaway`, `growth`, `finish`; three generated hulls appear
  only in memory).
- Outputs live in `~/.cache/tillandsias-project/boss-rig-v2/`; committed: two contact sheets under
  `art/contact/`, the ledger `plan/render-runs/boss-rig-v2.md`.
- Spec: `local-image-asset-pipeline` gains four requirements.
