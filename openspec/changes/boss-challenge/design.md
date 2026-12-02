# Design: Restore the carrier's challenge

## Inputs and citations
- The operator, 2026-12-02 (`proposal.md`, verbatim).
- Pacing: Booth's AI Director alternates build-up, sustained peak, peak fade and relax, and changes the *timing* of
  threats rather than their amplitude [source: Michael Booth/Valve, "The AI Systems of Left 4 Dead" (GDC 2009),
  https://cdn.fastly.steamstatic.com/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf, read 2026-10-26, as recorded
  in `plan/research-source-ledger.md` and `plan/difficulty-calibration.md`]. The project adapts the principle
  deterministically and excludes hidden runtime DDA (leaderboard comparability; the ledger's "Excluded" column).
- Challenge: GameFlow's challenge criteria ask for challenge matched to the player's skill, appropriate progression
  and different levels for different players [source: Penelope Sweetser and Peta Wyeth, "GameFlow: A Model for
  Evaluating Player Enjoyment in Games", ACM Computers in Entertainment 3(3), https://doi.org/10.1145/1077246.1077253,
  read 2026-10-26, as recorded in `plan/research-source-ledger.md`]. It does not prescribe numbers; the numbers here
  are measured.
- Measurement: Ambinder's iterative measure-and-playtest loop [source: Mike Ambinder/Valve, "Valve's Approach to
  Playtesting: The Application of Empiricism" (GDC 2009),
  https://cdn.fastly.steamstatic.com/apps/valve/2009/GDC2009_ValvesApproachToPlaytesting.pdf, read 2026-10-26, as
  recorded in `plan/research-source-ledger.md`]: the harnesses below are a regression check, not proof that people
  find the fight fair; the operator's playtest decides (tasks 4.2).
- History: `plan/calibration-current.md` ("Boss grandeur", "Carrier v3 runtime", "Carrier hatches", "Fire-rate
  tune"); `openspec/changes/carrier-hatches/design.md` §A3, §A5, §A11; `git show c949e508` (the hull-wide field's
  hit path, kept in the model since, unreachable in the core chapter).

## 1. What changed the fight, and the numbers now
- Before carrier-hatches (`game` dde01449) the carrier had a hull-wide force field (the old shield, 48 / 68 / 92 /
  116 / 140 HP on Normal by tour, 80 % on Easy), hit anywhere along a 220-unit lip, then the core, hit through the
  central door from 0.6 open with a half-width of 12 × its openness (plus side hatches in early forms).
- carrier-hatches replaced the field by tiers of hatches holding 0.5 / 0.55 / 0.65 of the old shield, set the core to
  0.65 / 0.8 / 0.8 of its HP, the door window to 24 × openness from 0.4 open, and the hatch radii to 24 / 16. Its own
  first draft (radii 18 / 12, window 16 from 0.6) measured *harder* than before (`plan/calibration-current.md`,
  "What the first draft measured").
- fire-rate-tune slowed the player's gun by 23 % and cut the pools to 0.45 / 0.425 / 0.46 and the core to 0.45 /
  0.55 / 0.55.
