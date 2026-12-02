# Tasks

## 1. Analysis (`work/boss-challenge`)
- [x] 1.1 Read the carrier-hatches and fire-rate-tune history (`git show c949e508`, `plan/calibration-current.md`); find the dead core-field path (design §1)
- [x] 1.2 Before: the fairness harness and the endurance harness on `game` 5fc38f4b

## 2. Model and scene (`// --- boss-challenge` markers)
- [x] 2.1 `CarrierHatches`: `coreFieldShares`, `coreFieldOf`, radii 18 / 12, `coreOpenAt` 0.6, `coreWindow` 14, `flockSpacing`, `relaxSeconds`
- [x] 2.2 `Carrier.hatchPoolMax`, `coreFieldMax`, `shieldMax` following the chapter, `coreFieldUp`; `rage` unchanged in effect
- [x] 2.3 The field rises at the transformation's end; its hit path queues `bossFieldImpact` and, at its break, `bossHatchFieldDown` (`hatch: core`), no second shield-down
- [x] 2.4 `ArcadeModel.fightFlockSpacing`, the relax beat (`fightRelaxLeft`), reset per carrier
- [x] 2.5 `scene.dart`: the membrane and lip in the core chapter, `_coreFieldArc` without a map

## 3. Calibration (CLAUDE.md §7)
- [x] 3.1 Tune the field shares on the fairness harness (design §3, tuning path); keep the HP order
- [x] 3.2 Re-baseline `test/boss_fairness_test.dart` and `test/boss_endurance_test.dart` on purpose; fixtures follow the field and the door
- [x] 3.3 Before and after values and the commit in `plan/calibration-current.md`, "Boss challenge"

## 4. Review
- [x] 4.1 `test/boss_challenge_test.dart`: the spec's scenarios
- [ ] 4.2 Operator playtest of the console Boss Fight and a campaign carrier (design §4's levers if the hatches feel unfair)
- [x] 4.3 Gates: `flutter analyze`, `flutter test` (lock, concurrency 2), `openspec validate boss-challenge --strict`
