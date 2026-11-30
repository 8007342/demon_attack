# Design: boss-rig-v2

## 0. Scope and the retarget
- **Family:** the Thornwake carriers, `art/families/alien-carriers.json` (R8), built by `tools/rigkit` and finished by
  `tools/rigsheet`. Demo hulls: `carrier1-thorn` (tour 1, 13 instances) and `carrier5-thorn` (tour 5, 32 instances).
- **Retarget (2026-11-30).** The first brief named `boss-hulls.json` and `tools/boss_rig`; that gargoyle-face
  direction is superseded (R8, "do not pack"). The boss_rig edits were reverted. What transferred into rigkit:
  the per-layer cropped render (border + crop), the one-render normal+depth pass, the fracture rules and the
  three-angle tilt basis. A first frigate test on boss_rig (35 renders in 3.1 s, 812 MB) proved the approach.
- **Not here:** `lib/`, shipped atlases and packs. The runtime that crossfades tilt views and the debris consumer
  belong to later changes (`boss-fight-console` owns the debris consumer; this change owns the format).

Pipeline (one hull, `lua tools/rigkit/v2.lua FAMILY HULL`):

```
family JSON ─ rigkit.load_family (+ growth hulls)
  └ layers.py (bpy, Blender CPU, forge-guard)   comp_clay / comp_mat / comp_nd per view, L_<part>_nd / _mat per part
      └ rigsheet v2lineart                        comp_lineart, L_<part>_lineart
          └ finish.lua (rig-only | comfy-gpu | lemonade)   fin_comp, fin_L_<part>  (hard-matted)
              └ rigsheet v2manifest               parts.json (demon-attack.boss-parts/v1)
                  └ v2budget, v2sheet, v2bench
```

## 1. Breakaway part layers and the parts manifest

### 1.1 Fracture groups (family `breakaway`)
Every instance yields up to three groups, in this order of precedence per prim:
1. `<inst>.armour`: prims whose material is in `armour_tags` (`plate`, `shard`, `scale`: what S2 sheds today).
2. `<inst>.spikes`: thin prims: type in `thin_types` (`horn`, `web`, `shard`), or an `array` whose child is one, minus
   `not_thin[slot]` (structural horns such as the carapace prongs, the wing arm, the gun thorns of the prow).
3. `<inst>`: the body (everything else). A module made only of thin prims (spines, crown) is its own body, thin.
Runtime slots (`gate`, `hatch`) are drawn by the hatch and gate painters; they get layers with release `runtime`
and are never shed. `rig.py --check` fails if a prim of any hull belongs to no group or to two.

### 1.2 Release stages
Vocabulary (shared with `boss-fight-console`): `shield`, `hatch:1`–`hatch:4`, `armour:1`–`armour:3`, `collapse`.
- Core slots (`carapace`, `prow`): `collapse`, `seq` 99 (last).
- Armour: by mount (`dorsal` armour:1; `lateral`, `bow` armour:2; `ventral`, `stern` armour:3).
- Bodies: by detach rank (`body_by_detach`: spines 1 → armour:2, blister 2 → armour:1, wing 3 → collapse, …).
- Spikes: one stage before their body, but not before armour:1 unless the body goes earlier.
- Hatch tiers, per **component**: in a `hatch_slots` slot, a component whose hero-view root lies within
  `hatch_reach` (90 units) of an upper hatch row (`hatch_rows` = `CarrierHatches._rows`, checked against the Dart
  source by `rig.py --check`) goes with that tier. A layer's own release is its last component's.
- A hull with fewer hatch tiers than n releases `hatch:n` parts at its last tier.
- `shield` releases nothing today; it is in the vocabulary so the consumer has the whole sequence.
- `seq` orders releases inside a stage (lower first; the detach rank).
Measured on carrier5-thorn (G15): components per release, all views: armour:1 356, armour:2 2 502, armour:3 496,
collapse 505, hatch:1 48, hatch:2 48 (the spine rows near the upper tiers), runtime 38.

