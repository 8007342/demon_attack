# Boss ascent: research and plan (2026-11-30)

The operator's idea (lightly edited): "How much work would it take to have a boss ship that shape-shifts, so we start
with the boss fight, and as it transforms we keep following the ship and keep flying higher and higher, making the war
below smaller and smaller and the cloud layers below thicker and thicker, all to highlight the epic boss fight, which
is what this game is all about." They chose **research + prototype** for this round. This document is the research
and the plan; the OpenSpec change is `openspec/changes/boss-ascent/`. The prototype lives behind the /console Boss
Fight mode that the sibling change `boss-fight-console` is adding.

Line references are to `game` at 87d38a90.

## 0. Short answer

Most of the machinery already exists, and the climb can stay **presentation-only**:

- The fight already has a transformation (a 3.5 s breather with no hitbox) and 2–4 forms after it.
- The fight already climbs: a presentation "altitude" A (up to 1.6–1.75) transforms the whole background as one
  group, and its target already rises with the form.
- The soundtrack already has a `transform` section and per-form variants.

What is missing is the *size* of it (A stops at 1.75 and the ground never shrinks sideways), a cloud deck that
thickens below, a sky that changes with height, and a boss whose **shape** changes. The shape-shift is the costly
part, because the carrier art is baked per hull, one hull resident at a time.

**Recommendation:** an altitude ladder of stages, one per chapter and form. Each form change is a transformation
beat that swaps the hull for a larger hull of the **same art set**: the thorn line, carrier1-thorn → carrier2-thorn
→ carrier5-thorn, already baked, so the boss "grows" as it climbs. The swap is covered by the existing shed burst, a
cloud punch and a short crossfade. The background camera climbs to the stage's altitude, with the ground shrinking
uniformly toward a nadir point and a cloud deck closing in around it. Build it presentation-first in the console
mode, with no `model.dart` change. Add per-form transformation breathers to the model only after the prototype is
judged, behind a flag, and calibrate before the campaign uses them. True rigid-pose morphing of module layers waits on
`boss-rig-v2`.

## 1. How the carrier fight works now

### 1.1 The model (deterministic, `lib/game/model.dart`)
- **Chapters.** `CarrierChapter { hatches, transform, core }` (`lib/game/carrier_hatches.dart:56`). The `Carrier`
  holds `chapter` and `transformT` (`model.dart:470–480`). `_updateHatchChapters` (`model.dart:1185–1232`):
  - when every upper hatch is down: `chapter = transform`, launches closed, `bossShieldDown` and
    `bossTransform {stage: start}` queued (`:1198–1212`);
  - after `CarrierHatches.transformSeconds` (3.5 s, `carrier_hatches.dart:94`): `chapter = core`,
    `bossTransform {stage: end}`, `bossCoreExposed`, the timing hint (`:1213–1224`).
  - During the transform: no hitbox, no fire, the flock timer held (carrier-hatches design §A4,
    `openspec/changes/carrier-hatches/design.md:120–135`).
- **Forms.** `formCount = min(4, 2 + cycle)` (`model.dart:450`); `phase` is the form index from core damage
  (`model.dart:579–580`). Each form change emits `bossModuleLost` (form, slot, rank) and tears a module away
  (`model.dart:2028–2046`). There is no breather at a form change today.
- **Geometry.** The upper hatch rows differ per tour (`carrier_hatches.dart:118–124`), but the core door is one
  constant at hull-local (0, 25) for every tour (`carrier_hatches.dart:103–113`). The art conforms to these points
  (`carrier_hatches.dart:5–8`), and every assembly shares the carrier's simulation geometry
  (`lib/game/boss_grammar.dart:14–17`). So **a hull swap during the core chapter changes no hit geometry.**
- **Console launcher.** `consoleDecay` steps the decay every 2.5 s through the real hit path and skips the
  transformation (`model.dart:1116–1157`). `/console` boss runs are unranked (`model.dart:1743+`).

