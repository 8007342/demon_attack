# Proposal: Restore the carrier's challenge

## Why
The operator, 2026-12-02 (verbatim):

> "The boss is now a bit too fragile, remember it even had a force field in previous runs and the hatches were hard to
> hit, the main hatch would only take damage when opened. Now the boss fight is a bit too easy ;) please use your
> GameFlow research from Valve, we might need to restore the force shield for the boss, we can reduce the demon
> spawning rate, so we can also appreciate how they come out of the hatch when the hatch is vulnerable."

`carrier-hatches` (c949e508) made the carrier easier on purpose: it retired the hull-wide force field (its HP went into
the hatches), widened the core door's window from 12 to 24 × its openness and let it take hits from 0.4 open (was
0.6). `fire-rate-tune` (78b1a35a) then cut the hatch pools and the core to match the slower gun. The fairness
harness's expert now kills the five carriers in 367 / 539 / 572 s (Easy / Normal / Hard), 23 / 22 / 14 % faster than
before carrier-hatches; the protected campaign pilot in 185 / 265 / 290 s, about half the pre-hatches time
(`design.md` §1).

## What Changes
- **The core's force field is back** (design §2.1). When the transformation ends, a force field rises over the core;
  the core takes no hit until it is broken. It is the pre-hatches field (110-unit half-width lip that recedes as it
  wears) with 0.3 × the old shield's HP on every difficulty, and the carrier-v3 membrane or the pre-hatches pixel arc
  draws it again. Its break is the core door's `bossHatchFieldDown` (the glass stinger), not a second shield-down.
- **The core door only when clearly open** (§2.2): from 0.6 open (was 0.4), half-width 14 × its openness (was 24).
- **Smaller hatches** (§2.3): field and hull hit radii 18 and 12 units (were 24 and 16).
- **Fewer, readable flocks** (§2.4, Booth's relax): the fight's flock interval × 1.35, and a 3 s relax beat after a
  hatch is destroyed or the core field breaks, so a climb-out from the vulnerable hatch can be watched. Fan attacks,
  flock sizes, kinds and caps are unchanged.
- **Calibration** (§3, CLAUDE.md §7): about the pre-hatches fight for the fairness expert, ≥ 15 % harder than now on
  every difficulty; the endurance baseline moves on purpose; `test/boss_fairness_test.dart`'s bands are rewritten.

## Capabilities

### Modified Capabilities
- `arcade-combat`: the carrier's core force field, the core door's opening rule, the hatch radii, the fight's flock
  spacing and relax beat, and the calibrated targets (added requirements that supersede the matching carrier-hatches
  numbers).

## Impact
- `lib/game/carrier_hatches.dart` (constants), `lib/game/model.dart` (`Carrier.coreFieldMax`, `shieldMax` follows the
  chapter, the core field's hit path, the relax beat; `// --- boss-challenge` markers), `lib/game/scene.dart` (the
  field's membrane/arc in the core chapter only). No change to `boss_painter.dart`, `boss_fight_painters.dart`,
  `boss_debris.dart` or the `carrier_*` painters.
- Tests: `test/boss_challenge_test.dart` (new); `boss_fairness_test`, `boss_endurance_test` re-baselined; fixtures
  in `carrier_hatches_test`, `combat_balance_test`, `model_regression_test`, `progression_test` follow the field and
  the door.
- `plan/calibration-current.md`, "Boss challenge".