### 1.3 Geometry of a part
- **pivot**: the vertex centroid (a centre of mass for the tumble).
- **root**: where it tears: a horn's first ring centre; else the mount-facing tenth of its vertices (dorsal:
  lowest, ventral: highest, otherwise nearest the centreline); armour and core parts: the centroid.
- **components**: inside a thin group every mesh island (one array element) is a component with its root, unit
  axis (root → farthest vertex), length in arena units, size class (`s` ≤ 20, `m` ≤ 60, else `l`: exactly
  `BreakupSize` in `lib/game/carrier_breakup.dart`), release and its rect inside the layer. Non-thin groups list
  one component per prim.

### 1.4 `parts.json` (schema `demon-attack.boss-parts/v1`)
Written by `rigsheet v2manifest` to `OUT/<hull>/v2/parts.json`. Units: arena units, x right, y down, from the
carrier centre, in the view named. Layer pixels are at the layer's stored density `texel` (px per arena unit).

```json
{
 "schema": "demon-attack.boss-parts/v1", "family": "art/families/alien-carriers.json",
 "hull": "carrier1-thorn", "title": "...", "tour": 1, "backend": "rig-only",
 "stages": ["shield", "hatch:1", "hatch:2", "hatch:3", "hatch:4", "armour:1", "armour:2", "armour:3", "collapse"],
 "hero": "p45_h+000_b+000",
 "mirror": "x-mirror: view (p,-h,-b) = flip of (p,h,b); part id suffix L <-> R",
 "parts": [
  {"id": "wingR.spikes", "inst": "wingR", "slot": "wing", "set": "scythe", "kind": "spikes",
   "release": "armour:3", "seq": 3, "thin": true, "pivot3": [465.3, 22.2, -5.6], "root3": [439.9, 29.5, -7.7]},
  {"id": "wingL.spikes", "...": "...", "mirror_of": "wingR.spikes"}
 ],
 "views": [
  {"tag": "p45_h+000_b+000", "pitch": 45, "heading": 0, "bank": 0, "stores": "all",
   "layers": [
    {"id": "wingR.spikes", "file": "p45_h+000_b+000/fin_L_wingR.spikes.png", "texel": 1.2, "size": [70, 348],
     "dxy": [381.67, -149.67], "pivot": [465.3, -11.7], "root": [439.9, -15.4], "order": 4,
     "pack": "components", "bytes": 10148,
     "components": [{"root": [385.1, -137.3], "axis": [0.986, -0.170], "length": 45.7, "size": "m",
                     "release": "armour:3", "rect_px": [1, 1, 58, 19]}]}]}],
 "resident": {"bytes": 9490644, "mb": 9.05}
}
```
Field rules:
- `kind`: `body`, `armour`, `spikes`, `runtime`. `thin`: stored in every view (else hero only).
- `file`: the finished RGBA at render density; the packer downsamples it to `texel` (`size` is the stored size).
- `dxy`: the layer's top-left in arena units; draw at `dxy`, size `size / texel`, in ascending `order`.
- `order`: back to front, from per-pixel depth of every overlapping pair (the nearer on most shared texels draws
  later), topologically sorted; cycles break at the farthest. Holes do not open when a part leaves, because every
  layer is rendered un-occluded.
- `pack`: `components` for a thin layer whose components' rects are smaller than its bbox (rows of spikes are mostly
  air; the atlas stores each component), else `layer`.
- `bytes`: stored RGBA with a 2 px pad; 0 for runtime layers and for the L of a mirrored pair at a view with h = 0
  and b = 0 (drawn as the flipped R).
- Views not listed are mirrors: (p, −h, −b) draws (p, h, b) flipped about x = 0 with L/R swapped.
- The consumer at release: cut the component (`rect_px`) or the layer, start the closed form at `root` with axis and
  `size` (carrier_breakup.dart), stop drawing it in the hull.
A raw, render-density companion (`parts.raw.json`, schema `demon-attack.boss-parts-raw/v1`) keeps the camera
basis, the anchor gate per view and the render-pixel rects.

## 2. The tilt grid and its budget

