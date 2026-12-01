# Design: studio-production

Research, measurements and sources: `plan/studio-production-research.md` (R below). The run ledger, with every
figure before and after: `plan/render-runs/studio-production.md` (L below). Line references are to
`web/audio/demon-score.js` as changed here.

## 1. Goals and limits

- The sampled score sounds like a band on a modern power-metal record: tight double-tracked guitars, a punchy
  produced kit, a big but controlled space, a glued bus, the density of a mastered album (R§3).
- **Steering is targets and meter gates** (operator, 2026-12-01). There are no listening or A/B rounds. A known
  starting preset is set from the research's directions and the reference numbers relayed on 2026-12-01 (§4), and
  `node tools/mix_meter/production.mjs check` gates it against `art/music/bank/production-targets.json`, each target
  sourced or marked UNSOURCED. `?prod=<0-5>` and the console's PRODUCTION row stay, as debug and override only.
- **The inspiration** (operator, 2026-12-01): DragonForce first; Sabaton (choir and keyboard wall), Sonata Arctica
  (fast keys and guitar unisons), Within Temptation (orchestra and choir blended with the band in a big hall) and
  Disturbed (tight drop-tuned rhythm guitars, punchy kick and snare). The default is rung 5, "album", on desktops; the
  phone tier plays a lighter chain.
- **"Album" means the album's character, not its level.** Density, glue and a crest near a mastered record's; the
  score's loudness against the radio stays `mix-balance`'s at every rung, and the master limiter never acts.
- **Unchanged**: the synth score; the bank at rung 0 (byte for byte); the score files and their gates; the voice cap;
  the bank's sprites.
- **Native nodes only** (gain, biquad, wave shaper, compressor, convolver, stereo panner, delay): the offline renderer
  models exactly these, so every stage is metered and gated (R§6). No AudioWorklet.
- No third-party audio: the room is generated, the hall is the engine's own (R§7.2). OpenAIR (per-entry CC BY 4.0) is
  the fallback only if a generated space fails the gates; none did.

## 2. Data: `art/music/bank/production.json`

