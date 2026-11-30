# Proposal: boss-fight-console

## Why
The operator asked (2026-11-30) for "a Boss Fight mode in the /console page for testing the boss music, animations and
the fight itself". The console's existing carrier launcher (operator C2) starts the fight with one life and runs on
into the travel, the next route or the ending, so a fight cannot be replayed or played out at leisure. The operator
also asked that the player can always see which parts of the carrier take damage, and that the carrier's parts break
off as the fight wears it down.

## What Changes
- **Boss Fight panel on /console**: pick the run 1–5 (the live Thornwake carrier of that run; run 1 also picks its set:
  THORN, LATTICE or SHROUD), the difficulty, and REAL FIGHT or FAST DECAY. FIGHT starts the carrier's own wave at
  once (it closes out of the fog as in a real fight: no launch waves, no approach), with 20 lives, never ranked. The
  set comes from a run seed found for it; that seed draws no bonus plan and no run modifier.
- **The end returns to /console**: the carrier destroyed plays its collapse and victory scene, then the console comes
  back (no travel, no next route, no ending, no score entry); the last ship lost plays the defeat, then the console
  comes back. The panel shows the last fight's outcome.
- **Readability cues** on every carrier fight: pulsing brackets on the vulnerable hatches (cyan while their field
  stands, amber on the hull) with a health tick; the core door's brackets and an opening meter with the damage
  threshold; an `IMMUNE` rim through the transformation. A shot on an immune part (armour band, shut door, the
  transforming hull) sparks with a violet ring and plays the `bossImmune` ping. All steady with Reduced effects.
- **Debris**: hatches, the shield's rim plates, armour steps, modules and the collapse shed crops of the live hull
  art, released by the model's decay events. A small part interface (id, crop or layer, pivot, stage) lets
  `boss-rig-v2` drop in the rig's breakaway layers later.

## Impact
- Code: `lib/game/boss_debris.dart`, `lib/game/boss_readability.dart` (pure Dart), `lib/game/boss_fight_painters.dart`;
  hooks marked `// --- boss-fight-console` in `model.dart`, `model_flow.dart`, `scene.dart`, `main.dart`,
  `boss_painter.dart`, `game_events.dart`, `widgets/dev_console.dart`, `web/audio/demon-audio.js`.
- Tests: `test/boss_fight_console_test.dart`.
- Rules, timing and balance of normal runs are unchanged (the immune spark and ping are presentation; shots still
  pass the transforming hull). Calibration gates unchanged.