### 1.2 The presentation
- **`BossDirector`** (`lib/game/boss_director.dart`, 871 lines) reads the model and never writes it (`:76–78`).
  Phases: overflight → approach → close → takeoff → climb → collapse (`:14`).
- **Altitude.** A critically damped spring (ω 1.2) to a target (`:88–90`, `:367–393`). The target is already
  per form: `A* = 1 + (top − 1)·(0.65 + 0.35·phase/(forms − 1))` (`:372–376`), with `top` 1.6 (1.75 from tour 4,
  `:94`) or the carrier script's `maxAltitude`. Under reduced motion, a 1 s linear ramp (`:381–385`).
- **`ArenaCamera`** (`lib/game/arena_camera.dart`): the gameplay zoom about (180, 477), carrier band 0.70→0.62
  by tour (`:32–50`); the `backgroundMatrix` (`:214–242`) is an altitude stretch about the horizon
  `y₁ = 172 + A(y − 172)`, a follow skew, an x overscan, and `horizonDrop`.
- **Cues.** Take-off pitch, fog flow boost, seeded speed surges and cloud punches, `bossClimbPeak`
  (`boss_director.dart:583–671`). The transformation zooms the gameplay back in at 0.04/s (`:524–539`).

## 2. What the art supports

- **The live family is `art/families/alien-carriers.json`** (the Thornwake carriers), not `boss-hulls.json`, whose
  picks the operator rejected (R8; `art/families/boss-hulls.json:282` "kept as provenance only, do not pack";
  `boss_grammar.dart:19–21`).
- **Seven baked hulls**: carrier1-thorn, carrier1-lattice, carrier1-shroud, carrier2-thorn, carrier3-lattice,
  carrier4-shroud, carrier5-thorn (`boss_grammar.dart:291–295`). Each tour adds slots (9 → 24 instances) and a
  little extent (×1.00 → ×1.32) (`boss_grammar.dart:5–8`). **The thorn set has three sizes (tours 1, 2 and 5): a
  ready-made growth ladder in one painting style.**
- **One combination per hull, never mixed at runtime.** Each layer is cut against its neighbours' holdouts
  (`boss_grammar.dart:9–11`). So a module from hull A can't be dropped into hull B's place.
- **Runtime.** `BossPainter` composes module layers by stage into one texture per pass (`carrier_compose.dart`), cached
  by state and warped by one bend mesh (carrier-render-engine design, which rejected per-layer meshes because the
  layers drifted). **One hull is resident at a time** (`lib/game/boss_painter.dart:482–553`): its pages and data page,
  ≈ 14–16 MB resident (`plan/render-runs/carrier-v3.md:307–347`), against a 16 MB per-hull budget
  (`alien-carriers.json:7277`).
- **One stored view** (45°, 0) plus a belly view. Banking is a runtime bend (`carrier_bend.dart`).
- **Tools.** `tools/rigkit` (`rig.py`, `bake.py`, with `--poses 1` rigid per-slot keyposes carrying the same paint,
  `tools/rigkit/rigkit.py:873–888`), `tools/rigsheet` (finish, budget, sheets), `tools/boss_sheet pack` (pack v3,
  regenerates the hero section of `lib/game/boss_atlas.dart`).
- **`boss-rig-v2` has not started** (its worktree is clean at 87d38a90, and no ref or change exists). The brief says to
  assume it adds per-module breakaway layers, a denser view grid and growth past the dreadnought. §5.3 says what the
  shape-shift needs on top of it.

## 3. How the world below is drawn

- **One background group.** `paintArena` (`lib/game/scene.dart:439–667`) draws the background inside
  `canvas.transform(cam.backgroundMatrix)` (`:546–596`): sky, flyover terrain and sector atmosphere (`:568`), rain,
  wind and storm skies, then `groundForces.paintGround` (`:591`). **This is the one place where the world below is
  already transformed as a unit.** The gameplay group follows with `gameplayMatrix` (`:597–628`).
