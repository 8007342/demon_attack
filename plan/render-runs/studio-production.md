# Render ledger: studio-production (the sampled score's production chain)

Change: `openspec/changes/studio-production/`. Research: `plan/studio-production-research.md` (R). Operator,
2026-12-01: DragonForce first (then Sabaton, Sonata Arctica, Within Temptation, Disturbed); rung 5 "album" is the
desktop default; a lighter phone chain is accepted; **no listening rounds**: a known preset, gated by measurement.
Every figure below is an offline render through the shipped players (`tools/mix_meter/page.mjs`), desktop tier
unless marked, Full music, each case's own trims, 12 s after a 1.5 s settle: rendered estimates (the renderer's
fidelity notes head `tools/mix_meter/offline-audio.mjs`). Renders stay in `~/.cache` and `/work/tmp/audio`, never in
the repo.

Reproduce:

```sh
lua tools/bank/bank_build.lua --pack-production            # production.json -> bank.json (no audio)
forge-guard run -- node tools/mix_meter/production.mjs measure --rung 0 --solo all,guitarL+guitarR,drums,bass
forge-guard run -- node tools/mix_meter/production.mjs measure --rung 5 --solo all,guitarL+guitarR,drums,bass
forge-guard run -- node tools/mix_meter/production.mjs check            # the gate (exit 1 on a failed row)
forge-guard run -- node tools/mix_meter/production.mjs calibrate --rung 5
```

## 1. Before and after, per role and master

Columns: LUFS; peak − LUFS (PLR, dB); crest (400 ms median, dB); left/right correlation; side/mid (dB); correlation
below 120 Hz; mono fold-down loss (dB); band shares of the mid signal (dB re their sum): sub 20-60, low 60-250,
presence 2-5 k, air 5-12 k; glue's deepest reduction (dB).

### Rung 0 (raw: the bank as it was; `game` 168c8277)

| Case | Solo | LUFS | PLR | Crest | Corr | S/M | Low corr | Fold | Sub | Low | Pres | Air |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `k:B@3` | all | −19.45 | 15.0 | 15.1 | 0.95 | −15.9 | 0.99 | 0.17 | −6.3 | −3.5 | −13.5 | −25.3 |
| `k:B@3` | guitars | −26.72 | 8.8 | 11.6 | 0.65 | −6.7 | 0.78 | 0.95 | −22.2 | −2.5 | −10.6 | −22.3 |
| `k:B@3` | drums | −24.33 | 17.5 | 16.4 | 1.00 | −29.1 | 1.00 | 0.02 | −3.1 | −3.2 | −26.9 | −31.6 |
| `k:B@3` | bass | −25.95 | 9.7 | 11.3 | 1.00 | mono | 1.00 | 0 | −13.9 | −2.8 | −15.9 | −33.4 |
| `h:A@3` | all | −19.74 | 15.4 | 12.9 | 0.92 | −13.5 | 0.97 | 0.33 | −2.5 | −5.2 | −17.3 | −28.1 |
| `h:A@3` | drums | −25.07 | 20.1 | 16.4 | 1.00 | −27.7 | 1.00 | −0.02 | −3.2 | −3.1 | −26.9 | −31.4 |
| `c1:core@4` | all | −19.01 | 15.1 | 14.1 | 0.97 | −18.6 | 1.00 | 0.12 | −5.0 | −3.2 | −16.2 | −26.9 |
| `c1:core@4` | guitars | −28.22 | 9.0 | 11.4 | 0.71 | −7.6 | 0.88 | 0.82 | −20.8 | −1.8 | −11.3 | −21.3 |
| `c1:core@4` | drums | −21.67 | 16.8 | 13.3 | 0.99 | −25.1 | 1.00 | 0.05 | −3.3 | −3.1 | −25.3 | −30.9 |
| `c1:core@4` | bass | −28.13 | 10.0 | 11.2 | 1.00 | mono | 1.00 | 0 | −16.0 | −3.1 | −16.3 | −34.4 |

### Rung 5 (album, the default), with its own trims

