# Design: boss-fight-console

## 1. The Boss Fight run

`ArcadeModel.startBossFight({difficulty, route, decay, runSeed})` (pure Dart):

1. `startAt(sector: 5, route, wave: 1, console: true)`: a fresh unranked run at the carrier's sector, earlier routes
   counted as won (the sentinel and medal state of a real arrival).
2. `bonusRun.seed = runSeed`: the seed picks the carrier's set (`BossGrammar.variantFor`) and its seeded
   `CarrierScript`, exactly as a real run's seed does. It is set after the start, so the run draws **no bonus plan and
   no run modifier**: the fight is the plain one.
3. `bossFight = true`, `lives = 20` (`bossFightLives`), `consoleDecay = decay`.
4. `_beginRise()`: the same call that ends the loom in a real run. It clears the loom wave, starts the carrier's wave
   and the Close (`emerge` 0 → 1 over 4 s), and queues `boss` and `bossRise`.

*Why `_beginRise` and not the C2 launcher's direct start*: the C2 FIGHT start builds the carrier already fight-ready,
so `bossRise` (the music's last-stand accent and the Close's animation) never fires. The operator wants music, radio
and animation events "exactly as in a real fight"; the only things skipped are the loom's launch waves and the
approach, which happen before `_beginRise` in a real run.

The console finds the seed of a set by scanning seeds from 1 until `BossGrammar.forRun` (with the packed hulls) picks
it (`BossFightOptions.seedFor`); runs 2–5 have one live carrier each, run 1 three.

### 1.1 The end (decision)
- **Carrier destroyed**: the real `hitBoss` path runs (score, `victory`, `bossDefeated`, the collapse events, the
  victory flow). When the victory scene ends, or the player skips it, `_bossFightOver()` queues `bossCollapseEnd` as
  the real fight does, sets `RunMode.completed` and `bossFightResult = won`, and raises **no** `completed` event (no
  campaign end, no ground-war campaign end, no score entry). The run never travels to the next route; route 5 never
  opens the beach ending (`main.dart` skips it for a Boss Fight).
- **Last ship lost (chosen: also back to /console)**: the normal defeat plays (its music cue and outro), then
  `bossFightResult = lost` and `gameover`. A score board for a test fight has no use, and the operator wants to
  iterate quickly.
