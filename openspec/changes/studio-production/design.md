# Design: studio-production

Research, measurements and sources: `plan/studio-production-research.md` (R below). Line numbers are
`web/audio/demon-score.js` at `game` 820ea9e4.

## 1. Goals and limits

- The sampled score sounds like a band recorded in a room: two guitarists, a kit with width and punch, a shared
  space, a mix that moves together (R§3).
- The operator steers by ear with a ladder, an A/B page and plain words (R§5); every step is measured.
- **Unchanged**: the synth score; the bank at rung 0; the levels against the radio (`mix-balance`); the score files
  and their gates; the voice cap; the bank's byte and decode budgets.
- **Native nodes only** (gain, biquad, wave shaper, compressor, convolver, stereo panner, delay): the offline
  renderer models exactly these, so every stage can be metered and gated (R§6). No AudioWorklet.
- No third-party audio: impulse responses are generated (R§7.2).

## 2. Data: `art/music/bank/production.json`

The chain is data, as the bass's `tone` is. `tools/bank/bank_build.lua` validates it and packs it into `bank.json`
as `production`; the player never hard-codes a frequency. Sketch (values are starting points, tuned in the rounds):

```json
{
  "schema": "demon-attack.bank-production/v1",
  "default": 4,
  "rungs": ["raw", "balanced", "band", "room", "live-room", "album"],
  "seed": 1982,
  "stages": {
    "tilt":   { "from": 1, "highpass": 30, "lowShelf": [120, 0], "highShelf": [6000, 2] },
    "carve":  { "from": 1, "roles": { "organ": [["highpass", 180, -3.01]], "drums.cymbals": { "gainDb": 5 } } },
    "echo":   { "from": 1, "beats": 0.75 },
    "double": { "from": 2, "pan": 0.9, "spreadMs": [0, 12], "velocity": 5, "otherRoot": true },
    "amp":    { "from": 2, "comp": { "threshold": -24, "ratio": 6, "attack": 0.003, "release": 0.1, "knee": 0 },
                "cabLowpass": 7000, "levelDb": 4 },
    "kit":    { "from": 2, "pieces": { "kick": { "keys": [35, 36], "pan": 0, "eq": [["highpass", 35, -3.01], ["peaking", 4000, 1.2, 4]] },
                                       "hats": { "keys": [42, 44, 46], "pan": 0.35, "eq": [["highshelf", 8000, 3]] } } },
    "human":  { "from": 2, "ms": { "kick": 3, "snare": 3, "hats": 6, "cymbals": 6, "bass": 3 } },
    "room":   { "from": 3, "seconds": 0.4, "early": 6, "wet": 0.25, "sends": { "drums": 0.3, "guitarL": 0.12, "guitarR": 0.12 } },
    "hall":   { "from": 3, "predelay": 0.02, "return": [["highpass", 250, -3.01], ["lowpass", 7000, -3.01]] },
    "kitComp":{ "from": 4, "comp": { "threshold": -30, "ratio": 8, "attack": 0.01, "release": 0.12, "knee": 0 }, "blendDb": -8 },
    "glue":   { "from": 4, "comp": { "threshold": -18, "ratio": 2, "attack": 0.03, "release": 0.2, "knee": 0 } }
  },
  "album": { "amp.drive": 1.3, "kitComp.blendDb": -4, "glue.comp.ratio": 3, "room.sends.drums": 0.45 },
  "phone": { "room": false, "amp.comp": false, "double.otherRoot": true }
}
```

`from` is the first rung a stage is active at. `album` and `phone` are overrides by path. The five steering switches
(§7) each turn off a group: guitar double (`double`, `amp`), kit bus (`kit`, `kitComp`), room (`room`, `hall`), glue
(`glue`), tilt (`tilt`, `carve`).

## 3. The graph

Today (R§1): role buses → `out` → the worldized filters → the music bus. The production graph inserts stages at
four places and replaces none of the synth's nodes:

```
sampled drum note ── piece bus (kick | snare | toms | hats | cymbals): EQ, pan ──┬─ delay 6 ms ───────────┐
                                                                                └─ kitComp ─ blend ──────┤→ drums bus
sampled guitar note ── side input ── comp ── [existing drive, cabinet] ── pan ── level ──────────────────→ out
role buses ── room send ── room convolver ── wet ──→ out          role buses ── hall send ── predelay ── hall ── return EQ ──→ out
out' = out ── glue comp ── tilt (30 Hz high-pass, shelves) ── section trim ── worldized ── music bus
```

- **Twin buses for sampled voices.** The bank already gives the sampled bass its own input beside the synth's
  (`sampledBus`, 491; `sampledInput`, 382-388). The same seam carries the sampled guitars and drums into their
  production inputs, so a synth voice (a track the bank does not cover, a zone not decoded yet) keeps its bus.
- **Guitar amp.** The compressor sits before the existing first shaper of each side (457-465). The synth's guitar
  chain is not edited: the sampled side gets a twin chain built from the same function with the data's values.
- **Glue before the trim.** The section trim (361-367) is a gain on `out`. The glue compressor goes before it, so a
  trim never changes how hard the compressor works and a section's character does not depend on its trim.
- **Latency.** Each `DynamicsCompressorNode` delays by 6 ms (R§6). The guitar compressor is in series (the guitars
  play 6 ms late); the kit's is parallel (the dry kit is delayed 6 ms); the glue is in series on everything. To
  keep the band together, the scheduler offsets note start times per role by the role's path latency, measured as
  bass-tone measures the shaper's (`shaperLatency`, 204-221). Roles without a compressor are the reference.
- **Room.** Generated like `reverb()` (413-425): seeded noise with an exponential decay, plus a few discrete early
  reflections in the first 60 ms, different per channel. `normalize` stays on; the return is trimmed by the meter.

## 4. The sampler

- **Double** (`zoneFor`, 753-768; `sampleVoice`, 770-813). For `guitarR` the instrument lookup prefers the
  next-nearest root zone to the one `guitarL` takes for that pitch, and the opposite round robin where there are
  two. The pitch-shift bound stays the recipe's `stretch`; where no second root is in range, the right side keeps
  the nearest root and relies on timing, velocity and detune.
- **Timing and velocity** are applied where a note is scheduled (`scheduleNotes`, 897-923): a hash of the seed, the
  section, the track and the note index gives the offset, so a loop repeats identically, a re-entry is
  deterministic, and the tests can predict every start. Offsets are never negative beyond the look-ahead, and never
  move a note across a bar line that a transition lands on.
- **Drum pieces**: the destination of a sampled drum note is chosen by its MIDI key from `kit.pieces`; a key no
  piece lists goes to the kit's main input.
- **Echo**: `delayTime` follows the entered section's tempo (0.75 beat) on the sampled lead only.
- **More takes** (task 2.5): recipe-only; the builder and the bank format already carry layers and round robins.

## 5. Tiers and cost

Costs from `plan/bass-tone-research.md` §4 (Chrome, percent of one desktop core); the convolver's and the whole
graph's are measured in task 0.4 and this table is then corrected.

| Stage | Desktop | Phone |
|---|---|---|
| tilt, carve, echo | about 10 biquads | the same |
| double, human | no nodes | the same |
| amp | 2 compressors (about 0.26 %) | none until 0.4 shows room; the level and cabinet changes stay |
| kit | 5 piece buses: about 12 biquads, 5 panners | the same, 2 biquads per piece |
| room | 1 short convolver | none: early reflections folded into the hall |
| hall | 1 delay, 2 biquads | the same |
| kitComp | 1 compressor, 1 delay (about 0.15 %) | the same |
| glue | 1 compressor (about 0.13 %) | the same |
| **Added, estimate** | about 1 % plus the convolver | about 0.5 %, no convolver |

The phone budget is "at most the bass chain's cost again" (R§6) until measured. A rung the phone cannot afford
degrades by the `phone` overrides, never by dropping notes.

## 6. Meter and gate

