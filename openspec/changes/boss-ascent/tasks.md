# Tasks

## 0. Research and plan (`work/boss-ascent`)
- [x] 0.1 Research with provenance: `plan/boss-ascent-research.md`; BA entries in `plan/provenance-audit.md`
- [x] 0.2 This change: proposal, design, delta spec, tasks; `openspec validate boss-ascent --strict`
- [ ] 0.3 Operator review of the plan and the ladder (they override the picks in design §2 and §5)

**The prototype follows the push of `work/boss-fight-console`** (the /console Boss Fight mode). Merge
`origin/game` (or that pushed ref) into the work branch first; never rebase.

## 1. Prototype: presentation only (no `model.dart` change)
- [x] 1.1 `lib/game/boss_ascent.dart`: `AscentStage` table (design §2), `stageOf(Carrier)` (design §1), the form ladder per set (design §5), `AscentState` easing; pure Dart
- [x] 1.2 `lib/game/boss_director.dart` (`// --- boss-ascent`): an `ascent` flag; with it, the altitude target from the stage; the ground scale, coverage and grade eased with the altitude; the cloud punch and a surge at the transformation's start
- [x] 1.3 `lib/game/arena_camera.dart`: `groundScale` about the nadir (180, 340) in `backgroundMatrix`, the follow pan scaled by it; `identity` and `backgroundPoint` updated
- [x] 1.4 `lib/game/ascent_deck.dart` and its hook in `lib/game/scene.dart` (`// --- boss-ascent`): the uncovered margin, two billow layers, the gap mask, the sky grade; ground missiles hidden under the deck at stage ≥ 1
- [x] 1.5 `lib/game/boss_painter.dart`: a second resident hull for the next form, the 0.6 s crossfade and flash in the transformation, eviction after it
- [x] 1.6 The Boss Fight mode's ascent option in `lib/widgets/dev_console.dart`, passed to the director through `lib/main.dart`
- [x] 1.7 Reduced effects and tiers (design §5, §8): no flash or scroll under `calmLook`; LITE one layer
- [x] 1.8 `test/boss_ascent_test.dart`: stage mapping; the ladder monotonic; the matrix shrinks both axes about the nadir; the event log and model state identical with the ascent on and off for one seeded fight
- [x] 1.9 `test/boss_ascent_review_test.dart` (tag `review`): the strip `art/contact/boss-ascent-prototype.png` (stage 0, mid-transformation, stage 1) and the frame counters of the fight with the deck
- [ ] 1.10 Gates (CLAUDE.md §2) and the operator's review of the prototype in the console
  - Gates passed on `work/boss-ascent` (2026-11-30); the operator's review is open. What the prototype changed
    from this plan, and why: design §10.

## 2. Full feature: presentation
- [ ] 2.1 Every stage of the ladder over every form; the swap at each form change (thorn three sizes, lattice and shroud two)
- [ ] 2.2 Ground missiles and homing shots launched from the transformed ground point (design §3)
- [ ] 2.3 The air fog slots scaled by the coverage; `lib/widgets/widescreen_backdrop.dart` takes altitude, coverage and grade
- [ ] 2.4 Preloading the next form at the core chapter's start; the phone-performance governor's tier log during a swap on a phone

## 3. Full feature: model (`// --- boss-ascent` in `model.dart`)
- [ ] 3.1 Calibration "before": record `test/boss_endurance_test.dart` and the fairness pilot in `plan/calibration-current.md`
- [ ] 3.2 `Carrier.ascent`; per-form breathers of `formTransformSeconds` (design §6); `bossTransform {form}`; the console decay waits them out
- [ ] 3.3 Tests: no hitbox, fire or timers in a breather; the flag off gives today's event log to the last digit
- [ ] 3.4 Calibration "after" with the flag on; the operator decides whether the campaign sets it

## 4. Full feature: art
- [ ] 4.1 Deck and high-sky art: a Go atlas tool beside `tools/ground_atmosphere` (picks committed, recipe in `plan/render-runs/boss-ascent.md`)
- [ ] 4.2 The true morph (research §5.3) as its own change after `boss-rig-v2`; this growth swap stays its fallback

## 5. Full feature: audio and radio
- [ ] 5.1 `ascent<k>` sections and a 2-bar form bridge in `tools/score/songs/carrier.lua` and `art/music/soundtrack/song-map.json`; regenerate with `lua tools/score/score_gen.lua`; `SongDirector` cases
- [ ] 5.2 Altitude call-outs in `art/comms/lines.json` as `"pending": "text"`; regenerate with `python3 -I tools/comms_pipeline.py dart`

## 6. Close
- [ ] 6.1 Archive (`openspec archive boss-ascent -y`) once every task is checked