- **Ground.** `GroundCamera` (horizon 172, `yOf(z) = 172 + 348·174/z`) and `GroundPlacement` live in the model
  (`ground_war.dart:15–85`), and the ground war keeps simulating through the boss level (`model.dart:3702`).
  `GroundCamera.spriteAltitude` (`ground_war.dart:24`, read at `ground_painter.dart:154`) keeps sprites from being
  stretched; it is a static that presentation sets. Ground missiles and homing shots draw in the gameplay group
  (`paintAir`), **outside** the background transform, so a stronger ground transform must move their launch points
  with it.
- **Fog.** Eight const `FogSlot`s (`lib/game/atmosphere.dart:40–206`), drawn in screen space in the gameplay group
  with the zoom undone (`scene.dart:5114–5128`). The only climb hook is `flowBoost` (scroll speed). A ready-made
  "cloud below" painter exists: `cloudCover` with `paintCloudCover(below: true)` (`atmosphere.dart:365, 406–475`),
  today used by the campaign outro. The ground-atmosphere atlas has `lowCloud`, `midMistA/B`, `horizonFog`
  (`ground_atmosphere_atlas.dart:97–102`).
- **Sky.** A baked image per sector (`flyover_background.dart:245–306`), with no gradient. The widescreen margins
  (`lib/widgets/widescreen_backdrop.dart:80–150`) know nothing about altitude.
- **Transition-ascent's pitch** (`scene.dart:487–525`, `flow_director.dart:239`) is model-clocked by `model.flow` and
  exists only during a flow; the carrier take-off already re-implements it in presentation (`worldPitch`,
  `takeoffHorizon` → `horizonDrop`, `boss_director.dart:100–108, 555–559`).
- **Perspective.** Depth gameplay (`lib/game/perspective.dart`) must stay within ±10 % of flat
  (`test/perspective_difficulty_test.dart:182–221`). The horizon 172 is shared by the model, `Perspective` and the
  flyover. **A climb must stay a canvas transform, never a change of arena coordinates.**

### 3.1 What "climbing" takes
| Element | Today | Needed |
|---|---|---|
| Ground size | vertical stretch about the horizon only; x even enlarged by the overscan | a **uniform** shrink `s` about a nadir anchor, both axes, so the war gets smaller; `spriteAltitude` stays 1 |
| Ground position | `horizonDrop` 18 × climb (+36 at take-off) | the shrunken war sinks into a window of the cloud deck |
| Altitude range | A ≤ 1.6–1.75 | a ladder per stage, to about A 6 at the last form (prototype: two stages) |
| Cloud deck below | none during the fight (the fog slots are const) | a deck painter between the ground and the gameplay groups; coverage rising per stage, with gaps the war shows through; the fog slots' alpha scaled by the stage |
| Sky | baked sector image, stretched | a grade toward a high-altitude indigo, stars fading in |
| Widescreen margins | ignore altitude | take the same altitude and deck coverage |
| Boss and ship | the fight zoom 0.70→0.62 shrinks both | unchanged by the climb: the ascent acts on the background only |
| Arena coordinates | unchanged | unchanged (presentation only) |

## 4. Audio
- **MIDI-first**: `art/music/soundtrack/song-map.json` → `lua tools/score/score_gen.lua` →
  `web/audio/score/<song>/<section>.mid`, `score.json` and the generated `lib/game/song_map.dart` (CLAUDE.md §4).
  Carrier songs c1–c5 have arrival → approach → H1..Hn → `transform` (a 3-bar bridge) → `core` → collapse → victory
  (`song_map.dart:151–211`), composed by `tools/score/songs/carrier.lua`.
- `SongDirector.onGameEvent` (`lib/game/song_director.dart:247–306`) already requests `transform` on
  `bossTransform {stage: start}` and switches to the `v2` variant on `bossModuleLost`. `MusicDirector.targetTier`
  already rises with the form (`lib/game/music_director.dart:67–90`).
- **New ascent sections are not blocked**: a section is a song-map entry, a composer section in `carrier.lua` and a
  regeneration. Only rendered texture beds (choir, risers) and new instrument samples wait on tillandsias#1103.
- **Radio.** `bossPhase` lines exist ("It's changing form", `lib/comms/comms_bank.dart:517`). New altitude call-outs
  would be `"pending": "text"` lines until #1103.

