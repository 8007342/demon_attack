## 0. Baseline and references (no player change)

- [x] 0.1 Research and baseline: `plan/studio-production-research.md` (routing, measurements at `game` 820ea9e4, the ranked gaps, the steering method); `tools/mix_meter/production_meter.lua`
- [ ] 0.2 Operator: confirm or replace the reference records (research §4.1, §8.1-§8.3). If allowed, measure them on the host with the meter (numbers only; no reference audio in the repo) and replace the proposed target ranges (research §5.3) in `art/music/bank/production-targets.json`
- [ ] 0.3 `tools/mix_meter`: the `production` command (design §6): renders cases at a rung, full mix and solo roles; adds low-band correlation and mono fold-down loss; probes the guitar drive's input level over a note (confirms or refutes research §2.3's sustain reading)
- [ ] 0.4 Browser capture on the host (an OfflineAudioContext, as bass-tone did): the cost of a short and a long convolver, of four compressors, and of the whole rung-4 graph, desktop and phone tier; set the phone budget in design §5
- [ ] 0.5 Render ledger `plan/render-runs/studio-production.md`: the baseline table, then one entry per round

## 1. Rung 1, balanced (levels and carving)

- [ ] 1.1 `art/music/bank/production.json` (schema in design §2) and its packing by `tools/bank/bank_build.lua` into `bank.json` `production`; the player reads a rung; rung 0 builds no node
- [ ] 1.2 The output stage: 30 Hz high-pass, low and high shelves (off at rung 0)
- [ ] 1.3 Carving: the pads' and organ's high-pass, per-role EQ slots as data; cymbal and hat levels up
- [ ] 1.4 The lead's echo time follows the section's tempo (a dotted eighth), sampled score only
- [ ] 1.5 Tests: the synth and rung 0 render byte for byte as before; `mix-trim.json` regenerated for the rung

## 2. Rung 2, band (performance and tone)

- [ ] 2.1 Guitar double: the right side takes the next-nearest root zone and the opposite round robin; seeded per-note timing and velocity offsets per side; pans from data
- [ ] 2.2 Guitar amp: a compressor before the first drive (knee 0), the cabinet low-pass and the guitar level from data
- [ ] 2.3 Drum sub-buses by MIDI key (kick, snare, toms, hats, cymbals): pan and up to three biquads each
- [ ] 2.4 Timing humanisation per role at schedule time (seeded; the score files unchanged); bass follows the kick
- [ ] 2.5 Bank: more round robins and velocity layers for kick and snare within the byte and decode budgets (recipe, rebuild, `plan/render-runs/sample-bank.md`); phone tier unchanged
- [ ] 2.6 Tests: left and right guitars never share a zone at one pitch; offsets are deterministic for a seed and bounded; transitions land on the same lines

## 3. Rung 3, room

- [ ] 3.1 The generated room impulse response (short, with early reflections) and its sends per role; desktop only
- [ ] 3.2 The hall: pre-delay and a band-limited return; phone tier folds early reflections into its one convolver
- [ ] 3.3 Tests: the returns' loudness within the meter's bounds; no stage adds a click or a dropout (`audio.detect_glitches` on the renders)

## 4. Rung 4, live room (dynamics), and rung 5, album

- [ ] 4.1 Parallel kit compressor: send, compressor, blend; the dry kit delayed by the compressor's look-ahead and the drums scheduled that much early
- [ ] 4.2 Band glue: one compressor on the score's output before the section trim; 1-3 dB of reduction on the loudest sections
- [ ] 4.3 Rung 5: the same graph with more drive, compression and kit room
- [ ] 4.4 Tests: the parallel sum is in phase (no comb against the dry kit); the master limiter still never reduces; the direction gate (design §6) passes for every rung

## 5. Steering

- [ ] 5.1 `?prod=<0-5>` and the stored choice; `demonAudio` bridge; `audio_web.dart`
- [ ] 5.2 Console music panel: the PRODUCTION row (rung, five stage switches, the rung's loudness offset)
- [ ] 5.3 The A/B page generator (`tools/mix_meter`): four sections, the rungs level-matched, blind letters with a key, then the per-stage switches for the winning rung
- [ ] 5.4 Round 1 with the operator: the page, their words (research §5.5), the knob moves and the before and after figures in the ledger
- [ ] 5.5 Further rounds until the operator approves a default rung; record it in `production.json`

## 6. Close

- [ ] 6.1 Phone check on a real phone at the default rung (operator): no dropouts through a carrier core
- [ ] 6.2 Regenerate `web/audio/bank/` and `mix-trim.json`; test gates (CLAUDE.md §2); `openspec validate studio-production --strict`
- [ ] 6.3 Credits and licences unchanged unless a third-party impulse response was admitted (then pin, admit and credit it first)
- [ ] 6.4 Archive after `adaptive-soundtrack`, `demon-choir` and `mix-balance`
