# Tasks

## 0. Retarget (2026-11-30)
- [x] 0.1 Brief corrected by the lead: `boss-hulls.json` / `tools/boss_rig` are superseded (R8); target `alien-carriers.json` with `tools/rigkit` and `tools/rigsheet`, demo hulls carrier1-thorn and carrier5-thorn. The early boss_rig edits were reverted; the layer renderer, nd pass, fracture rules and tilt basis were ported (design §0)

## 1. Breakaway part layers (design §1)
- [x] 1.1 Family `breakaway` block: stages, armour tags, thin types and exceptions, runtime and core slots, releases by mount and detach rank, hatch rows (= `CarrierHatches._rows`) and reach
- [x] 1.2 `rigkit.fracture_groups`, `hatch_release`, `verify_hatch_rows`; `rig.py --check` gates coverage (every prim in one group), stages and the hatch rows
- [x] 1.3 `tools/rigkit/layers.py`: per stored view, composite clay / mat / nd and every group alone (cropped nd + mat), pivots, roots, per-component root, axis, length, size class and release
- [x] 1.4 `rigsheet v2manifest`: `parts.json` (`demon-attack.boss-parts/v1`) with draw order from per-pixel depth, mirror rule, component packing and resident bytes
- [x] 1.5 Hand-off to `boss-fight-console`: the debris interface reads `parts.json` (they own the consumer; this change owns the format): `tools/rigkit/parts_dart.lua` → `lib/game/boss_rig_parts.dart`, read by `bossRigCatalogue` (boss-fight-console design §3.4)

## 2. Tilt grid and budget (design §2)
- [x] 2.1 `rigkit.view_basis3 / view_tag3 / views_v2` (pitch, heading, bank; mirror-reduced storage)
- [x] 2.2 Measure G24, G15, G8 and densities 1.0 / 0.75 / 0.5 on both demo hulls (`rigsheet v2budget`; ledger)
- [x] 2.3 Adopt G15 with tilt layers at half density (`views_v2.tilt_density`), 13.51 MB / 9.05 MB measured
- [x] 2.4 `rig.py --check`: windows clear of thin layers in every stored view; drift reported (pinned by the bend)
- [ ] 2.5 Runtime (a carrier runtime change, not here): crossfade the two nearest stored views per axis for the thin layers while the body bends

## 3. Composable growth (design §4)
- [x] 3.1 Family `growth`: base carrier5-thorn, fills (emitter aft, blister stern + spines crown, barrier aft palisade), extent step 0.03 to 1.38, cap 40 instances
- [x] 3.2 `rigkit.expand_growth` / `check_growth`; `rig.py --check` validates tour6–tour8 (counts, caps, symmetry, gate, windows)
- [ ] 3.3 Extent past 1.38: the dorsal gates' clear zones must scale with the carapace (strakes cover them at 1.40); then raise `growth.max_extent`