The chain is data. `lua tools/bank/bank_build.lua --pack-production` validates it and writes it into the existing
`bank.json` as `production` without touching a sprite; a full bank build packs it too (the recipe's `production`).

- `rungs[r]`: `name`, `outputDb` (the rung's output level, calibrated by `production.mjs calibrate` so the loudest
  case holds rung 0's loudness) and `set` (overrides by path, applied from that rung up). `default` is 5.
- `stages`: each with `from`, the first rung it is active at. `groups`: the console's five switches (gtr: double,
  amp; kit: kit, kitComp; room: room, hall; glue; tilt: tilt, carve). `human` and `echo` follow the rung only.
- `phone.set` overrides on the phone tier; `phone.outputDb` its own output level per rung.
- `variants`: per-song offsets in dB on four gains of the live chain (`hallDb`, `roomDb`, `kitDb` on the parallel
  blend, `padDb` on the sampled pads), ramped at each section move. Bridges take the song they leave; the carrier tours
  are `c`.
- `seed`: humanisation is `hash01(seed, song:section, part, beat)`, so a loop repeats identically.

`productionSpec(spec, rung, { phone, off })` (exported on `demonScore`) resolves it; every number is clamped where a
node is built.

## 3. The graph

The role buses now sum into `mix` (a unity gain; the rung-0 render is byte-identical, a test). At rung 0, or with the
bank off, `mix` feeds `out` (the section trim) and nothing else is built.

```
sampled drum note ─ twin ─ key panner ─ piece bus (level, EQ ≤ 3) ─ kit sum ─[album: drum-bus comp]─┬─ delay 6 ms ───┐
                                                                                                   └─ comp ─ blend ─┴─ kit out ─ level ─→ mix
sampled guitar note ─ twin ─ high-pass ─ [comp] ─ drive in (mono) ─ tanh ─ tanh ─ cabinet ─ pan ±0.9 ─ level ─→ mix
sampled pad / clean note ─ twin ─ carve EQ ─→ the existing pad / clean bus
kit out, guitars, bass ─ room sends ─ generated room (desktop) ─ wet ─→ mix      phone: room sends ─→ the hall
hall wet ─┬─ plain return ─────────────────────────→ mix    (crossfaded)
          └─ pre-delay 22 ms ─ HP 250 ─ LP 7 k ─ hall level ─→ mix
mix ─┬─ direct ────────────────────────────────────────────────→ out (trim) ─ worldized ─ music bus
     └─ [glue: pad, comp, inverse pad and make-up] ─ [tilt: HP, low shelf, high shelf] ─ rung level ─ fade ─→ out
```

- **Twins.** A sampled voice reaches its production input through a per-track twin gain, created on first use and
  masked with its track (`applyMask`). Synth voices and stingers keep their buses. The routing is decided per note at
  schedule time, so a rung change applies from the next scheduled note.
- **Instances and switching.** One chain per configuration (rung, tier, groups off). A change builds the new one and
  crossfades the master, the hall return and the bass room send over 50 ms; the old chain keeps its sounding voices and
  is disconnected 8 s later (on the scheduler's tick).
- **Compressors** sit between a pad (`inputDb`: the buses run about +10 dBFS at `mix`, and a threshold cannot pass
  0 dBFS) and the inverse of the pad and of Chromium's automatic make-up gain, so each stage is unity for quiet signals.
- **Latency.** Each compressor delays by its 6 ms look-ahead. The parallel kit delays its dry path by the same 6 ms;
  drum notes are scheduled 6 ms early per compressor in their series path (12 ms at album, with the drum bus). The glue
  delays everything alike. A click through the kit's two paths is one peak (a test).
- **Mono guitars.** The drive input of each side is an explicit one-channel gain, so its panner pans rather than
  balances (a compressor outputs stereo: without the fold a side came out 6 dB louder, and the phone tier, which has
  no guitar compressor, would have been 6 dB quieter).
- **Room.** Seeded stereo noise decaying -60 dB over 0.45 s, faded in over 8 ms, plus six early reflections in the
  first 60 ms, different per channel. The convolver normalises the IR, so the wet gain (3) is set by the meter.

## 4. The album preset (rung 5)

Starting numbers from the research's directions and the references relayed on 2026-12-01 (snippets, cited in
`production-targets.json` and `plan/provenance-audit.md` Part SP rows sp-album-preset, sp-reverb-numbers,
sp-dr-scores); the values below are the ones the gate passed (L§3).

| Stage | Setting | Starting point |
|---|---|---|
| `tilt` | high-pass 40 Hz; low shelf 100 Hz −2.5 dB; high shelf 6 kHz +3 dB | sub control and the missing top octave (R§2.3) |
| `carve` | pads high-pass 180 Hz; clean guitar 150 Hz | R§3.5 (150-250 Hz) |
| `echo` | the lead's echo at 0.75 beat of the section's tempo | R§1 |
| `double` | the right side plays the next-nearest root (≤ 3 semitones) or the other round robin; left 0-4 ms, right 3-12 ms late; ±0.6 dB; pans ±0.9 | doubles wide but not hard (SOS via NTM) |
| `amp` | high-pass 150 Hz; drive 5.5 / 6.2 and 2.2 (the synth's); cut 5 dB at 400 Hz; presence +4 dB at 2.4 / 2.9 kHz; low-pass 7.5 kHz; level +0.5 dB; **no compressor** | HPF 80-150, LPF 8-12 k, boxiness at 400 Hz (NTM); "the more distortion, the less compression" (Bogren) and the probe of L§2 |
| `kit` | per piece: kick HP 40, −2 dB at 60, +4 dB shelf at 5 k; snare +1.5 dB at 200, +3 dB shelf at 5 k; toms +2 dB at 4 k; hats and cymbals +3 dB, HP 300, air shelf; pans: kick, snare 0, hats −0.5, toms −0.3…+0.35, cymbals −0.45…+0.55; kit +10 dB at album | kick click 4-12 k, snare body 150-250 and highs 4-8 k (NTM) |
| `kitComp` | parallel: pad −12, threshold −20, 10:1, 3 ms, 150 ms, blended −5 dB (−8 at rung 4); album drum bus in series: pad −12, threshold −22, 6:1, 2 ms, 100 ms | Reverb.com 10:1, 2-4 ms, 150 ms; SSL-style drum bus (Bogren) |
| `human` | kick and bass ±3 ms (the bass follows the kick), snare ±3, toms ±4, hats and cymbals ±5; drums ±0.5 dB and ±6 cents | R§3.6 |
| `room` | generated 0.45 s, 6 early reflections; sends: kit 0.8, guitars 0.2, bass 0.08; wet 3 | Disturbed's compressed room on the snare (AudioTechnology, snippet) |
| `hall` | the engine's 1.7 s hall with a 22 ms pre-delay, return 250 Hz-7 kHz | concert hall about 20 ms and 2 s (snippet); Black Symphony's time-aligned ambience (SOS) |
| `glue` | pad −12, threshold −8, 3:1, 10 ms attack, 300 ms release (2:1, 30 ms, 200 ms at rung 4) | Andrew Wade 4:1, 10 ms, 300 ms; SSL 2:1, 30 ms, 2-4 dB (NTM) |
| output | +4.39 dB (holds the loudest case at rung 0's loudness) | `production.mjs calibrate` |

Per-song variants (data only, `variants`): Krybor (`k`, battle-punk, Disturbed's punch) kit +1.5 dB; Ringfall (`r`,
melodic power metal, DragonForce and Sonata Arctica) the preset itself; Ember Moon (`e`, galloping battle metal,
Sabaton's choir and keyboard wall) pads +1, hall +1; The Hollow (`h`, doom) hall +2, room +1; the carrier (`c`,
symphonic and blackened: Within Temptation and Sabaton) pads +1.5, hall +3; the overture, credits, coda and defeat
(symphonic) hall +2 (+1.5), pads +1. `[UNSOURCED: plan/provenance-audit.md#sp-inspirations]`

## 5. Tiers and cost

| Stage | Desktop (album) | Phone (album) |
|---|---|---|
| tilt, carve, echo | 3 biquads master, 1 per carved bus | the same |
| double, human | no nodes | the same |
| amp | per side: 6 biquads, 2 shapers (as the synth's guitar bus), 1 panner | the same |
| kit | 5 piece buses, at most 3 biquads each (13), 13 panners | at most 2 biquads per piece |
| kitComp | 2 compressors (bus and parallel), 1 delay | the same |
| room | 1 short convolver | none: the sends go to the hall |
| hall | 1 delay, 2 biquads on the return | the same |
| glue | 1 compressor | the same |

Measured node count of the album chain: L§5 (a browser capture of its CPU share is the operator's phone check, task
6.1; the offline renderer cannot time a browser). Compressor count is three on both tiers (a test).

## 6. Meter and gate

`node tools/mix_meter/production.mjs` (JavaScript because it loads the shipped players; `production_meter.lua` stays
the standalone file meter):

- `measure --rung N [--cases …] [--solo all,ROLE+ROLE,…] [--phone 1] [--off …] [--set 'path=json;…']`: renders
  through `page.mjs` with the bank on and prints loudness, peak, peak − LUFS, crest (400 ms median), left/right
  correlation, side/mid, correlation below 120 Hz, mono fold-down loss, six band shares, and the limiter's, the glue's
  and the parallel kit's deepest reduction; for solo guitars, the drive input's range over a note.
- `calibrate --rung N [--phone 1]`: the rung's `outputDb` that holds rung 0's loudness.
- `check [--rung N]`: every row of `production-targets.json` on the cases `k:B@3`, `h:A@3`, `c1:core@4`, by range and,
  where a row says so, by direction against rung 0. At the default rung all rows are checked; below it, only the safety
  rows (`everyRung`: loudness, limiter, low-band mono, fold-down). Exit 1 when a gated row fails. Rows marked
  `gate: false` warn.
- The section trims: `tools/mix_meter/trim.mjs` measures the bank at rung 0 (`bank`, unchanged) and at the default
  rung (`bank.rungs["5"]`); the player uses a rung's block while that rung plays.

## 7. Steering surface (debug and override)

- `demonScore.setProduction({ rung, off })` and `state.production`; `demonAudio.setScoreProduction`,
  `scoreProduction`; `?prod=<0-5>` for one load; the stored choice `demonAttack.scoreProduction` (JSON `{ rung, off }`).
- The console's music panel shows PRODUCTION under VOICES: the rung (0-5), the five group switches, the rung's output
  level and the section's trim. It is enabled while the bank is on.
- A change to the default is a data change gated by `check`, recorded in L.

## 8. Phases

0 baseline and meter; 1-4 the rungs and stages; 5 the steering surface and the default; 6 close: the bank and trims
regenerated, the test gates, then the operator's one validation on a real phone after the live release (task 6.1).

## 9. Risks

| Risk | Mitigation |
|---|---|
| No ear in the loop | every stage is a measured figure with a target; the operator's phone check after release is the one listening validation; `?prod` and the switches let them refuse a stage without a release |
| The right guitar's further root sounds pitch-shifted | the shift is at most 3 semitones; elsewhere the other round robin |
| Timing offsets blur 190 BPM tremolo and blasts | bounded per part (≤ 5 ms drums, ≤ 12 ms guitars), seeded, never before a section's first line |
| Compressor latency differs between browsers | 6 ms in Chromium and the renderer; the dry kit and the drum schedule use the same constant |
| The offline compressor is not Chromium's (peak detector, no knee) | knee 0 everywhere; glue depth only warns; the phone check |
| Phone CPU | no room convolver and no guitar compressor; at most 2 biquads per kit piece; the phone check |
| Trims drift per rung | the default rung has its own trims; other rungs use rung 0's plus their calibrated output level |

## 10. Decisions

- **Targets and gates, not rounds** (operator, 2026-12-01).
- **A different recording, not a delayed copy, for the double**: a phone sums the sides; two recordings add, a
  delayed copy combs (R§3.1). Fold-down loss at album: 0.3-0.5 dB (L).
- **No guitar compressor** (was task 2.2): the probe (L§2) shows the drive input varies only 5 dB over a note and the
  guitar crest stays 11-13 dB with or without it, so research §2.3's sustain reading is refuted; Bogren's guidance
  agrees. The code keeps `amp.comp` as data.
- **Biquad cabinet kept**: no admissible cabinet impulse response exists (R§7.2).
- **Parallel kit plus an album drum bus**: the parallel blend keeps the transients; the series bus rounds the peaks
  the glue alone could not (peak − LUFS 14-16 dB before it, 11-13 after).
- **The phone is held against the desktop's rung 0**: its own rung 0 is 0.7-1.8 LU hotter (its drum sprites are the
  top velocity layer), and the trims are the desktop's.
- **Humanisation in the player**: the MIDI files, their hashes and gates stay as they are.
- **No new samples** (task 2.5 deferred): the pin manifest (`plan/sample-bank-pins.manifest.tsv`) holds exactly six
  kick and six snare files (two layers × three round robins each), and the bank already plays all twelve. More takes
  means pinning new files of Big Rusty Drums, which needs the Tillandsias register's admission first
  (`bank_build.lua --fetch`); the approval of 2026-12-01 covers the pinned sources only. Until then the drums vary by
  seeded level (±0.5 dB), timing and pitch (±6 cents) per hit (L§4).