## 5. Options

### 5.1 The climb
| Option | What | Cost | Trade-off |
|---|---|---|---|
| **C1. Background ladder (recommended)** | an `AscentStage` table drives `altitudeTarget`, a uniform ground shrink, the deck coverage and the sky grade; all in `BossDirector`/`ArenaCamera`/`scene.dart` | small | reuses the one background group and the reduced-motion paths; the simulation never sees it |
| C2. Gameplay zoom-out | shrink everything, boss and ship included | tiny | fights the readability floors (`ArenaCamera.creatureFloor`, `arena_camera.dart:61`) and makes the boss smaller, the opposite of "epic" |
| C3. Separate 3D-ish layer stack | multiple parallax planes with true perspective | large | the ground war is one painter in one projection; splitting it is a refactor of shared files |

### 5.2 The shape-shift
| Option | What | Art | Runtime | Trade-off |
|---|---|---|---|---|
| **S1. Hull growth swap (recommended first)** | at each transformation, swap to the next larger hull of the same set (thorn: 1 → 2 → 5), covered by the shed burst, a cloud punch, a flash and a 0.6 s crossfade of the two composites | none (all baked) | two hulls resident during a swap (≈ 30 MB, +4–7 MB composites) | reads as growth, not true morphing; only the thorn set has three sizes (lattice and shroud have two) |
| S2. Rigid-pose morph | per-module layers slide and rotate from form A's placement to form B's over the beat, re-composed every few frames | needs un-held-out per-module layers from one painting across forms (boss-rig-v2), authored per-slot transforms, keyposes via `rigkit --poses` | re-composition cost (≤ 15 composes per fight today) and layer drift | the real thing; weeks of art |
| S3. Dissolve morph | a noise-threshold dissolve between composites, with ember edges | none | a shader or two composites | cheap and readable, but a dissolve rather than a mechanical change |

### 5.3 What the shape-shift needs on top of `boss-rig-v2`
Assuming boss-rig-v2 delivers per-module breakaway layers, a denser view grid and assembly growth past the dreadnought:
1. **Layers with no holdout cuts**, under-painted all round, so a moving module shows no cut edges (today's under-paint
   is 12 units).
2. **One painting across the forms of a line** (one set, one projection), so the modules of form A and form B match.
3. **Per-slot morph tracks**: a placement, rotation and scale per slot for each form pair, including grow-in and
   retract for slots that appear or vanish. Authored as data in the family JSON, baked as keyposes for the hero view.
4. **A data page per form, or blended**: the bend's height field and the field's distance page are per hull.
5. **Memory**: stream the next form's pages before its beat (two forms resident ≈ 30 MB), or pack the forms of a line
   onto shared pages (35–60 % of today's pages are empty).

### 5.4 The model
| Option | What | Calibration |
|---|---|---|
| **M0. None (prototype)** | the one existing transformation is the one beat; later forms keep today's instant module tear | none: the gates can't move |
| **M1. Per-form breathers (full feature, behind a flag)** | each form change enters `CarrierChapter.transform` for `formTransformSeconds` (≈ 2.5 s: no hitbox, no fire, timers held), and queues `bossTransform {stage, form}` | the endurance gate (`test/boss_endurance_test.dart`, ±5 % pooled) measures combat seconds from fight-ready to the fall, so 1–3 breathers add 2.5–7.5 s per carrier. Re-baseline on purpose and record it in `plan/calibration-current.md` (CLAUDE.md §7), or exclude transform seconds from the measure. |
| M2. A hatch chapter per form | each morphed form re-arms the hatches of its own tour's rows | a new calibration of the whole fight; later |

## 6. Recommended approach
1. **C1 + S1 + M0 for the prototype**, in the console Boss Fight mode, behind an `ascent` option of that mode.
2. Judge it in the operator's review. Then the full feature: **M1** behind `Carrier.ascent` (on in the Boss Fight
   mode, off in the campaign), the ladder over every form, the deck and sky art, the music sections and the radio.
