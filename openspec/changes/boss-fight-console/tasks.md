# Tasks: boss-fight-console

## 1. Boss Fight run
- [x] 1.1 `ArcadeModel.startBossFight`: sector 5 via `_beginRise`, 20 lives, unranked, seed picks the set only
- [x] 1.2 The end: `_bossFightOver` after the victory scene or its skip; `bossFightResult` won / lost
- [x] 1.3 `ConsoleStart.bossFight`, `BossFightOptions` (set, decay; room for boss-ascent's flag), set seeds
- [x] 1.4 /console Boss Fight panel (run, set, difficulty, decay, FIGHT, last outcome)
- [x] 1.5 `ArcadePage`: back to /console at either end, no ending, HUD tag `BOSS FIGHT · NOT RANKED`

## 2. Readability
- [x] 2.1 `BossReadability` (pure): hatch, core and immune targets per chapter
- [x] 2.2 `BossCuePainter`: brackets, health ticks, core meter, immune rim; steady when calm
- [x] 2.3 Immune hits: `Deflect.carrier`, raw `bossImmune` (rate-limited), violet ring, the ping in `demon-audio.js`

## 3. Debris
- [x] 3.1 `BossDebrisPart` / `BossDebrisCatalogue` / `BossDebrisPlanner` (pure), events → releases
- [x] 3.2 Catalogue from the live carrier's module rects (`BossDebrisLayer.modulesOf`)
- [x] 3.3 `BossDebrisLayer`: cloned composite crops, physics, cap, calm look; wired through `GameEvents.listen`

## 4. Tests and gates
- [x] 4.1 `test/boss_fight_console_test.dart`
- [x] 4.2 §2 gates
- [ ] 4.3 Operator playtest on /console (cue colours, debris amount, the return)
- [x] 4.4 boss-rig-v2: a layer catalogue replaces the crops: the rig's geometry (`lib/game/boss_rig_parts.dart`, design §3.4); the pixels stay composite crops (operator, 2026-12-01)
- [x] 4.5 The rig's layer art replaces the composite crops, once a generative hero passes the gate (boss-rig-v2 4.6/4.7). 2026-12-01: two 9B heroes pass and are matted into the hero view's layers (boss-rig-v2 4.12); the consumer of the layer pixels is still to build. 2026-12-02: built (group 5) with the Apache-2.0 Qwen heroes of carrier1-thorn and carrier5-thorn; the console Boss Fight wears them (ART), every other run the bake

## 5. Console link and the rig-v2 hero art (work/boss-live-a5000, 2026-12-02)
- [x] 5.1 `BossFightLink` (`lib/widgets/dev_console.dart`): `/console?fight=&set=&difficulty=&decay=&ascent=&art=&go=` presets the panel; `go=1` starts the fight on load (`DevConsolePage.query`, from the route name in `lib/main.dart`)
- [x] 5.2 The panel's ART choice (`BossFightArt` auto / bake / rig) and the hull label (`RIG V2 HERO ART` or `BAKE ONLY`); `BossFightOptions.art`; the page sets `BossPainter.rigArtWanted` (off for every other run)
- [x] 5.3 `tools/rig_hero_atlas` (Go): the hero view's matted `fin_L_*` layers → `assets/images/boss-<hull>-rig-<n>.png` + `lib/game/boss_rig_hero_atlas.dart`; component packs split per component (the ids of `boss_rig_parts.dart`); refuses non-Apache-2.0 picks
- [x] 5.4 `BossPainter`: the rig layers replace the bake's hero view in the composite (one pass, every stage), loaded and evicted with the hull (`<hull>+rig`); `BossDebrisLayer` flies a rig part with its own layer and hides it (`hideRigLayer`)
- [x] 5.5 `test/boss_fight_link_test.dart`
- [ ] 5.6 Operator playtest of the rig art: `/console?fight=5&set=thorn&art=rig&go=1` (and the bake for comparison: `art=bake`)

## 6. Debris without wire frames (work/boss-debris-edges, operator 2026-12-02)
"When the big boss ship assets fall apart, they have wire frames on their sprites, instead of being fully transparent."
- [x] 6.1 The collapse's pieces: `prepareCollapse` disposes the fight composites, so every piece released after it had no pixels and drew the placeholder shard (a filled quad with a light outline); `BossPainter.composite()` falls back to the wreck's composite, and a piece without pixels draws nothing (`_shard` removed)
- [x] 6.2 The torn-edge glow was a stroked rectangle around each piece; it is now the piece's own pixels tinted ember (`BlendMode.plus`), only for rig sprites
- [x] 6.3 A rig piece flies from its own trimmed sprite rect (it was stretched into the part's untrimmed rect); a piece hidden in the hero view (`BossRigHero.hidden`, written by `tools/rig_hero_atlas`) falls unseen instead of as a rectangular crop of the hull; test: every part of a rig hull is packed or hidden
