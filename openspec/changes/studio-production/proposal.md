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
- **Performance**: seeded timing offsets per role in the player; more round robins for kick and snare within the
  bank's budgets; the lead's echo follows the tempo.
- **Steering**: a ladder of six rungs (0 raw to 5 album; 4, "live room", is the proposed default), `?prod=<rung>`
  and a PRODUCTION row in the console's music panel with per-stage switches, a level-matched blind A/B page per
  round, and a vocabulary that maps each of the operator's words to one knob.
- **A production meter** (`tools/mix_meter`): crest, peak − LUFS, stereo correlation, side/mid, low-band correlation,
  mono fold-down loss and band shares, per mix and per solo role, with a direction gate per rung.
- Reference recordings are for listening and measurement only: none enters the repo, the bank or a page.

Not in this change: an AudioWorklet stage, tape saturation, third-party impulse responses (none admissible for
cabinets; research §7.2), new instruments, and any change to the synth score or to the levels against the radio.

## Impact
- `web/audio/demon-score.js` (the production graph, the sampler's double and timing, the drum sub-buses),
  `web/audio/demon-audio.js` (the `?prod` switch's bridge), `lib/services/audio_web.dart`,
  `lib/widgets/score_listening_panel.dart`.
- `tools/bank/bank_build.lua`, `art/music/bank/recipe.json`, new `art/music/bank/production.json`;
  `web/audio/bank/` and `web/audio/score/mix-trim.json` regenerated (CLAUDE.md §4).
- `tools/mix_meter/` (the `production` command; `production_meter.lua` is its prototype, added with the research).
- Tests: `test-worker/` (rung 0 and the synth unchanged byte for byte, each stage's sum, the direction gate).
- Specs: `soundtrack` (added requirements). Archive after `adaptive-soundtrack`, `demon-choir` and `mix-balance`,
  which define the bank and the levels this builds on.
- Research: `plan/studio-production-research.md`; unsourced claims in `plan/provenance-audit.md` Part SP.