- `ArcadePage._finishRun` hands a Boss Fight to `_endBossFight`: it records `lastBossFight` (run, set, difficulty,
  result, active time, ships lost ≈ 20 − lives, +1 for the kill's life), cues the menu music after the frame and pops
  back to the console (or replaces the route with `/console` when there is nothing to pop).
- `ConsoleStart.bossFight` carries a `BossFightOptions` (set, decay). A later option (the sibling `boss-ascent`
  change's `ascent`) is one more field there, read in `ConsoleStart.applyTo`.

## 2. Readability (every carrier fight)

`BossReadability.of(carrier)` (pure Dart) mirrors the model's hit rules:
- hatch chapter: each hatch of `vulnerableTier`, live, `field` while its own field stands, else `hull`;
- transformation: one `immune` target over the hull, not live;
- core chapter: the core door, live while `door ≥ CarrierHatches.coreOpenAt`.

`BossCuePainter` draws, after the boss wrecks (above creatures, under shots and the HUD) on the bent hull:
- corner brackets, pulsing at 2 Hz (alpha 0.6 ± 0.4): cyan on a field, amber on a hull, with a health tick;
- the core door: gold brackets while open, grey open-cornered brackets while shut, and an opening meter with a tick
  at the damage threshold, so the window can be timed;
- the transformation: a violet rim and an `IMMUNE` label.

Brackets, not discs: hatch-emergence §1.6 keeps light off the hatch as a disc; brackets read as a target marker and
stay off the art.

**Immune hits.** A shot that meets an immune part adds a `Deflect` with `carrier: true` and the raw event
`bossImmune` (at most one per 0.12 s), played by `demon-audio.js` as a short metallic ping. Where:
- the armour band in the hatch chapter (it already sparked; now pings too);
- the core chapter's hull band when `hitBoss` refuses (door shut, or outside the window): the shot was already
  stopped there silently;
- the transformation: where a shot crosses the core door's row within the hull (±78). Shots still pass the hull, as
  before: stopping them would change the rules and the campaign calibration.
The scene draws a carrier deflect's star plus a violet ring. `bossImmune` follows CLAUDE.md §3: it is a raw string
only (forwarded under its own name and passed to `audioSfx`), never also a structured event.

**Reduced effects** (`sectors.flyover.reducedMotion`, the resolved calm look): brackets steady (no pulse), the immune
ring steady at 6 units instead of growing, the `IMMUNE` rim steady.

## 3. Debris

### 3.1 The part interface (`boss_debris.dart`, pure Dart)
`BossDebrisPart { id, stage, key, rect (hull-local crop), layer (a named rig layer, null today), pivotX/Y, size }`.
`BossDebrisStage`: hatch → shield → armour → module → collapse. `BossDebrisCatalogue` lists a carrier's parts;
`BossDebrisPlanner.onEvent(name, data)` maps the model's **existing** decay events to releases, each part once:

| Event | Releases |
|---|---|
| `bossHatchDrop` (`hatch`) | that hatch's two pieces (frame, plate below) |
| `bossShieldDown` | the four rim plates of the upper tier |
| `bossArmourShed` (`plate`) | that step's pair of plates |
| `bossModuleLost` (`slot`) | the outer end of each module of that slot |
| `bossCollapseStart` | anything of the earlier stages that never fell, in stage order, 0.08 s apart |
| `bossWreckFalls` (`slot`, `delay`) | the bodies of that slot's modules, after `delay` |
| `bossCollapseEnd` | collapse pieces no wreck event named |

No event was added for the debris.

`boss-rig-v2` supplies a catalogue whose parts name their `layer` (and their true pivots); the planner, the release
order and the layer's physics stay.

### 3.2 Today's catalogue: the live carrier
`BossDebrisCatalogue.crops(route, modules:)`: hatch, shield and armour pieces placed from `CarrierHatches` rows; module
and collapse pieces from the **live Thornwake carrier's modules** (`BossDebrisLayer.modulesOf`: the hero view's stage-0
layer rects, a left module mirrored from its right one, gates excluded), the outer end (≤ 64 × 48 u) for the module
stage and the body (≤ 80 × 60 u) for the collapse. Before the hull's art is resident, slot anchors stand in; the
catalogue is rebuilt when the art arrives, as long as nothing has fallen yet.

### 3.3 The layer (`boss_fight_painters.dart`)
`BossDebrisLayer` listens on `GameEvents` (registered in `main.dart` beside the music), queues releases with their
delays, and on release crops the current front composite (`BossPainter.composite()`), **cloning** the image (a
composite is disposed when the damage stage changes). A crop outside the composite falls back to a plain shard. Each
piece pops outward and tumbles down (deterministic per part id, no random stream), shrinks as it sinks and fades in
its last 40 %, 2.4 s. At most 28 fly. With Reduced effects: only the big pieces, a third of the spin, no ember edge.

### 3.4 The rig catalogue (boss-rig-v2 hand-off, 2026-12-01)
`tools/rigkit/parts_dart.lua` turns each hull's `parts.json` (hero view) into `lib/game/boss_rig_parts.dart`: one
record per breakaway piece, a `layer` pack whole, a `components` pack (thin spikes) one per visible component; gates
and runtime slots excluded. The units are the live hero atlas's, so no scale. `bossRigCatalogue(route, hull)` maps the
rig's release onto the model's events: `armour:N` → `plate:2N-1`; `hatch:N` → hatch `uN` on the piece's side;
`collapse` → `bossWreckFalls` for the carapace and prow, the slot's `bossModuleLost` for any other module (it tears
away whole); the crops' hatch and shield pieces stay. A (stage, key) group cascades 0.06 s apart (≤ 1.2 s), and the
collapse sweep ends by 2.4 s. A hull without rig geometry keeps §3.2. **Geometry only:** each piece names its rig
`layer`, but its pixels are still cropped from the live composite, so the debris matches the hull drawn; the operator
chose this over shipping the rig-only finish as stand-in art (2026-12-01). The layer art drops in with task 4.5.

## 4. Tests
`test/boss_fight_console_test.dart`: the start (every run and difficulty: 20 lives, chosen route and difficulty,
unranked, no loom, `bossRise`), the set picker, the finish (won: no `travel`/`completed`, the collapse events; skip;
lost), the readability per chapter, an armour-band shot's spark and ping, the debris release order (anchors and live
modules) and the console widget flow (FIGHT → fight → back to /console with the outcome).

## 5. Open
- Ship counting is approximate (hearts give lives back); a precise tally needs a model counter.
- The operator may want the cues only in the Boss Fight; they are on in every fight today (presentation only).
