# Studio production: the sampled score mixed like a band on a record

## Why
Operator, 2026-12-01: the `?bank=1` score plays real sampled instruments, but "they lack the production of a studio
and postprocessing"; mixed like the synth score "they do not sound right". They should sound like "a real rock band
playing live music". The bank replaced the sources and kept the synth's mix. Measured (`plan/studio-production-research.md`
§2): the mix is nearly mono (left/right correlation 0.95-0.97), the two rhythm guitars are one performance and sit
2.4-6.5 LU under the drums, the kit is a single mono point that is 97 % kick energy, the band mix has 9-13 dB less
top octave than the synth's, and nothing rounds its peaks (peak − LUFS 15 dB against the synth's 11-13).

## What Changes
- **A production chain for the sampled score**, as data (`art/music/bank/production.json`, packed into `bank.json`),
  built from native Web Audio nodes only and active only while the bank plays. The synth score and the bank at rung 0
  render exactly as today.
- **Rhythm guitars**: a real double (a different recording, timing and velocity per side, wider pans), a compressor
  before the drive so a DI sustains, and the guitars up in the balance.
- **Drums**: sub-buses by piece (kick, snare, toms, hats, cymbals) with EQ and pan, brighter cymbals, a parallel
  compressor under the dry kit, and a short room.
- **Space**: a generated short room for the band beside the existing hall; a pre-delay and a band-limited return on
  the hall.
- **Glue**: one gentle compressor and a tilt EQ on the score's output; a 30 Hz high-pass. Loudness against the radio
  stays `mix-balance`'s, with the section trims regenerated.
- **Performance**: seeded timing, level and pitch offsets per part in the player; the lead's echo follows the tempo.
  (More kick and snare takes wait for new pins: every pinned take is already in the bank.)
- **Steering by targets and gates** (operator, 2026-12-01: no listening rounds): a ladder of six rungs, 0 raw to
  5 album, the default; a known modern power-metal album preset (DragonForce first; Sabaton, Sonata Arctica, Within
  Temptation and Disturbed) set from documented starting points, with per-song variants as data; accepted by a gate
  against `art/music/bank/production-targets.json`, each target sourced or marked UNSOURCED. `?prod=<rung>` and a
  PRODUCTION row in the console's music panel stay as debug overrides. The operator validates once, on a phone, after
  the live release.
- **A production meter** (`tools/mix_meter/production.mjs`): crest, peak − LUFS, stereo correlation, side/mid,
  low-band correlation, mono fold-down loss, band shares and compressor reductions, per mix and per solo role;
  `calibrate` sets each rung's output level, `check` is the gate.
- Reference recordings are for listening and measurement only: none enters the repo, the bank or a page.

Not in this change: an AudioWorklet stage, tape saturation, third-party impulse responses (none admissible for
cabinets; research §7.2), new instruments, and any change to the synth score or to the levels against the radio.

## Impact
- `web/audio/demon-score.js` (the production graph, the sampler's double and timing, the drum sub-buses),
  `web/audio/demon-audio.js` (the `?prod` switch's bridge), `lib/services/audio_web.dart`,
  `lib/widgets/score_listening_panel.dart`.
- `tools/bank/bank_build.lua` (`--pack-production`), `art/music/bank/recipe.json`, new `art/music/bank/production.json`
  and `art/music/bank/production-targets.json`; `web/audio/bank/bank.json` packed and `web/audio/score/mix-trim.json`
  regenerated (CLAUDE.md §4); no sprite changes.
- `tools/mix_meter/production.mjs`, `page.mjs` (the stored rung), `trim.mjs` (the default rung's trims).
- Tests: `test-worker/studio-production.test.mjs` (rung 0 and the synth unchanged byte for byte, the data, the double,
  determinism, the parallel kit in phase, the limiter, the phone tier).
- Specs: `soundtrack` (added requirements). Archive after `adaptive-soundtrack`, `demon-choir` and `mix-balance`,
  which define the bank and the levels this builds on.
- Research: `plan/studio-production-research.md`; unsourced claims in `plan/provenance-audit.md` Part SP.