3. Adopt it in the campaign only after a calibration round (§7 gates), and only if the operator wants it there.
4. **S2** as its own change once boss-rig-v2 lands; S1 stays its fallback (reduced effects, LITE tier).

### 6.1 The ascent ladder (presentation; the numbers are ours)
Stage k is 0 in the hatch chapter and `1 + phase` from the core chapter on (so 1 + formCount stages).

| Stage | When | Altitude A | Ground scale s | Deck coverage | Sky grade |
|---|---|---|---|---|---|
| 0 | hatches | today's (≤ 1.6) | 1 | 0 | 0 |
| 1 | after the transformation | 2.4 | 0.62 | 0.45 | 0.3 |
| 2 | form 1 | 3.4 | 0.42 | 0.65 | 0.55 |
| 3 | form 2 | 4.6 | 0.30 | 0.8 | 0.75 |
| 4 | form 3 | 6.0 | 0.22 | 0.9 | 0.9 |

- `s = (A₀/A)^0.8` about the nadir anchor (180, 340), on both axes, composed before the existing stretch. The deck
  fills what the shrunken ground uncovers.
- The climb between stages runs during the transformation beat (prototype: the existing 3.5 s) on the existing
  spring, with the cloud punch at its start and a flow surge.
- Reduced motion: the existing 1 s ramp, no deck scroll; the crossfades stay. LITE: one deck layer without gaps.

## 7. Estimate
Agent-days (one agent-day ≈ one focused agent session, including gates and review sheets).

| Area | Prototype | Full feature (after the prototype) |
|---|---|---|
| Presentation | 2.5: `AscentStage` table, director wiring, uniform ground shrink, deck painter (reusing `paintCloudCover` and `lowCloud`), sky grade, second resident hull and crossfade | 3: every stage, widescreen margins, ground-missile alignment, fog-slot scaling, perf tiers, polish |
| Model | 0 | 2: M1 breathers behind a flag, events, the console decay through each beat; then the calibration round (1–1.5) |
| Art | 0 (baked thorn hulls) | 1.5: deck and high-sky art (a Go atlas tool like `tools/ground_atmosphere`), sky grades. S2 morphing: 4–6 more, after boss-rig-v2 |
| Audio | 0 (the existing `transform` section and v2 masks) | 1.5: an ascent section per stage in `carrier.lua` and the song map, director cases; 0.5: radio call-outs as pending text |
| Tests | 0.5: unit tests and a review strip | 1.5: determinism with ascent on and off, calibration notes, review clips |
| **Total** | **≈ 3 agent-days** | **≈ 11–12 agent-days** (+ 4–6 for S2) |

## 8. Risks
1. **Memory.** One hull is resident at a time by design (`boss_painter.dart:511`); a swap holds two (≈ 30 MB) plus
   composites. On a phone this can stall or evict. Mitigation: preload the next form during the core chapter's first
   seconds, evict the old one right after the crossfade, measure with the phone-performance governor.
2. **Readability.** A tiny ground and a dense deck must not hide shots or tells: everything that matters is in the
   gameplay group, which the ascent never touches. Ground missiles draw in the gameplay group but launch from ground
   units in the background: they must take the same transform or their origins drift (§3).
3. **Calibration.** M1 moves the endurance gate on purpose; it needs a deliberate re-baseline. The prototype (M0)
   changes nothing in the model, and a test asserts the event log is identical with the ascent on and off.
4. **The growth swap reads as a cut.** Only S2 is a true morph. The shed burst, flash and cloud punch must carry it;
   the operator judges it on the review clip.
5. **Set coverage.** Only thorn has three sizes. Lattice and shroud runs need a cross-set swap or S3 until more hulls
   are baked.
6. **Shared files.** `scene.dart` and `boss_director.dart` are busy; the prototype adds marked hooks only
   (`// --- boss-ascent`) and puts the logic in new files.
7. **Dependency.** The prototype needs `boss-fight-console`'s mode (not pushed yet; its worktree is clean at
   87d38a90).
