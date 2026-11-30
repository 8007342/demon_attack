# Design: boss ascent

Research, file references and options: `plan/boss-ascent-research.md`. Our numbers are marked
`[UNSOURCED: plan/provenance-audit.md#BA-n]`.

## 1. Stages
Stage `k` is a pure function of the model's carrier, read by presentation only:
- `k = 0` while `chapter == hatches`;
- `k = 1 + phase` from the transformation on (during the transformation it is already 1: the climb happens in it).

So a fight has `1 + formCount` stages (3 on tour 1, up to 5 from tour 3). The prototype uses stages 0 and 1 only.

`lib/game/boss_ascent.dart` (pure Dart, no `dart:ui`) holds the `AscentStage` table and an `AscentState` with the
eased values the scene reads (altitude target, ground scale, deck coverage, sky grade, swap progress).

## 2. The ladder `[UNSOURCED: plan/provenance-audit.md#BA-1]`
| Stage | Altitude A | Ground scale s | Deck coverage | Sky grade |
|---|---|---|---|---|
| 0 | today's target (≤ 1.6) | 1 | 0 | 0 |
| 1 | 2.4 | 0.62 | 0.45 | 0.3 |
| 2 | 3.4 | 0.42 | 0.65 | 0.55 |
| 3 | 4.6 | 0.30 | 0.8 | 0.75 |
| 4 | 6.0 | 0.22 | 0.9 | 0.9 |

- With the ascent on, `BossDirector.altitudeTarget` takes the stage's A instead of the per-form formula
  (`boss_director.dart:372–376`); the spring and the reduced-motion ramp are unchanged, and the ramp's rate is scaled
  so a stage change still completes in about 1 s.
- `s = (A₀/A)^0.8`, with A₀ the stage-0 altitude. Coverage rises faster than linearly at the top, like exponential
  fog (research BA2).

## 3. The background camera
`ArenaCamera.backgroundMatrix` gains a uniform scale `s` about the nadir anchor (180, 340), composed **after** the
existing altitude stretch and follow and before `horizonDrop`. The follow's pan is scaled by `s` too, so the far war
pans less (research BA1). `GroundCamera.spriteAltitude` stays 1 (the shrink is uniform). The gameplay matrix is
untouched by the ascent: the boss and the ship keep their size; only the hull swap's own envelope may ease the
carrier band's floor (`CarrierCamera.minZoomFor` of the new hull's tour).

Ground missiles and homing shots draw in the gameplay group but launch from ground units: their drawn origin takes
the background transform's point (`ArenaCamera.backgroundPoint`) while it is below the deck, so they rise out of the
shrunken war (full feature; the prototype hides them under the deck at stage ≥ 1).

## 4. The cloud deck and the sky
`lib/game/ascent_deck.dart` paints, in the background group after `paintGround` and before the gameplay group:
- the margin the shrink uncovers, filled with the deck's base colour;
- two billow layers (the `paintCloudCover(below: true)` tiles and the ground-atmosphere `lowCloud` / `midMist`
  sprites), with alpha from the coverage, scrolled by `flowBoost`;
- a gap mask (seeded presentation noise, `seed ^ 0xA5C3`) so the war shows through, closing as coverage rises.

The sky grade is a vertical gradient over the sector sky, from transparent to indigo with faint stars, at the grade's
alpha. The air fog slots' alpha is scaled by `1 − 0.5·coverage` above the horizon so the deck, not the haze, reads.
Full feature: the widescreen margins take the same altitude, coverage and grade.

## 5. The transformation as growth `[UNSOURCED: plan/provenance-audit.md#BA-2]`
- **The form ladder.** A per-set table of hull keys by size: thorn `carrier1-thorn → carrier2-thorn →
  carrier5-thorn`; lattice `carrier1-lattice → carrier3-lattice`; shroud `carrier1-shroud → carrier4-shroud`. A run
  starts at its tour's hull and steps up one entry per transformation, staying at the top once there.
- **Geometry.** The swap happens only at the transformation and in the core chapter, whose only target, the core door,
  is one constant for every tour (`carrier_hatches.dart:103–113`), and every assembly shares the simulation geometry
  (`boss_grammar.dart:14–17`). The hit geometry doesn't change.
- **Residency.** `BossPainter` gets a second slot: the next form's pages and data page are loaded when the fight
  becomes ready (prototype) or when the core chapter starts (full feature), and the old hull is evicted right after
  the crossfade. Two hulls ≈ 30 MB for the swap's duration.
- **The beat** (inside the transformation): t 0 the shed burst and a cloud punch; t 0.9 a flash at the hull's centre;
  t 0.9–1.5 the two composites crossfade, the new one scaling from the old extent to its own; the bend's height field
  swaps at the crossfade's midpoint.