- In the core chapter `Carrier.shield` was always 0 (it was the hatches' sum), so the field's hit path in
  `_collisions`, `_explodeShot` and `hitBoss` was dead code: no field over the core.

Measured on `game` 5fc38f4b, this branch's base (harnesses in §3):

| Difficulty | Fairness expert s | Expert lives | Naive kill | Endurance s (protected pilot) |
|---|---:|---:|---:|---:|
| Easy | 367.0 | 53.83 | 1.0 | 184.90 |
| Normal | 538.6 | 86.17 | 1.0 | 265.15 |
| Hard | 572.2 | 93.17 | 0.933 | 289.62 |
| pre-hatches (dde01449) | 476.7 / 689.3 / 666.0 | 72.67 / 111.83 / 109.83 | .967 / .70 / .80 | 352.64 / 417.29 / 436.03 |

## 2. The levers

### 2.1 The core's force field
- `Carrier.coreFieldMax` = `CarrierHatches.coreFieldShares[difficulty]` × the old shield
  (`DifficultyPolicy.bossShieldForRoute`), at least `minLayer`. Shares 0.3 / 0.3 / 0.3: Easy 11, 16, 22, 28, 34;
  Normal 14, 20, 28, 35, 42; Hard 14, 20, 28, 35, 42 HP by tour (Easy is 80 % through the policy). The order
  Easy < Normal ≤ Hard holds on every tour.
- `Carrier.shield` is the hatches' sum in the hatch chapter (unchanged) and the core field in the core chapter; it is
  set to `coreFieldMax` when the transformation ends. `Carrier.shieldMax` is a getter that follows: `hatchPoolMax`
  in the hatch chapter, `coreFieldMax` after. So the existing readers (the field's depth and lip,
  `forceFieldSurfaceY`, the 12 hex cells, `CarrierPresentation.paintField`'s membrane) all draw the core field with
  no change to the render files.
- The hit rule is the pre-hatches one, already in the model: a player shot within the 110-unit half-width that
  crosses the field's surface stops there and takes 1 HP (blasts too); the door's state does not matter. While it is
  up the core takes nothing (`Carrier.coreFieldUp`).
- Events. The field's cells, `bossShieldFailing` and `bossShieldDown` stay the hatch chapter's (queued once per
  fight, as the music and debris expect). A field hit queues `bossFieldImpact` (≤ 4 / s, carrier-v3 §10). Its break
  queues `bossHatchFieldDown` with `hatch: core` (the music director's glass stinger) and the raw `boss`.
- `Carrier.rage` (the movement escalation) reads the hatches and the core only, as before: the field does not change
  the carrier's motion. (A first draft counted it; the slower carrier failed `boss_director_test`'s take-off framing.)
- A fixture that zeroes `shield` in the hatch chapter (`syncChapter`) still lands in the core chapter with the field
  down, so the direct-damage fixtures keep working.
- Supply crates still start when the hatches are down (they do not wait for the field).
- Scene: `lib/game/scene.dart` calls `carrierV3.paintField` again in the core chapter only (the lip after the prow,
  the membrane after the hull's back pass) and, without a membrane map, draws the pre-hatches pixel arc
  (`_coreFieldArc`). The hatch chapter is drawn as before.

### 2.2 The core door only when clearly open
`coreOpenAt` 0.6 (carrier-hatches 0.4; before it 0.6) and `coreWindow` 14 (carrier-hatches 24; before it 12). At full
openness a hit needs the shot within 14 units of the door's centre. Closed-door hits stay immune (the spark and
`bossImmune`, boss-fight-console), and the timing and lead hints read the same constants.

### 2.3 Smaller hatches
`fieldRadius` 18 and `hullRadius` 12 (were 24 and 16): carrier-hatches' first-draft radii. With the 0.25 hatch-chapter
glide a hatch moves at most ≈ 30 units/s, so the forecast lead stays small; the naive pilot (no lead) is what pays.

### 2.4 Fewer flocks, and a relax beat (Booth)
- The fight's flock interval is carrier-v3's × `CarrierHatches.flockSpacing` 1.35
  (`ArcadeModel.fightFlockSpacing`): e.g. 5.6 → 7.56 s on tour 1's first form, the floor 2.4 → 3.24 s.
- After a hatch is destroyed or the core field breaks (the peaks), no new fight flock is chosen for
  `relaxSeconds` 3.0 (a flock already telegraphing still leaves). This is a fixed, deterministic beat, not runtime
  DDA.
- The arrival invariance (carrier-hatches §A6), the flock sizes, kinds, caps and the fan attacks are unchanged, so
  pressure stays; there is simply room to watch a flock climb out of the vulnerable hatch (hatch-emergence).

## 3. Calibration (CLAUDE.md §7)
Harnesses: `test/support/boss_fairness.dart` (`dart run test/support/boss_fairness.dart`; 6 seeds × 5 tours from the
boss level's start, unprotected, lives refilled, 240 s cap per carrier; the expert leads, the naive pilot does not),
and `test/boss_endurance_test.dart` (16 full campaigns per difficulty, the protected campaign pilot).

Target: about the pre-hatches fight for the expert (the operator's "it even had a force field in previous runs"),
and clearly harder than now.

| Difficulty | Expert s, now → after (vs pre-hatches) | Expert lives, now → after (vs pre-hatches) | Naive kill, now → after |
|---|---|---|---|
| Easy | 367.0 → 469.1 (+27.8 %; −1.6 %) | 53.83 → 72.33 (+34.4 %; −0.5 %) | 1.0 → 1.0 |
| Normal | 538.6 → 678.3 (+25.9 %; −1.6 %) | 86.17 → 111.17 (+29.0 %; −0.6 %) | 1.0 → 0.733 |
| Hard | 572.2 → 726.7 (+27.0 %; +9.1 %) | 93.17 → 118.83 (+27.5 %; +8.2 %) | 0.933 → 0.633 |

Endurance (protected pilot, never loses a life): Easy 184.90 → 236.16 s (+27.7 %), Normal 265.15 → 339.36 s
(+28.0 %), Hard 289.62 → 372.55 s (+28.6 %); hits 391.6 / 592.3 / 676.0 → 516.9 / 764.5 / 851.8. Still 33 / 19 / 15 %
under pre-hatches, because this pilot loses no time to deaths and the hatches still split the target.

Tuning path (fairness expert, s): core-field shares 0.3 / 0.35 / 0.4 gave 492.6 / 709.8 / 782.7 (Hard +17.5 % over
pre-hatches, naive Hard 0.567); 0.3 / 0.3 / 0.25 gave 492.6 / 732.3 / 699.1 but broke the HP order (Hard < Normal);
0.3 on every difficulty, with `rage` kept as before, is the kept build above. Seed noise on this harness is about
±5 % (Normal moved 709.8 → 732.3 when only its share fell).

Gates rewritten on purpose:
- `test/boss_fairness_test.dart`: the expert's time and lives within −10 … +15 % of pre-hatches and ≥ 1.15 × the
  carrier-hatches values; the naive kill share ≥ 0.95 / 0.65 / 0.55.
- `test/boss_endurance_test.dart`: the baseline holds the after values (±5 % pooled, ±10 % each from here on); the
  carrier-hatches values are kept as `hatchesEra` with ≥ 1.15 ×, and `preHatches` as a ceiling (≤ 1.0 ×) instead
  of the old "≥ 20 % faster".
- The 318-wave budgets, the campaign playtest, perspective parity and the rush fairness read no carrier constant
  (they pass unchanged; `plan/calibration-current.md`).

## 4. Risks
- The naive pilot now loses more carriers on Normal and Hard (0.733, 0.633) than before carrier-hatches (0.70,
  0.80) on Hard: the small hatches punish not leading. The lead pip (Easy, Normal) and the lead hint remain. If the
  operator's playtest finds the hatches unfair, the first lever is the radii (20 / 14), then the Hard field share.
- The fairness expert kills 83 % (Normal) and 87 % (Hard) of carriers within the 240 s cap (was 97 %); the late
  tours are long fights. Their seconds are therefore lower bounds.