8. **The music bridge is 3 bars at 190 BPM** (≈ 3.8 s), longer than a 2.5 s M1 beat: the per-form bridges need their
   own shorter sections.

## 9. Prototype scope (the /console Boss Fight mode)
- **One transformation**: the existing hatches → core transformation. At its start, the hull swaps from the tour's
  thorn hull to the next larger thorn hull under the shed burst, a flash and a 0.6 s crossfade.
- **The camera climbing**: stage 0 → stage 1 of §6.1 over the 3.5 s beat (A to 2.4), on the existing spring; the
  gameplay zoom untouched by the climb.
- **The ground shrinking**: the uniform shrink s to 0.62 about the nadir anchor, the war still simulating below.
- **The clouds thickening**: the deck from 0 to 0.45 coverage with gaps, the sky grade to 0.3.
- **Presentation-first**: no change to `model.dart` or its parts; the ascent is an option of the console mode, read by
  `BossDirector`.
- **Files**: new `lib/game/boss_ascent.dart` (the stage table and state, pure Dart) and `lib/game/ascent_deck.dart`
  (the deck painter); hooks in `lib/game/boss_director.dart`, `lib/game/arena_camera.dart`, `lib/game/scene.dart`,
  `lib/game/boss_painter.dart` (a second resident hull); the option in `lib/widgets/dev_console.dart` (after
  `boss-fight-console`); tests `test/boss_ascent_test.dart` and `test/boss_ascent_review_test.dart` (review-tagged,
  strips in `art/contact/boss-ascent-*.png`).

## 10. Prior art
The forge proxy reset every reference site tried for multi-form bosses (Wikipedia, StrategyWiki, the Cuphead wikis,
TV Tropes, Game Developer, parallelrealities.co.uk); nothing was routed around it. Only GitHub-hosted pages answered.

| Id | Claim | Source |
|---|---|---|
| BA1 | **Parallax as a scroll multiplier simulates distance**: below 1 is farther. So the shrinking war also pans less with the follow (its scroll scales with s). | [source: Godot Engine, "Parallax2D" class reference, https://raw.githubusercontent.com/godotengine/godot/master/doc/classes/Parallax2D.xml, read 2026-11-30] "Less than [code]1[/code] scrolls slower, making objects appear further" |
| BA2 | **Fog that grows faster than linearly with distance**: a clear view near the camera and a dense one far away. So the deck's coverage rises faster at the higher stages. | [source: three.js, "FogExp2" docs (r160), https://raw.githubusercontent.com/mrdoob/three.js/r160/docs/api/en/scenes/FogExp2.html, read 2026-11-30] "a faster than exponentially densening fog farther from the camera" |
| BA3 | **Phases ramp in density or speed, and every attack advertises itself**: the transformation is the telegraph of the next stage. | [source: Aviar, "Boss phases: readable, learnable, beatable" (2025-07-08), https://molbv.github.io/blog/2025-07-08-boss-phases.html, read 2026-11-30] "Every attack advertises itself. Patterns ramp in density or speed, not randomness." |
| BA4 | Cuphead's Hilda Berg switches between a blimp form and constellation forms in an aerial shooter fight. Context only. | [source: Cuphead Wiki, "Hilda Berg", https://cuphead.wiki.gg/wiki/Hilda_Berg, unread: snippet only] |
| BA5 | High-altitude battles above the clouds are a recurring staging (Axelay's above-the-clouds mini boss among them). Context only. | [source: Tropedia, "High Altitude Battle", https://tropedia.fandom.com/wiki/High_Altitude_Battle, unread: snippet only] |
| BA6 | Star Fox 64's carrier summons its core when every hatch is destroyed: the existing chapter precedent. | carrier-hatches H1, `plan/carrier-hatches-research.md:51` (read 2026-11-16) |

The ladder numbers, the growth swap and the nadir anchor are ours: `[UNSOURCED: plan/provenance-audit.md#BA-1]`,
`[UNSOURCED: plan/provenance-audit.md#BA-2]`, `[UNSOURCED: plan/provenance-audit.md#BA-3]`.