### 2.1 Basis
Three independent angles (`rigkit.view_basis3`): pitch (camera elevation), heading (turn about world up; + turns
the prow to screen right), bank (roll about the ship's long axis; + = right side down, into a right turn). They
span the carrier-v3 runtime bend (heading lean ≤ 3°, bank ≤ 2.5°, pitch ≤ 2°). The v1 swerve (a banked turn about
the hero screen-up axis, ±12°) is retired by carrier-v3 as "way too much". Mirror: (p, −h, −b) = x-flip of
(p, h, b), so a grid stores h > 0, and h = 0 with b ≥ 0.

### 2.2 What is stored where
The hero view (45, 0, 0) stores every part. The other views store only thin parts: their parallax is what the mesh
bend cannot fake. The body bends at runtime with the windows pinned, so `rig.py --check` fails a tilt view only
when a **thin** layer covers a functional window, and reports the projected drift (10.9 units carrier1-thorn,
28.2 carrier5-thorn at heading 3°) for the bend's tuning.

### 2.3 Measured budget (rig-only finish, `rigsheet v2budget`, MB RGBA resident)
First pass, G24 rendered, tilt layers at full texel class:

| grid | stored views | carrier1-thorn | carrier5-thorn |
|---|---|---|---|
| G24 p 43/45/47 × h 0/±1.5/±3 × b 0/±2.5 | 24 | 21.58 (10.49 at ×0.5) | 35.26 (15.67 at ×0.5) |
| G15 p 43/45/47 × h 0/±3 × b 0/±2.5 | 15 | 15.74 (9.03 at ×0.5) | 24.99 (13.10 at ×0.5) |
| G8 p 45 × h 0/±1.5/±3 × b 0/±2.5 | 8 | 11.34 | 17.13 (11.14 at ×0.5) |
| G1 hero only (carrier-v3 today) | 1 | 6.80 | 9.14 |

(Before component packing the thin layers' bounding boxes cost 3× more: G24 77.8 MB on carrier1-thorn.)

**Decision: G15 with the tilt layers at half density** (`views_v2.tilt_density` 0.5): pitch steps reach the
vertical spikes, heading and bank the lateral ones, and both demo hulls fit with room: measured on the G15
re-render 9.05 MB (carrier1-thorn) and 13.51 MB (carrier5-thorn), of which the hero layers are 6.75 and 9.14.
A finer heading step (G24) fits only at half density and leaves 0.3 MB of headroom on carrier5; the runtime
crossfades the two nearest stored views per axis instead. Per-hull streaming is not needed: only one carrier is
resident at a time (the existing rule), and growth hulls keep the base envelope, so their bytes stay bounded.

## 3. Render (`tools/rigkit/layers.py`)
- Blender CPU, one hull per process, under `forge-guard run --need-mb 2500 --threads 8`.
- Passes per stored view: `comp_clay` (Workbench, studio + cavity, AA 8), `comp_mat` (Workbench flat, no AA: R
  material code `(index+1)*20`, G part index + 1), `comp_nd` (Cycles, 1 sample, 16 bit: R, G camera-space normal x, y,
  B depth, 1 = near). Each part alone: `L_<id>_nd`, `L_<id>_mat`, cropped with the render border (4 px margin).
- `render.dither_intensity = 0`: Blender dithers 8- and 16-bit output by default, which put ±1 noise into every flat
  id and depth (found here: 209 colours in a mat pass that has 38, and a lineart made of speckle). The rigkit v1 id
  passes (`rigkit.setup_scene`) still dither; their decoders should be checked.
- Density: render ppu = core texel × `views_v2.render_scale` (1.5) = 3 px per unit; frame = the envelope.
  `render_scale` 2 measured 1 805 MB peak RSS on carrier1-thorn's hero alone (2 GB per-process budget), so 1.5.
- Measured (G15, 8 threads, dither off): carrier1-thorn 351 renders in 65 s, peak RSS 1 437 MB; carrier5-thorn 661
  renders in 114 s, peak 1 678 MB. The Go chain: lineart 11–16 s, rig-only finish 15–26 s, manifest 1–3 s, sheet
  2–3 s. Whole `v2.lua` per hull: ≈ 1.6 min (carrier1-thorn), ≈ 2.7 min (carrier5-thorn).

## 4. Composable growth (family `growth`)
- Tour t > 5 = carrier5-thorn + the first (t − 5) `fills` (slot, suffix, offset; a mirrored slot adds an L/R pair)
  and their `sets` swaps; extent += 0.03 per tour, capped at 1.38; envelope, visible rect and texel classes of the
  base. Generated: tour6 (34 instances, emitter aft pair), tour7 (36, blister stern pair, spines → crown set),
  tour8 (38, barrier aft pair, palisade set). Titles "Thornwake Sixth Hive-Crown" … (originality-checked).
- `rig.py --check` validates them like authored hulls: instance count vs the rule, caps (40 instances, extent),
  unique suffixes, centreline rule for unmirrored fills, set names, mirror symmetry, anchor gate and windows
  unobstructed, breakaway coverage and the tilt windows. The check found two real faults while tuning: a barrier
  fill at offset (0, 150, 0) covers the sac gates in 25 tilt views (moved to (−80, 200, 0)); and extent ≥ 1.40
  lets the carapace strakes cover the dorsal gates (cap 1.38; task 3.3 makes the clear zones scale).

## 5. The finish stage

### 5.1 Interface (`tools/rigkit/finish.lua`)
In, per view: `comp_clay`, `comp_nd`, `comp_mat`, `comp_lineart` and the per-part `L_*`; the prompt
(`prompts.hero` + `prompts.hero_set_<set>`), `prompts.negative_v3`, a seed (default 2490001) and the material ramps
(`finish.ramp_of` → `palettes.ramps`). Out: `fin_comp.png` and `fin_L_<id>.png` per stored part, RGBA at render
density, alpha = the part's own mat alpha. Every backend first runs rig-only (the under-paint and the tilt views).

### 5.2 Backends
- **rig-only** (runs today, CPU, deterministic): normal · light, depth and rim → a 5×5 smoothed value inside each
  material → a two-band lerp along the material's ramp; lineart darkened toward the ink; glow materials lifted.
- **comfy-gpu**: writes `jobs/comfy-<view>.json` (workflow `finish.comfy.workflow`, the 1024² clay, prompt, seed);
  the agent queues it with `studio.run_workflow` (Lua cannot call MCP), then `finish.lua --collect RAW...`.
- **lemonade** (pending): `rigsheet lemonade edit` with `image[]` = clay, depth, lineart from the 1024² bundle,
  `n` 4, model and base URL from the family (`finish.lemonade`; `LEMONADE_BASE_URL` overrides), then collect.
- **auto**: `finish.auto_order`: lemonade if `rigsheet lemonade probe` answers within 3 s; comfy-gpu if the caller
  passes `--studio-up` (after `studio.status`); else rig-only.

### 5.3 Collect: silhouette fidelity belongs to the pipeline
Lemonade has no ControlNet: the references guide only semantically. So for every candidate:
1. `v2place`: the square image back into the render frame (inverse of the bundle's letterbox).
2. `v2windows` (§8): the hard matte, then the functional windows restored from the rig.
3. `v2gate --windows`: IoU of the candidate's own silhouette (non-key pixels on the #00FF00 key) against the mat
   alpha ≥ 0.95, and, on the restored image, the core and bay windows (centroid of the darkest quartile in a
   14-unit window vs the rig's dark texels) within 3 px. Fail → discarded.
4. `--review` (optional): the NPU vision model picks among the passing restored candidates (`POST /chat/completions`,
   image_url data URIs, JSON `{pick, reason}`); pick and reason are appended to the ledger.
5. `v2matte` (of the restored view), the projection bake with the id mask as the hard matte: each part takes the finished pixel where it is
   visible in the composite, and the rig-only under-paint where it is occluded, so a released part never shows a
   hole. The result's alpha is always the rig's.
Verified on carrier1-thorn with a stand-in candidate (the 1024² clay, letterboxed): IoU 0.996 and windows within
1.2–2.5 px after the 1024² round trip, 27 parts matted, the pick logged. A rig-only finish gates at IoU 1.0 / 0 px.
Tilt views keep the rig-only layers until the finished hero is projected onto the mesh (task 4.6).

## 6. What the pipeline needs from the inference host (for the lead's negotiation)
Contract draft 2490-dalc, Tillandsias #1775 / #1784. The client (`tools/rigsheet/lemonade.go`) is written against
it and fixture-tested (`go test -run Lemonade ./tools/rigsheet`); it has not called the endpoint.

| job | endpoint | per call | per hull | needed |
|---|---|---|---|---|
| hero repaint | `POST /images/edits` (multipart) | `image[]` = clay (1024², key green), depth (1024², 8-bit grey), lineart (1024², black on white); `size` 1024x1024, `n` 4, `steps` 8, `cfg_scale` 1, `seed`, prompt ≈ 1 100 chars, negative ≈ 450 chars | 1 job (+ ≤ 2 rerolls) per hull or set combination: 7 authored + growth hulls | `b64_json` output; a seed that reproduces; the model hash in `/models` for provenance |
| upscale | `POST /images/upscale` | the picked 1024² hero, ×4 (RealESRGAN-x4plus or Remacri-4x) | 1 | the hero frame is 2640 × 2176 px at render density and the core atlas texel needs ≈ 1 760 px across, so 1024² must be upscaled |
| review | `POST /chat/completions` | 4 candidates as PNG data URIs (≈ 0.5–1.5 MB each at 1024²; 512² is enough), `response_format` json_object | 1 per hero job | `{pick, reason}` honoured; a 9B fallback model |
| probe | `GET /models` | — | 1 per run | answers in < 3 s when up |

Timing targets (ours, not measured on the host; the host benchmark from `art/bench/boss-bundle-1/` measures them):
a 4-candidate hero job within about 6 minutes (≈ 90 s per 1024² image at 8 steps) keeps a full set of hulls within
an hour; the upscale within a minute; a review within a minute. The B1 runs on the other host's large GPU took
34–68 s per 2–4-image Qwen edit job (`plan/render-runs/boss-hero-assets.md`), the reference for quality.
Also asked: `negative_prompt` support (we send it when set), `mask` support (we can send the mat alpha), and how the
relay reports a busy device (we treat any non-2xx as a failed candidate and fall back).
**Provenance flag:** `local-image-asset-pipeline` requires local-only inference. A "fleet GPU pool" behind the same
URL must stay on the operator's own machines, or that requirement needs the operator's decision first.

Benchmark bundle 1 (`work/boss-bench-1`, `art/bench/boss-bundle-1/`, 1.9 MB): carrier1-thorn hero and
(45, +3, +2.5), carrier5-thorn hero; clay, depth, lineart and id at 1024² per view, `bundle.json` per hull (prompt,
negative, seed 2490001, palette ramps, anchors in bundle px, gate thresholds, lemonade fields) and an index.

## 7. Risks and open items
- The rig-only shade is a deterministic placeholder, not the finished look; the R8 look still needs a generative pass.
- The lineart marks every armour scale; the edit model may read that density as texture (a coarser crease threshold is one knob).
- Draw order from pairwise depth is exact for the hero but not for interpenetrating parts (cycles break at the
  farthest); compose vs composite diff is not yet gated.
- Growth extent is capped at 1.38 until the dorsal clear zones scale (task 3.3).
- Hatch tiers 3–4 release nothing on the demo hulls: no hatch-slot component reaches their rows.
- The restored windows (§8) are the rig's geometry; where a candidate paints a different mouth (carrier5-thorn
  s2490001 paints it taller), its extra dark surface stays beside the rig's mouth.

## 8. Functional windows restored from the rig (operator decision, 2026-11-30)

Benchmark 1 (§6; `plan/render-runs/boss-rig-v2.md`) ran Flux-2-Klein-4B at 512², ×5.5 to the frame. All four hero
candidates passed IoU (0.951–0.985) and all failed the window anchors (1.6–9.6 frame px): ±3 frame px is ±0.5 px at
512², unreachable. The operator chose to restore the functional windows from the rig after the matte, instead of
scaling the tolerance. The core maw and the bay mouths are gameplay targets (shots aim at them, the bays launch from
them), so the rig owns their pixels and positions, and the anchor check holds by construction.

**Step.** `rigsheet v2windows OUT HULL VIEW PLACED.png RESTORED.png [KEY]` (`tools/rigsheet/v2windows.go`), run by
`finish.lua` collect between `v2place` and `v2gate`. Parameters in the family, `finish.windows` (frame px):
1. *Hard matte*: alpha = the composite mat alpha. Mat texels the model left on the key take the rig-only under-paint
   (no key green reaches a layer); within `despill_px` (8) of the silhouette edge the key's dominant channel is held to
   the larger of the other two (the ×5.5 upscale blends the key into the edge).
2. *Mouth*: for each anchor the gate checks (`core`, `bay*`), the dark-code texels (`material_codes.dark`) in the
   gate's own window (half side 14 units), flood-filled through dark texels out to twice that reach; enclosed texels
   are added (the bay pads inside a mouth).
3. *Weight*: 1 out to `rim_px` (4) from the mouth, the rim belonging to the rig too, then a smoothstep to 0 over
   `feather_px` (8): the generated surface blends into rig-exact rims.
4. *Colour match*: per connected restored region, the rig pixels are moved to the candidate's mean and standard
   deviation per channel, measured on the ring (`rim_px`, `rim_px + feather_px + ring_px`] (`ring_px` 12) against the
   rig's on the same texels; the gain is clamped to `gain` [0.5, 1.6]. An affine map with a positive gain keeps the
   mouth the darkest thing in its window, so the gate finds it where the rig put it.
5. The rig pixels are the rig-only finish (`v2shade`'s cel ramp) shaded in memory, never `fin_comp.png`, which collect
   overwrites with the pick.

**Why a step of its own, not a flag on `v2matte`.** `v2matte` projects one picked composite onto the part layers. The
restore must happen before the gate and the review, on every candidate, on the composite; and the gate needs both the
model's own silhouette (for IoU, which must stay an honest measure of the model) and the restored image (for the
anchors). So: `v2windows` writes the restored composite, `v2gate --windows R.png` reads IoU on the placed candidate
and the anchors on R, and `v2matte` then cuts the restored pick into layers unchanged.

**Measured** (hero view p45_h+000_b+000, `work/boss-bench-1-results` 828e00b5; frame px; gate 3):

| Candidate | IoU | bayL / bayR / core before | after |
|---|---|---|---|
| carrier1-thorn s2490001 | 0.951 | 1.62 / 3.51 / 5.01 | 0.13 / 0.52 / 0.00 |
| carrier1-thorn s2490002 | 0.976 | 5.43 / 5.06 / 1.91 | 0.19 / 0.21 / 0.00 |
| carrier5-thorn s2490001 | 0.985 | 7.94 / 9.63 / 3.59 | 0.75 / 1.20 / 0.00 |
| carrier5-thorn s2490002 | 0.979 | 4.37 / 8.24 / 7.74 | 0.00 / 0.00 / 0.00 |

All four now pass. The restored region is one connected region per prow (the mouth slab joins core and both bays),
38 503 texels. Review sheet: `art/contact/boss-rig-v2-windows-bench1.png` (`rigsheet v2winsheet`). Fixture tests:
`go test -run Windows ./tools/rigsheet` (a shifted mouth fails the gate before and passes after; the pad, the key hole,
the colour match, the feather and the despill band).

**Licences.** The operator approved the licences for Flux-2-Klein-4B output in shipped art except the 4B **text
encoder**, which stays unresolved until Lemonade loads BFL's own `text_encoder/` files (`plan/licences-round-3.md`,
"Operator decisions", 2026-11-30). Until that is settled, no Flux-2-Klein-4B output ships: the benchmark candidates
and their restored views stay in the cache and on `work/boss-bench-1-results`; nothing generated goes to `assets/`.