| Case | Solo | LUFS | PLR | Crest | Corr | S/M | Low corr | Fold | Sub | Low | Pres | Air | Glue |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `k:B@3` | all | −19.30 | 10.6 | 12.6 | 0.84 | −10.5 | 0.98 | 0.46 | −10.8 | −4.3 | −10.9 | −18.9 | −4.3 |
| `k:B@3` | guitars | −23.56 | 8.7 | 11.7 | 0.14 | −1.2 | 0.12 | 2.41 | −31.0 | −6.8 | −8.6 | −19.4 | |
| `k:B@3` | drums | −25.00 | 15.8 | 15.7 | 0.93 | −14.4 | 0.98 | 0.35 | −5.3 | −2.3 | −16.1 | −15.3 | |
| `k:B@3` | bass | −22.42 | 9.8 | 11.4 | 1.00 | −30.6 | 1.00 | 0 | −16.5 | −3.2 | −15.3 | −32.5 | |
| `h:A@3` | all | −20.00 | 12.9 | 13.0 | 0.81 | −9.8 | 0.90 | 0.49 | −6.2 | −3.7 | −12.8 | −19.3 | −4.1 |
| `h:A@3` | drums | −25.25 | 17.2 | 16.3 | 0.90 | −12.8 | 0.97 | 0.42 | −5.6 | −2.3 | −14.7 | −14.3 | |
| `c1:core@4` | all | −19.14 | 10.9 | 12.3 | 0.86 | −11.3 | 0.97 | 0.40 | −12.1 | −4.1 | −11.7 | −20.0 | −4.4 |
| `c1:core@4` | guitars | −23.61 | 8.6 | 11.8 | 0.17 | −1.5 | 0.16 | 2.35 | −30.2 | −5.7 | −8.2 | −17.3 | |
| `c1:core@4` | drums | −23.85 | 14.0 | 15.1 | 0.93 | −14.3 | 0.97 | 0.30 | −7.2 | −2.0 | −14.9 | −17.2 | |
| `c1:core@4` | bass | −22.92 | 9.4 | 11.5 | 1.00 | −30.8 | 1.00 | 0 | −18.7 | −3.5 | −15.8 | −33.6 | |

The Hollow's rhythm guitars play from the synth at every rung (0 sampled notes in `h:A@3`), so they are left out
of the guitar rows. Guitars against drums: `k:B@3` −2.4 → +1.4 LU, `c1:core@4` −6.5 → +0.2 LU.

### Phone tier (master only)

| Case | Rung 0 LUFS | PLR | Corr | Air | Rung 5 LUFS | PLR | Crest | Corr | Low corr | Fold | Sub | Air |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `k:B@3` | −17.88 | 15.4 | 0.96 | −26.2 | −19.34 | 11.8 | 13.2 | 0.83 | 0.95 | 0.44 | −11.9 | −15.7 |
| `h:A@3` | −18.65 | 16.5 | 0.93 | −28.0 | −19.85 | 13.8 | 13.1 | 0.81 | 0.90 | 0.50 | −6.5 | −17.7 |
| `c1:core@4` | −17.24 | 13.0 | 0.98 | −27.8 | −19.28 | 11.1 | 12.6 | 0.85 | 0.98 | 0.42 | −11.5 | −18.4 |

The phone's rung 0 already sat 0.7-1.8 LU over the desktop's (its drum sprites are the top velocity layer); at rung
5 it lands within 0.3 LU of the desktop, so the gate holds the phone against the desktop's rung 0.

## 2. Task 0.3: does the guitar's drive sustain? (research §2.3)

`production.mjs measure --rung 2 --solo guitarL+guitarR` with `driveRange` (the first shaper's input: the peak
50 ms RMS over the median while playing) and the solo crest, varying the pre-drive compressor:

| Variant | `k:B@3` crest | drive range | `c1:core@4` crest | drive range |
|---|---:|---:|---:|---:|
| compressor −18 dB, 2:1 | 11.73 | 4.58 | 11.52 | 2.60 |
| no compressor | 11.71 | 5.12 | 11.43 | 3.24 |
| compressor −30 dB, 4:1, 3 ms | 13.14 | 4.46 | 12.02 | 2.81 |
| no compressor, input 8 (hotter drive) | 11.10 | 4.58 | 11.13 | 2.60 |