- **Reduced effects.** No flash; the crossfade stays (1 s).

## 6. The model (full feature only) `[UNSOURCED: plan/provenance-audit.md#BA-3]`
- `Carrier.ascent` (false by default; set by the Boss Fight mode's ascent option). With it, every form change enters
  `CarrierChapter.transform` for `formTransformSeconds = 2.5` (no hitbox, no fire, timers held) and queues
  `bossTransform {stage: start|end, form}`. Without it, nothing changes.
- The console decay waits out each beat, as it does today for the first.
- Calibration: the endurance gate measures combat seconds from fight-ready to the fall, so the breathers move it on
  purpose. Re-measure, record before and after in `plan/calibration-current.md` with the commit, before the campaign
  sets the flag.

## 7. Audio
- Prototype: none. The existing `transform` section and the v2 masks follow the one transformation.
- Full feature: an `ascent<k>` loop per stage in each carrier song (a section in `carrier.lua`, entries in
  `song-map.json`, then `lua tools/score/score_gen.lua`), a 2-bar per-form bridge (the 3-bar `transform` is longer than
  a 2.5 s beat), and `SongDirector` cases on `bossTransform {form}`. Texture beds wait on tillandsias#1103.
- Radio: altitude call-outs ("Passing the cloud deck!", "Keep climbing, stay on it!") as `"pending": "text"` lines.

## 8. Performance
- FULL: two billow layers and the gap mask. LEAN: two layers, a static mask. LITE: one layer, no mask, no stars.
- The deck adds at most 4 draw calls and 1 saveLayer to the fight's frame (the phone-performance baseline is 636 draw
  calls and 11 saveLayers).
- `calmLook`: no deck scroll, no flash, altitude by the 1 s ramp.

## 9. Determinism
The ascent reads the model and never writes it. A test runs one seeded console Boss Fight with the ascent on and off
and asserts identical event logs and model state. The calibration gates are untouched by the prototype.

## 10. The prototype as built (2026-11-30)
What the code showed, and where the prototype departs from §1–§9:
- **The shrink's anchor.** A uniform scale about the fixed nadir (180, 340) after the altitude stretch puts the war
  off the bottom of the arena at A 2.4 (the stretch alone takes row 300 to 479). `ArenaCamera` instead scales about
  the war's anchor row (`warRow` 300, as the altitude stretches it) and pulls that anchor to the nadir with the
  climb (`nadirPull`). With s 1 and pull 0 the matrix is today's; the follow's pan is scaled by s as planned.
- **The ladder is interpolated by altitude.** `AscentState` runs its own spring (or the 1 s reduced ramp) from the
  director's altitude at the stage change to the stage's A, and reads s, coverage and grade from the table between
  the rungs. The table's s values are used as written (s = (A₀/A)^0.8 does not give 0.62 at stage 1).
- **The director keeps its own altitude.** Zoom, cues, follow and horizon drop read the director's unchanged
  altitude; only the background camera (and the ground sprites' altitude) take the ascent's. The gameplay zoom is
  identical with the ascent on and off (tested).
- **The cloud punch and surge at the transformation's start are visual only:** no `bossCloudPunch` or
  `bossSpeedSurge` is queued, so the event log is the same with the ascent on and off (tested). The punch exposed a
  bug in `CarrierPresentation.paintCues` (a three-colour gradient without stops threw in paint, losing that frame);
  fixed.
- **Residency.** The next hull lives in a second `BossPainter` (`AscentLayer.next`), loaded when the fight becomes
  ready; at the swap point (transformation 0.9 s) the scene's painter adopts its art (`BossPainter.adopt`) and
  evicts the old hull's assets at once. The crossfade draws clones of the old composites, unbent, over the new hull
  (the new hull grows from the old extent while the ghost fades), and the flash is a short white-out over the arena
  plus a hot core. A grown hull keeps its key through `BossPainter.hullOverride` and is assembled by its own tour's
  grammar.
- **Ground missiles** draw nothing under the deck: below 40 % of their flight at stage 1 their body and smoke are
  hidden; the target marker (from 25 %) still warns.
- **The deck's cost** is more than §8 planned: FULL 11 draw calls and 1 saveLayer (opaque margins and a blurred
  feather, sky, stars, two billow layers, four holes, the horizon fade); LITE 5 and 1. The full feature should bake
  the holes into one mask.
- **Not done in the prototype:** the hull drawn in the headroom band above a tall phone's arena does not grow over
  the crossfade; the widescreen margins and the air fog slots ignore the climb (task 2.3).