## 4. Finish stage (design §5)
- [x] 4.1 `rigsheet v2lineart` (silhouette, depth steps, creases, material borders)
- [x] 4.2 `rig-only` backend: `rigsheet v2shade` (normal, depth, lineart, material ramps; hard matte)
- [x] 4.3 `tools/rigkit/finish.lua`: one interface, backend auto-selection (lemonade probe → studio up → rig-only), collect path (v2place → v2gate → review → v2matte), ledger log of review picks
- [x] 4.4 `rigsheet lemonade` client (models, generations, edits, upscale, chat review) with base URL and models as job fields; fixture test `go test -run Lemonade ./tools/rigsheet`
- [x] 4.5 `rigsheet v2gate` (IoU of the model's silhouette on the key against the mat alpha, core and bay windows within 3 px) and `v2matte` (projection bake with the mat alpha as the hard matte, rig-only under-paint)
- [ ] 4.6 Tilt views from a generative hero: project the finished hero onto the mesh (the `tools/rigkit/bake.py` route) instead of the rig-only shade (still open on 2026-12-01: the 9B heroes are matted into the hero view only; `bake.py` projects onto the carrier-v3 `rig.py` rig, not the v2 views; ledger "Heroes landed")
- [ ] 4.7 First live lemonade run once Tillandsias ships #1775 (probe, one hero job per demo hull, gate, review, ledger). The forge relay's 120 s cap still blocks the live call (#1808); the hero jobs ran host-side as bench 2, and their picks are gated, judged and collected (4.12)
- [x] 4.8 comfy-gpu: run one studio job from `jobs/comfy-<view>.json` through `--collect` (A5000 run 1, 2026-12-02: Qwen-Image-Edit-2511 picks for carrier1-thorn and carrier5-thorn; `v2place ... bbox`, `rigsheet v2silfill`; ledger "A5000 run 1")
- [x] 4.9 `rigsheet v2windows` (design §8): hard matte, the functional windows (core, bays) restored from the rig-only finish with a feathered, colour-matched rim, key holes under-painted and the edge despilled; parameters `finish.windows`
- [x] 4.10 `v2gate --windows`: anchors on the restored image, IoU on the candidate's own silhouette; `finish.lua` collect is place → windows → gate → review → matte (of the restored pick)
- [x] 4.11 Fixture tests `go test -run Windows ./tools/rigsheet`; benchmark 1 re-gated (all four candidates pass, design §8); sheet `art/contact/boss-rig-v2-windows-bench1.png` (`rigsheet v2winsheet`)
- [x] 4.12 Bench-2 9B picks landed (carrier1-thorn s2490001, carrier5-thorn s2490002; `art/sprites/sources/boss-rig-v2/`, recipe per hull): `rigsheet v2keyup` keys the x4 from its 512 raw (carrier1 IoU 0.937 → 0.984), collect place → windows → gate → matte (27 / 56 hero layers), sheet `art/contact/boss-rig-v2-heroes-9b.png`
- [x] 4.13 `v2manifest` draw order deterministic (equal-depth ties break on the id); `lib/game/boss_rig_parts.dart` regenerated, `parts_dart.lua --check` passes

## 5. Orchestration, sheets, ledger, bench (design §3, §6)
- [x] 5.1 `tools/rigkit/v2.lua`: render → lineart → finish → manifest → budget → sheet, timed per step
- [x] 5.2 Rig-only renders of carrier1-thorn and carrier5-thorn on G15 with breakaway layers (outputs in `~/.cache/tillandsias-project/boss-rig-v2/`)
- [x] 5.3 Contact sheets `art/contact/boss-rig-v2-carrier1-thorn.png`, `-carrier5-thorn.png`: tilt parallax + exploded layers
- [x] 5.4 Ledger `plan/render-runs/boss-rig-v2.md`: commands, timings, peak RSS, budget numbers
- [x] 5.5 Benchmark bundle `art/bench/boss-bundle-1/` on branch `work/boss-bench-1` (`rigsheet v2bench`)

## 6. Ollama VLM judge (work/ollama-judge; design: plan/asset-pipeline/consistency-techniques.md "VLM-as-judge")
- [x] 6.1 `tools/vlm_judge/judge.lua`: candidate vs the rig's clay reference through a local Ollama VLM (`qwen3-vl:8b`, JSON schema, temperature 0), plus reference-relative pixel checks (edge bleed, missing key); reject-only, `v2gate` stays authoritative
- [x] 6.2 Calibration on benchmark 1 (ledger "## Ollama judge (2026-12-01)")
- [x] 6.3 Judge the live-run candidates (`work/boss-live-1-cands`, bench 2, 9B): all four pass; picks agreed (ledger)
- [ ] 6.4 Feed `reject` into `finish.lua --review` and judge the A5000 Qwen candidates when they land (2026-12-02: both picks judged with `qwen2.5vl:7b`, pass; the judge also passed an under-painted reject, so a paint-coverage check comes first; ledger "A5000 run 1")