**Refuted.** The DI's level at the drive varies only 3-5 dB over a note, and the crest stays 11-13 dB whatever the
compressor or the drive: it comes from the staccato part (chugs and rests) and the cabinet filtering after the
shaper, not from a decaying input. Decision: no guitar compressor (two compressors and 6 ms saved; Bogren's "the more
distortion, the less compression" agrees); `guitar-sustain` became an informational row.

A side finding: a `DynamicsCompressorNode` outputs stereo, so the mono guitar became stereo and its `StereoPanner`
balanced instead of panned (+6 dB). The side's drive input is now an explicit one-channel gain.

## 3. The preset, how it was reached (each step measured, rung 5 unless noted)

| Step | Change | Result |
|---|---|---|
| 1 | first pass from the research's sketch | loudness −14 LU: glue −15 dB and parallel kit −36 dB of reduction (the buses run about +10 dBFS at `mix`) |
| 2 | compressors get an input pad (`inputDb` −12) and the inverse of pad and make-up | glue −3.4 dB, kit −16 dB; guitars 8 LU over the drums |
| 3 | kit +3 dB (a centred panner costs 3 dB on a mono source); room wet 3 (a 0.45 s normalised IR returns about −15 dB); guitars −3 dB | guitars +0.3 LU re drums; PLR still 14-16 dB |
| 4 | probe of §2: guitar compressor off, mono drive input | |
| 5 | album: glue 3:1, 10 ms, 300 ms; drum bus 4:1 at −16; tilt HP 40, low shelf −2.5 at 100, high shelf +3 | PLR 10.8-12.8 |
| 6 | calibrate: output +4.44 → 4.39 dB | loudest case +0.06 LU re rung 0 |
| 7 | drum bus 6:1 at −22, 2 ms; kit +10 dB; hats and cymbals +3 dB; guitars −1 dB | crest 12.1-12.9; width 0.88-0.90 (fail) |
| 8 | hats pan −0.5; doubles ±0.9; guitars +0.5 dB; kit room 0.8; carrier hall +3 dB | all gated rows pass |

Gate at the default rung (`production.mjs check`, 2026-12-01, after the trims): 58 rows, 0 failed, 0 warned. Safety
rows at rungs 1-4 (loudness, limiter, low-band mono, fold-down): pass. Lower rungs do not meet the album's
character rows (PLR 14-16 dB without the drum bus): they are debug overrides.

Output levels (`outputDb`, `calibrate`): rung 1 +0.67, 2 +0.85, 3 +0.80, 4 +2.63, 5 +4.39 dB.

## 4. Performance (humanisation)

Seeded per part, never before a section's first line: kick and bass ±3 ms (the bass follows the kick), snare ±3,
toms ±4, hats and cymbals ±5; drums ±0.5 dB and ±6 cents per hit; guitars left 0-4 ms and right 3-12 ms late, ±0.6 dB,
the right side on the next-nearest root (≤ 3 semitones) or the other round robin. Unison guitar notes: every one
plays a different zone on the two sides, starts ≤ 15 ms apart (`test-worker/studio-production.test.mjs`).

More kick and snare takes (task 2.5): deferred. The pin manifest holds six kick and six snare files and the bank
already plays all twelve; new takes need new pins admitted first.

## 5. Cost (node counts of the production chain; the rung-0 graph is unchanged)

| Rung | Desktop | Phone |
|---|---|---|
| 1 | 10 (5 gains, 5 biquads) | 10 |
| 2 | 70 (24 gains, 25 biquads, 4 shapers, 17 panners) | 69 |
| 3 | 81 (+1 convolver, +1 delay) | 79 (no convolver) |
| 4 | 89 (+2 compressors) | 87 |
| 5 | 92 (3 compressors, 1 convolver, 2 delays, 27 biquads, 4 shapers, 17 panners, 38 gains) | 90 (3 compressors, no convolver, 26 biquads) |

The guitar twins add two shaper chains beside the synth's (which stay for unsampled notes). The bass-tone
measurements put a compressor at about 0.13 % of a desktop core and the whole bass chain at 0.8 %; the album
chain's browser share is the operator's phone check (task 6.1).

## 6. Clicks and dropouts (`audio.detect_glitches`, 16 s renders in `/work/tmp/audio/studio-production/`)

The detector flags strong onsets of the bank itself (peak ratio ≥ 12): the raw `h:A@3` render (rung 0, code
unchanged) has about 100 findings. So each album finding was matched to the nearest sampled note onset (plus the
chain's latency):

| Render | Findings | Nearest onset |
|---|---:|---|
| `k:B@3` raw / album | 0 / 1 | −0.6 ms (a guitar pick attack) |
| `h:A@3` raw / album | ~100 / 9 | +12 ms (drum hits: the kit's two compressor look-aheads) or ±2 ms |
| `c1:core@4` raw / album | 0 / 2 | −2.5, +0.9 ms |
| `c1:core@4` phone album | 6 | (onsets, as desktop) |
| `k:B@3` rung 0 → 5 → 2 → 5 at 4, 8, 12 s | 4 | all inside the first crossfade (4.26-4.31 s), none at 8 or 12 s |

No dropout anywhere. Every album finding is a note onset, not a stage artifact. Two real artifacts were found and
fixed. (1) A crossfade between the direct path and a chain summed a signal with a 6 ms late copy; now every master
path carries one look-ahead. (2) Inserting that delay into a live path jumped the music by 6 ms (peak ratio 91); now
the chain is built as `bank.json` arrives, before the first note, and switches at once. Only a first build in the
middle of music (a console switch from rung 0) still crossfades with a brief 6 ms flam (the four findings).

## 7. Bank and trims

- `web/audio/bank/`: 5 935 568 → 5 940 244 bytes (+4 676: `bank.json` gains `production`; no sprite changed, every
  sprite's sha256 as before). Largest file 779 689 bytes (Cloudflare Pages: 25 MiB per file).
- `web/audio/score/mix-trim.json`: the synth's and rung 0's blocks byte-identical; `bank.rungs["5"]` added (227
  cases; untrimmed top −5.67 LUFS, floor −10.48, so the album's section spread is 4.8 LU against rung 0's 9.0 LU).