`node tools/mix_meter/production.mjs` (JavaScript because it loads the shipped players, like the rest of
`tools/mix_meter`; `production_meter.lua` stays as the standalone file meter):

- `measure --rung N --cases … [--solo ROLE]`: renders through `page.mjs` and prints loudness (`loudness.mjs`), peak −
  LUFS, crest, left/right correlation, side/mid, correlation below 120 Hz, mono fold-down loss (the loudness of
  (L+R)/2 against the stereo render), and the six band shares.
- `check`: for the band cases (`k:B@3`, `h:A@3`, `c1:core@4`) at the default rung against rung 0: wider, brighter,
  less sub, lower peak − LUFS (the direction gate); low-band correlation 0.9 or more; fold-down loss 3 dB or less;
  loudness within 0.5 LU; limiter reduction 0 dB. Then each figure against `art/music/bank/production-targets.json`
  when task 0.2 has filled it. Until then the target ranges are R§5.3's proposal and only warn.
- `clips --rungs … --lufs L`: the A/B page's clips, level-matched, as `bass_tone.mjs clips` does.
- Runs for minutes: under `forge-guard run --`, like the other meters.

The synth and rung-0 identity is a `test-worker` test, as bass-tone's is.

## 7. Steering surface

- `demonScore` gains `setProduction({ rung, stages })` and reports both in `state`; `demonAudio` bridges it;
  `?prod=<0-5>` and a stored key (`demonAttack.scoreProduction`) follow the bank switch's pattern (61-69, 1113-1120).
- The console's music panel (`lib/widgets/score_listening_panel.dart`) adds a PRODUCTION row under VOICES: the rung
  and five switches (GTR, KIT, ROOM, GLUE, TILT), disabled while the bank is off. It shows the rung's trim offset.
- Switching rebuilds the production graph once and crossfades over 50 ms; voices already sounding finish on the old
  graph.
- The A/B protocol and the vocabulary are R§5.4-§5.5; each round is one entry in
  `plan/render-runs/studio-production.md`.

## 8. Phases

One rung per phase, each shippable behind the switch (the bank itself is still off by default), each ending with a
listening round: 0 baseline and references; 1 balanced; 2 band; 3 room; 4 live room and album; 5 steering surface
(the `?prod` switch lands with phase 1, the panel and page generator before the first round); 6 close.
Phase 2 is the largest audible step (R§3 rows 1-3) and can be heard before any compressor exists.

## 9. Risks

| Risk | Mitigation |
|---|---|
| The operator liked the kit clean (bass-tone round) | every kit stage is parallel or switchable; the round asks before it is default |
| The right guitar's further root sounds pitch-shifted | the shift bound stays the recipe's `stretch`; the solo-guitar A/B is in round 1; fallback is timing and velocity only |
| Timing offsets blur 190 BPM tremolo and blast beats | offsets are per role and bounded; "sloppy" is in the vocabulary; per-section scale in the data |
| Compressor latency drifts between browsers | measured at start, as the shaper's is; the parallel sum is a test |
| The offline compressor is not Chromium's (no knee, no adaptive release) | knee 0 everywhere; a browser capture per rung (task 0.4) |
| Phone CPU | the phone overrides; a real-phone check before the default changes (task 6.1) |
| Targets without read sources | the gate checks direction against rung 0 until references are measured (task 0.2) |
| Trims drift per rung | `mix-trim.json` carries a block per rung, as it does for `bank` |

## 10. Decisions

- **A different recording, not a delayed copy, for the double**: a phone's one speaker sums the sides; two
  recordings add, a delayed copy combs (R§3.1).
- **Biquad cabinet kept**: no admissible cabinet impulse response exists, and a convolver per chain costs most
  (R§7.2, R§6).
- **Parallel, not series, kit compression**: keeps the transients the operator approved.
- **Rungs, not free knobs, as the operator's control**: one audible idea per step; the knobs are for the agent.
- **Humanisation in the player, not in the score**: the MIDI files, their hashes and gates stay as they are, and the
  synth score stays exactly on the grid.
