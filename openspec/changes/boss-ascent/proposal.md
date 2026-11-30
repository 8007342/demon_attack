# Proposal: boss ascent (a shape-shifting carrier, a climbing camera)

## Why
The operator (2026-11-30): "How much work would it take to have a boss ship that shape-shifts, so we start with the
boss fight, and as it transforms we keep following the ship and keep flying higher and higher, making the war below
smaller and smaller and the cloud layers below thicker and thicker, all to highlight the epic boss fight, which is
what this game is all about." They chose **research + prototype** for this round.

The research is `plan/boss-ascent-research.md`. In short:
- The fight already has one transformation (the 3.5 s breather between the hatches and the core) and 2–4 forms.
- It already climbs, in presentation only: an altitude A ≤ 1.6–1.75 transforms the whole background as one group,
  and its target already rises with the form.
- What's missing is the scale of it: the ground never shrinks sideways, no cloud deck forms below, the sky never
  changes, and the boss never changes shape (its art is baked per hull, one hull resident at a time).

## What Changes
- **An ascent ladder** (presentation): one stage per chapter and form, each with an altitude, a uniform ground scale
  about a nadir point, a cloud-deck coverage and a sky grade. The ground war keeps simulating, smaller and farther.
- **A cloud deck below** that thickens with each stage, with gaps the war shows through, and a sky graded toward a
  high-altitude indigo.
- **The shape-shift as growth**: at each transformation the carrier becomes the next larger hull of its own art set
  (thorn: tour 1 → 2 → 5, all already baked), covered by the shed burst, a flash and a short crossfade. A true
  module morph is a later change, after `boss-rig-v2`.
- **The prototype first**, behind an `ascent` option of the /console Boss Fight mode (`boss-fight-console`): one
  transformation, the camera climbing, the ground shrinking, the clouds thickening, with no change to the simulation.
- **Then the full feature**: a transformation breather at every form change (model, behind a flag), every stage,
  the widescreen margins, ascent music sections and radio call-outs, and a calibration round before the campaign uses
  any of it.
- **Unchanged:** arena coordinates, hitboxes, the gameplay zoom's floors, the campaign's fight (until the full
  feature is calibrated and the operator asks for it there).

## Capabilities
### New Capabilities
(none)

### Modified Capabilities
- `arcade-presentation`: ADDED requirements for the boss ascent (ladder, ground shrink, cloud deck, sky) and the
  growth transformation, and their reduced-effects behaviour.

## Impact
- **Prototype:** new `lib/game/boss_ascent.dart`, `lib/game/ascent_deck.dart`; marked hooks in
  `lib/game/boss_director.dart`, `lib/game/arena_camera.dart`, `lib/game/scene.dart`, `lib/game/boss_painter.dart`;
  the option in `lib/widgets/dev_console.dart`; tests `test/boss_ascent_test.dart`,
  `test/boss_ascent_review_test.dart`.
- **Full feature:** `lib/game/model.dart` (`// --- boss-ascent`: per-form breathers behind `Carrier.ascent`),
  `lib/game/carrier_hatches.dart`, `lib/game/song_director.dart`, `art/music/soundtrack/song-map.json` and
  `tools/score/songs/carrier.lua` (regenerated `lib/game/song_map.dart`), `art/comms/lines.json` (regenerated
  `lib/comms/comms_bank.dart`), `lib/widgets/widescreen_backdrop.dart`, `lib/main.dart`;
  `plan/calibration-current.md`.
- **Depends on** `boss-fight-console` (the mode). The true morph depends on `boss-rig-v2`. Music texture beds and new
  voices wait on tillandsias#1103; MIDI sections do not.
