## 0. Baseline and references (no player change)

- [x] 0.1 Research and baseline: `plan/studio-production-research.md` (routing, measurements at `game` 820ea9e4, the ranked gaps, the steering method); `tools/mix_meter/production_meter.lua`
- [x] 0.2 Targets (operator, 2026-12-01: no reference measurements, no Demucs): `art/music/bank/production-targets.json` from the research's ranges and the reference numbers relayed by doris-windows, each target sourced or marked UNSOURCED (`plan/provenance-audit.md` Part SP)
- [x] 0.3 `tools/mix_meter/production.mjs` (design §6): `measure`, `calibrate`, `check`; low-band correlation and mono fold-down loss; the guitar drive-input probe (refutes research §2.3's sustain reading: ledger §2)
- [ ] 0.4 Browser capture on the host of the album chain's CPU share, desktop and phone tier (folded into the operator's phone check, task 6.1; the offline renderer cannot time a browser)
- [x] 0.5 Render ledger `plan/render-runs/studio-production.md`: the baseline table and the album preset's figures

## 1. Rung 1, balanced (levels and carving)

- [x] 1.1 `art/music/bank/production.json` (design §2) and its packing by `tools/bank/bank_build.lua --pack-production` into `bank.json` `production`; the player reads a rung; rung 0 builds no node
- [x] 1.2 The output stage: high-pass, low and high shelves (`tilt`)
- [x] 1.3 Carving: the sampled pads' and clean guitar's high-pass (`carve`); hat and cymbal levels in the kit (2.3)
- [x] 1.4 The lead's echo follows the section's tempo (0.75 beat) while the chain plays
- [x] 1.5 Tests: the synth and rung 0 render byte for byte as before (`test-worker/studio-production.test.mjs`); `mix-trim.json` regenerated with the default rung's block

## 2. Rung 2, band (performance and tone)

- [x] 2.1 Guitar double: the right side takes the next-nearest root (≤ 3 semitones) or the other round robin; seeded per-note timing and level offsets per side; pans from data
- [x] 2.2 Guitar amp twin for sampled guitars: high-pass, cabinet, level from data; the pre-drive compressor is data and off (the probe and Bogren: design §10)
- [x] 2.3 Drum sub-buses by MIDI key (kick, snare, toms, hats, cymbals): a panner per distinct pan and up to three biquads per piece
- [x] 2.4 Timing humanisation per part at schedule time (seeded; the score files unchanged); the bass follows the kick
- [ ] 2.5 More kick and snare round robins (deferred: every pinned take is already in the bank; new takes need new pins admitted first, design §10)
- [x] 2.6 Tests: unison guitar notes play different zones and start at most 15 ms apart; renders are deterministic

## 3. Rung 3, room

- [x] 3.1 The generated room impulse response (0.45 s, six early reflections) and its sends (kit, guitars, bass); desktop only
- [x] 3.2 The hall: 22 ms pre-delay and a 250 Hz-7 kHz return; the phone tier's room sends feed the hall
- [x] 3.3 The returns' level set by the meter; clicks and dropouts checked on the album renders (ledger §6)

## 4. Rung 4, live room (dynamics), and rung 5, album

- [x] 4.1 Parallel kit compressor: send, compressor, blend; the dry kit delayed by the look-ahead and the drums scheduled that much early
- [x] 4.2 Band glue: one compressor on the score's output before the section trim, with an input pad and make-up compensation
- [x] 4.3 Rung 5: a drum-bus compressor in series, a 3:1 glue with a 10 ms attack, more kit room, a brighter tilt; per-song variants
- [x] 4.4 Tests: the parallel sum is in phase; the master limiter never reduces; the gate passes at the default rung, and the safety rows at every rung

## 5. Steering (targets and gates; debug overrides)

- [x] 5.1 `?prod=<0-5>` and the stored choice; `demonAudio.setScoreProduction`; `audio_web.dart`
- [x] 5.2 Console music panel: the PRODUCTION row (rung, five group switches, the rung's output level and the trim)
- [x] 5.3 The default rung is 5 (album), set from the targets and accepted by `production.mjs check`

## 6. Close

- [ ] 6.1 The operator's single validation after the live release: a real phone at the default rung, a carrier core with no dropouts (and the browser CPU share of task 0.4)
- [x] 6.2 `bank.json` packed and `mix-trim.json` regenerated; test gates (CLAUDE.md §2); `openspec validate studio-production --strict`
- [x] 6.3 Credits and licences unchanged: no third-party impulse response or sample was added
- [ ] 6.4 Archive after `adaptive-soundtrack`, `demon-choir` and `mix-balance`
