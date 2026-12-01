# Studio production research: making the sampled score sound like a produced band (`studio-production`)

Operator, 2026-12-01: the `?bank=1` score plays real sampled instruments, but "they lack the production of a studio
and postprocessing". Mixed like the synth score that preceded them, "they do not sound right"; they should sound like
"a real rock band playing live music", rock or metal "properly inspired in the bands that inspired the theme and the
music tracks". The question: what are the steps, and how does the operator steer them without studio knowledge?

This doc answers that. It is research and a plan only: no player or bank code changed. The implementation plan is
`openspec/changes/studio-production/`. It builds on `plan/bass-tone-research.md` (the bass chain),
`plan/render-runs/sample-bank.md` (the bank and its fidelity audit) and `openspec/changes/mix-balance/` (the levels
against the radio), and repeats none of them.

**The short answer.** The bank replaced the *sources* and kept the synth's *mix*: every role level was matched to the
synth's loudness (`art/music/bank/recipe.json` `comment`), and every sampled note runs through the bus the synth
used. A record is made in four further steps that the engine does not do yet, in this order of audible effect:

1. **Performance**: two guitarists, a drummer who never hits twice alike (§3.1, §3.6).
2. **Tone per instrument**: amp and cabinet for the DI guitars, a processed kit, EQ that gives each role its own
   band (§3.1, §3.2, §3.5).
3. **Space**: a room the band stands in, and a hall behind it (§3.3).
4. **Glue**: a little compression and tilt on the whole band so it moves as one (§3.4).

Steering is a five-rung preset ladder, a level-matched A/B page, eight plain words that each map to one knob, and a
meter that says whether a rung moved the numbers the right way (§5).

**Provenance.** Researched on 2026-12-01. The forge proxy still resets every audio-production and reference site
tried with `curl`: soundonsound.com, nailthemix.com, wikipedia.org, izotope.com, audiokinetic.com, itu.int,
tech.ebu.ch, aes.org, openair.hosted.york.ac.uk, freesound.org, library.oapen.org, kerrang.com, loudersound.com and
about fifty more. These answered: github.com, raw.githubusercontent.com, api.github.com, `*.github.io`,
developer.mozilla.org, w3.org, webaudio.github.io, `*.stackexchange.com`, huggingface.co, learn.microsoft.com.
Nothing was routed around the proxy. So:

- the Web Audio facts (§6) and the licence facts (§7) come from pages fetched and read today;
- the measurements (§2) are ours, and each names its tool;
- **every mixing-practice claim and every statement about a band or record is unsourced**: it rests on a search
  snippet, cited as unread, or on the researcher's own judgement, and carries an `UNSOURCED` mark with its row in
  `plan/provenance-audit.md` Part SP. They set the *direction* of each change; the *amount* is set by measurement and
  by the operator's ear (§5), so no decision depends on an unread page being right.

## 1. How the engine routes the bank today

All line numbers are `web/audio/demon-score.js` at `game` 820ea9e4 unless another file is named.

| Stage | What it does | Where |
|---|---|---|
| A sampled note | one `AudioBufferSourceNode` per chord tone, pitched by `playbackRate`, into a per-note gain; level = role level × zone gain × (0.35 + 0.65·velocity) | `sampleVoice`, 770-813; the level at 799 |
| Velocity layer, round robin | the nearest velocity layer, then a counter per instrument, root and layer | `zoneFor`, 753-768 |
| Palm mute | a per-note 1.8 kHz low-pass when a guitar note's velocity is 92 or less | 783 |
| Drums bus | one gain (0.9), dry, plus a 0.1 send to the room. Kick, snare, toms and cymbals share it | 444 |
| Sampled bass | its own clean bus into the `classic` tone chain (compressor, split, drive, cabinet biquads) | 452-454, `bassTone` 142-202, `installTone` 817-827 |
| Rhythm guitars | per side: high-pass 110 Hz, gain 3.2, tanh drive (5.5 left, 6.2 right), gain 0.9, tanh 2.2, a cabinet of four biquads (high-pass 80 Hz, −5 dB at 400 Hz, +4 dB presence at 2.4 or 2.9 kHz, low-pass 5.5 kHz), pan ±0.65, gain 0.42, a 0.06 room send | 457-467 |
| Lead | gain 2, tanh 3, +3 dB at 1.8 kHz, low-pass 5.2 kHz, a 0.3 s feedback echo, a 0.22 room send | 469-478 |
| Organ, brass, choir, strings | one `pad` bus, gain 0.5, dry plus a 0.45 room send | 480, the role map at 487-489 |
| Clean guitar, ukulele; timpani, bells; grunts | `clean` (0.5, send 0.35), `perc` (0.7, send 0.3), `voice` (0.8, send 0.18) | 481-485 |
| The room | one `ConvolverNode` for everything: stereo noise with an exponential decay, 1.7 s (1.1 s on phones), return gain 0.32, no pre-delay, no filter on the return | `reverb` 413-425, 439-441 |
| Music output | `out` (the section trim), the worldized band-pass, then demon-audio's music bus | 427-438 |
| Master | music level −14 dB at Full, master 0.65, then a safety limiter (−1.5 dB, 20:1, 2 ms attack) | `web/audio/demon-audio.js` 32, 43, 121-130 |
| The score's performance | every note sits exactly on the grid; velocity gets ±4 of seeded jitter | `tools/score/arrange.lua` 165-171 |

Six facts follow from the table and decide most of §3:

- **The two rhythm guitars are one performance.** `guitarL` and `guitarR` are separate score tracks, but both play
  the same instrument (`gtr-stac` / `gtr-sus`, `art/music/bank/recipe.json`), the same zone for a given pitch, at the
  same instant. They differ by ±7 cents, one extra chord tone on the right, and a slightly different drive curve. The
  sustains have one round robin, so nothing else can differ.
- **The guitars are DI recordings of hollow-body guitars** (`plan/sample-bank-pins.md` §3, §7), sent through the amp
  that was voiced for a sawtooth oscillator. A plucked string decays; an oscillator does not. The drive stage
  therefore saturates on each attack and falls out of saturation as the note decays (§2.2 measures the result).
- **The kit is one mono point.** Every piece shares one bus with no pan, no EQ and no compression. The cymbals are
  stereo files; nothing else in the kit has width.
- **There is one space**, and it is a long one. A 1.7 s tail with no pre-delay is a hall. No short room puts the band
  in one place, and the kit sends least to it (0.1).
- **Nothing acts on the band as a whole.** Between the role buses and the master there is only gain. The limiter is a
  safety stage and never reduces gain on the score (`plan/render-runs/sample-bank.md` §9.6; confirmed in §2.1).
- **The lead's echo is 0.3 s at every tempo** (474). A dotted eighth is 0.3 s only at 150 BPM (The Hollow). At 160,
  170, 180 and 190 BPM it would be 0.281, 0.265, 0.25 and 0.237 s, so in four sectors of five the echo is off the grid.

## 2. What the bank mix measures today

Rendered offline through the shipped players on 2026-12-01, `game` 820ea9e4, desktop tier, Full music, each mode with
its own trims, 12 s per case with the first 1.5 s skipped:

```sh
forge-guard run -- node tools/mix_meter/bank_fidelity.mjs render --mode bank --cases k:B@3,c1:core@4 \
  --solo all --seconds 12 --out DIR        # also --solo drums, guitarL+guitarR, bass; and --mode synth
lua tools/mix_meter/production_meter.lua DIR/*.f32
```

`k:B@3` is Krybor's B section at tier 3 (the most-played band texture) and `c1:core@4` the tour-1 carrier core at tier
4 (the densest). The numbers are rendered estimates (the offline renderer's fidelity notes are at the top of
`tools/mix_meter/offline-audio.mjs`). The renders stay in `~/.cache`, never in the repo.

### 2.1 Loudness, peaks and the limiter (`bank_fidelity.mjs`)

| Case | Mode, solo | LUFS | Peak dBFS | Peak − LUFS | Limiter |
|---|---|---:|---:|---:|---|
| `k:B@3` | synth, all | −19.58 | −6.41 | 13.2 | never reduces |
| `k:B@3` | bank, all | −19.46 | −4.43 | 15.0 | never reduces |
| `k:B@3` | bank, drums | −24.31 | −6.83 | 17.5 | |
| `k:B@3` | bank, both rhythm guitars | −26.73 | −17.95 | 8.8 | |
| `k:B@3` | bank, bass | −25.95 | −16.27 | 9.7 | |
| `c1:core@4` | synth, all | −18.97 | −7.61 | 11.4 | never reduces |
| `c1:core@4` | bank, all | −19.04 | −3.93 | 15.1 | never reduces |
| `c1:core@4` | bank, drums | −21.75 | −4.92 | 16.8 | |
| `c1:core@4` | bank, both rhythm guitars | −28.20 | −19.24 | 9.0 | |
| `c1:core@4` | bank, bass | −28.11 | −18.09 | 10.0 | |

### 2.2 Crest, width and spectrum (`production_meter.lua`)

Band figures are the share of the mid (L+R) signal's energy, in dB relative to the six bands' sum. Crest is the median
over 400 ms windows. Correlation is between left and right (1 is mono); side/mid is the energy of L−R over L+R.

| Case | Crest dB | Corr | Side/mid dB | 20-60 Hz | 60-250 | 250-500 | 0.5-2 k | 2-5 k | 5-12 k |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `k:B@3` synth, all | 12.1 | 0.93 | −14.3 | −4.9 | −3.4 | −14.3 | −9.8 | −13.4 | −15.8 |
| `k:B@3` bank, all | 15.2 | 0.95 | −15.7 | −6.2 | −3.5 | −12.3 | −6.8 | −13.4 | −25.2 |
| `k:B@3` bank, drums | 16.6 | 1.00 | −29.0 | −3.1 | −3.2 | −18.1 | −19.0 | −27.0 | −31.6 |
| `k:B@3` bank, guitars | 11.5 | 0.63 | −6.4 | −22.2 | −2.5 | −10.6 | −6.0 | −10.4 | −22.1 |
| `k:B@3` bank, bass | 11.0 | 1.00 | (mono) | −13.7 | −2.9 | −11.6 | −4.6 | −15.8 | −33.3 |
| `c1:core@4` synth, all | 12.5 | 0.95 | −15.6 | −4.5 | −3.6 | −15.3 | −10.4 | −13.5 | −14.0 |
| `c1:core@4` bank, all | 14.0 | 0.97 | −18.5 | −5.0 | −3.2 | −13.7 | −8.8 | −16.1 | −26.8 |
| `c1:core@4` bank, drums | 13.5 | 0.99 | −25.0 | −3.3 | −3.1 | −17.5 | −18.3 | −25.2 | −30.9 |
| `c1:core@4` bank, guitars | 11.4 | 0.71 | −7.6 | −20.9 | −1.8 | −10.9 | −7.7 | −11.2 | −21.3 |
| `c1:core@4` bank, bass | 11.1 | 1.00 | (mono) | −16.0 | −3.1 | −10.9 | −4.2 | −16.3 | −34.4 |

### 2.3 What the numbers say

- **The mix is nearly mono.** Left and right correlate at 0.95-0.97, and the side signal sits 16-18 dB under the
  mid. The guitars alone reach only 0.63-0.71: two copies of one take, panned ±0.65, cannot go further.
- **The rhythm guitars are the quietest part of the band**: 2.4 LU under the drums in `k:B@3` and 6.5 LU under them
  in the carrier core, level with the bass. The levels were matched to the synth's, where the same was true.
- **The top octave is missing.** The bank mix carries 9-13 dB less energy at 5-12 kHz than the synth mix of the same
  section (−25 to −27 dB against −14 to −16 dB). The kit contributes almost nothing there (−31 dB): the cymbals and
  hats are cut 8-12 dB in the recipe (`gainDb`), and the guitars' cabinet closes at 5.5 kHz.
- **The kit is nearly all kick.** 97 % of its energy is below 250 Hz, and its 2-5 kHz band, where a snare cracks and a
  kick clicks, is at −25 to −27 dB.
- **There is a lot of sub.** 20-60 Hz holds −5 to −6 dB of the mix, mostly the kick. A phone speaker reproduces none
  of it, and it uses the headroom everything else needs.
- **The peaks are 2-4 dB sharper than the synth's at the same loudness** (peak − LUFS 15 dB against 11-13 dB), and
  nothing rounds them: this is the measurable half of "no production".
- **The guitars do not sustain.** After two drive stages their crest is still 11.5 dB. A saturated amp holds a chord
  at a nearly constant level; ours follows the DI's decay. This reading is our interpretation of the crest figure;
  task 0.3 of the change probes the drive stage's input level over a note to confirm it.

## 3. What is missing, per role, ranked

Impact is the researcher's judgement of how much closer one change brings the bank to "a band on a record", given
§2. CPU is in percent of one desktop core, from the costs measured for the bass chain in Chrome
(`plan/bass-tone-research.md` §4: a compressor 0.13 %, one guitar bus with two 4x shapers 0.5 %, the whole bass chain
0.8 %); a phone core may be 3-5 times slower. The convolver's cost is not measured yet (task 0.4).

| # | Change | Role | Impact | Added CPU | Bank bytes |
|---|---|---|---|---|---|
| 1 | A real double: a different recording, timing and velocity per side; wider pans | rhythm guitars | very high | none | none |
| 2 | An amp that suits a DI: level control before the drive, then cabinet; guitars up in the balance | rhythm guitars | very high | +1 compressor per side, about 0.3 % | none |
| 3 | Kit sub-buses: kick, snare, toms, cymbals, each with its EQ and pan; cymbals and hats up | drums | high | about 12 biquads, 6 panners, under 0.2 % | none |
| 4 | Parallel compression on the kit | drums | high | 1 compressor and a delay, about 0.15 % | none |
| 5 | Two spaces: a short drum-and-band room and the hall; pre-delay; filtered returns | all | high | +1 short convolver (desktop), unmeasured | none (generated) |
| 6 | Band glue: a gentle compressor and a tilt EQ on the score's output; a 30 Hz high-pass | all | medium to high | 1 compressor, 3 biquads, about 0.2 % | none |
| 7 | EQ carving: pads and organ high-passed, a slot per role | pads, lead, bass | medium | about 8 biquads | none |
| 8 | Humanised timing; more round robins and velocity layers on kick, snare and guitar staccato | drums, guitars | medium, high at 16th-note double kick | none | up to the bank's budget |
| 9 | The lead's echo on the tempo | lead | low to medium | none | none |
| 10 | Tape or console saturation on the output | all | low | a 2x or 4x shaper, 0.25 % or more | none |
| 11 | A cabinet impulse response instead of biquads | guitars, bass | low to medium | +1 convolver per chain, unmeasured | a few kB (generated) |

Rows 1-9 fit native nodes the engine already uses. Rows 10 and 11 are deferred: they cost the most for the least, and
row 11 has no admissible third-party source (§7.2).

### 3.1 Rhythm guitars: two players, and an amp for a DI

On a rock or metal record each rhythm guitar part is played twice and the two takes are panned to opposite sides; the
small differences between the takes are what make the width, and a copied take makes none. Engineers add a second
pair behind the first for a thicker wall, high-pass the guitars at about 80-120 Hz to leave the low end to the bass
and kick, and roll off the fizz at the top. `[UNSOURCED: plan/provenance-audit.md#sp-double-track]`
[source: Joey Sturgis Tones, "Why Do Rhythm Guitars Get Double Tracked?", https://joeysturgistones.com/blogs/learn/why-do-rhythm-guitars-get-double-tracked, unread: snippet only]
[source: Nail The Mix, "How To Quad Track Guitars for a Massive Metal Tone", https://www.nailthemix.com/quad-tracking-guitars, unread: snippet only]
[source: Mark Mynett/Sound On Sound, "Making Modern Metal, Part 3", https://www.soundonsound.com/techniques/making-modern-metal-part-3, unread: snippet only]
The one answer on the question that could be read says hard against half panning is a matter of taste, and nothing
more. [source: "Mark"/Sound Design Stack Exchange, "Is hard panning the best practise when double tracking?", https://sound.stackexchange.com/questions/46480/is-hard-panning-the-best-practise-when-double-tracking, read 2026-12-01]

What the sampler can do, without a second library:

- **A different recording per side.** The guitar zones are sampled every minor third. For any pitch, the left side
  plays the nearest root and the right side the next nearest (one to three semitones further, a different string
  recording at a different `playbackRate`). The two sides then share no waveform. Where the staccato has two round
  robins, the sides take opposite ones.
- **A different moment per side.** A seeded offset per note and side, a few milliseconds (start with 0-12 ms, the
  right side never equal to the left), and a velocity offset of a few steps. This is the "second player", and it is
  free: the scheduler already places every note at a time.
- **Wider pans**: ±0.85 to ±1 instead of ±0.65.
- **Why not a delayed copy** (the Haas trick): a phone's single speaker sums left and right. Two different recordings
  sum as two guitars. One recording and its delayed copy sum to a comb filter. This is the researcher's reasoning, not
  a sourced claim; the meter's mono fold-down figure (§5.3) checks it.

The amp. A DI needs its level held up before the drive so that the chord stays saturated while the string decays:
a compressor ahead of the first shaper (the bass chain does the same, `bassTone` 156), then the existing two stages.
The cabinet stays biquads (§3 row 11), with the low-pass opened from 5.5 kHz toward 6.5-7.5 kHz to give back some of
the missing top, and the guitars come up in the balance until they sit with the kit, not under it.

### 3.2 Drums: a kit, not a point

A produced kit is treated per piece and then as a whole: EQ per drum, the pieces panned across the stage, the whole
kit sent to a compressor that is blended back under the dry kit ("parallel" or "New York" compression, which keeps
the transients and lifts everything between them), and room microphones, themselves compressed, for size.
`[UNSOURCED: plan/provenance-audit.md#sp-drum-bus]`
[source: Nail The Mix, "Mixing Metal Drums: Parallel compression", https://www.nailthemix.com/?p=10065, unread: snippet only]
[source: Reverb, "How to Make Your Drum Tracks Snap with Two-Stage Parallel Compression", https://reverb.com/news/how-to-make-drum-tracks-snap-two-stage-parallel-compression, unread: snippet only]
[source: MusicRadar, "How to use parallel 'New York'-style compression", https://www.musicradar.com/how-to/parallel-compression, unread: snippet only]
Read: a parallel compressor is the same thing as a compressor's dry/wet control, but as a send it can take several
tracks, be filtered on the way in, and be balanced with a fader.
[source: "Jae" and others/Sound Design Stack Exchange, "What is difference between parallel compression and dry/wet knob on compressor?", https://sound.stackexchange.com/questions/22043/what-is-difference-between-parallel-compression-and-dry-wet-knob-on-compressor, read 2026-12-01]

For the engine:

- **Sub-buses by MIDI key** (the bank's drum zones already carry their keys): kick, snare, toms, hats, cymbals.
  Each gets a pan (the snare and kick centred; the hats, toms and cymbals spread) and one to three biquads: the kick a
  high-pass near 35 Hz and a click boost at 3-5 kHz, the snare body and crack, an air shelf on the cymbals.
- **Cymbals and hats up**: the recipe's −8 to −12 dB cuts were set against the synth's noise cymbals.
- **A parallel compressor** on a send from the kit. `DynamicsCompressorNode` delays its signal by 6 ms (§6), so the
  dry kit takes a 6 ms `DelayNode` to stay in phase with it, and the scheduler starts drum notes 6 ms early so the kit
  stays on the beat.
- **A short room** on the kit (§3.3), where the kit today sends least.

The bass-tone round left the kit clean because the operator heard it as fine clean and a compressor "would flatten
exactly that" (`plan/bass-tone-research.md` §5). That concern is why this is a parallel stage with the dry kit
untouched, and why it is its own switch on the A/B page (§5.4).

### 3.3 Space: a room for the band, a hall behind it

A band that "plays live" is heard in one room: short, early, the same for everyone. The orchestra, choir and organ
sit in a larger space behind it. Today everything shares one 1.7 s tail, and the kit and guitars barely enter it.
This is the researcher's judgement of what "dry" will mean here; no source was read for it.
`[UNSOURCED: plan/provenance-audit.md#sp-two-spaces]`

- **The room**: a second, short impulse response (0.25-0.5 s, with a few early reflections), fed mainly by the kit,
  then the guitars and bass grind a little. Generated in the engine, as the hall is today (`reverb`, 413-425), so
  there is no file and no licence.
- **The hall**: the existing convolver, with a pre-delay of 15-30 ms (a `DelayNode` before it) so the dry sound stays
  in front, and a band-limited return (a high-pass near 250 Hz, a low-pass near 7 kHz) so the tail adds no mud or
  hiss.
- **Phones** keep one convolver: the hall shortened as now, with the early reflections folded into its first 60 ms.

### 3.4 Glue and tone on the whole band

A mix bus compressor a few dB deep, with a slow attack, makes separate tracks move together, and a final EQ sets the
overall tilt. `[UNSOURCED: plan/provenance-audit.md#sp-bus-glue]` (the researcher's knowledge; no page was read or
seen as a snippet for this claim.) For the engine: one `DynamicsCompressorNode` on the score's `out`, before the
section trim, with a ratio near 2:1, an attack of 30 ms and 1-3 dB of reduction on the loudest sections; a high-pass at
30 Hz; a low shelf and a high shelf for tilt. Its target is §2's peak − LUFS and crest figures, which should come
down toward the synth's, not below them.

**Loudness does not change.** The music's level against the radio is `mix-balance`'s (Full is −14 dB, the loudest
section 2.5 LU under the radio), and the per-section trims are regenerated after any change to the chain
(`tools/mix_meter/trim.mjs`). Guidance for a whole game's loudness, about −24 LUFS on consoles and −18 LUFS on
portable devices, each ±2 LU, exists but could not be read.
`[UNSOURCED: plan/provenance-audit.md#sp-game-loudness]`
[source: Audiokinetic, "Mastering a Game with Wwise, Part 1", https://audiokinetic.com/en/mastering-a-game-with-wwise-part1, unread: snippet only]
[source: ITU-R, "Report BS.2434-0", https://www.itu.int/dms_pub/itu-r/opb/rep/R-REP-BS.2434-2018-PDF-E.pdf, unread: snippet only]
A whole-run loudness figure (music, effects and radio together over a played run) has never been measured here; it is
an open question (§8), not part of this change.

### 3.5 Carving

Each role gets a band it owns, and gives up the others': the pads and organ high-passed at 150-250 Hz (they share the
`pad` bus and its level today), the guitars' high-pass kept at 80-110 Hz, the bass's grind left at 0.7-2 kHz as
bass-tone set it, the lead's presence above the rhythm guitars'. Mynett's framing is that clarity is a condition of
heaviness: without it the energy turns to mush. `[UNSOURCED: plan/provenance-audit.md#sp-clarity]`
[source: Mark Mynett, "Metal Music Manual" (Routledge, 2017), https://www.routledge.com/Metal-Music-Manual-Producing-Engineering-Mixing-and-Mastering-Contemporary/Mynett/p/book/9781138809314, unread: snippet only]
The chain per role is data, as the bass's `tone` already is (`art/music/bank/recipe.json` `roles.bass.tone`).

### 3.6 Performance

Every note is on the grid (§1). At 170-190 BPM with sixteenth-note double kick, one kick sample per velocity layer at
a perfectly even spacing is the "machine gun" a listener hears as a drum machine. This is the researcher's judgement;
no source was read. `[UNSOURCED: plan/provenance-audit.md#sp-machine-gun]`

- **Timing**: a seeded offset per note at schedule time, by role (kick and snare ±2-4 ms, hats and cymbals ±4-8 ms,
  guitars as §3.1, bass with the kick). Applied in the player, so the score files and their gates do not change.
- **Round robins and layers**: the bank ships two velocity layers and one or two round robins per drum. Big Rusty
  Drums holds far more takes than the 48 the bank cuts (4,872 files at the pin, `plan/sample-bank-pins.md` §1). Kick and snare first, within the bank's byte and decode
  budgets; the phone tier keeps what it has.

## 4. The reference sound

### 4.1 What the repo says inspired the music

The project's rule has been to name no band: "original music only, never imitating an existing song, band, game or
soundtrack, and no prompt names one" (`plan/style-guide.md`, "Current music score and playback"). The style guide and
`plan/campaign-composition.md` name genre traits per sector, and one band appears once: DragonForce, for pacing,
virtuosity and long crescendos (`openspec/changes/battle-metal-radio-rework/design.md`, "Approved direction", itself unsourced:
`plan/provenance-audit.md#C-08`). **So the repo cannot answer "which bands" beyond that.** The table's last column is
the researcher's proposal of records in each sector's stated genre, for the operator to confirm or replace (§8). They
are for listening comparison and measurement only (§4.3).

| Song | Genre in the style guide | Tempo, key | Proposed reference records (to confirm) |
|---|---|---|---|
| Krybor (`k`) | fast battle-punk metal: skank beat, downpicked E5 | 170, E minor | Motörhead, "Ace of Spades" (1980); Metallica, "Kill 'Em All" (1983) |
| Ringfall (`r`) | melodic power metal: gallop chords, twin leads in thirds | 160, D major | Helloween, "Keeper of the Seven Keys, Part II" (1988); Iron Maiden, "Powerslave" (1984); DragonForce, "Inhuman Rampage" (2006) |
| Ember Moon (`e`) | heavy galloping battle metal, war-march toms | 180, E minor | Iron Maiden, "Piece of Mind" (1983); Amon Amarth, "Twilight of the Thunder God" (2008) |
| The Hollow (`h`) | epic doom-battle: drop-C crawl, tolling bells | 150, C minor | Candlemass, "Nightfall" (1987); Black Sabbath, "Heaven and Hell" (1980) |
| Carrier (`c1`-`c5`) | blackened battle and death metal: tremolo, blast beats, organ, choir | 190, F minor | Dimmu Borgir, "Death Cult Armageddon" (2003); Emperor, "Anthems to the Welkin at Dusk" (1997) |
| Arrivals, outros, travel | symphonic metal: choir, strings, orchestral hits | the sector's | Nightwish, "Once" (2004); Blind Guardian, "Nightfall in Middle-Earth" (1998) |
| Fleet march, defeat | battle-metal march; dark symphonic march | 120 | Turisas, "Battle Metal" (2004) |

### 4.2 Production signatures

None of this could be read; every line is the researcher's knowledge or a snippet, marked as such.
`[UNSOURCED: plan/provenance-audit.md#sp-signatures]`

- **The 1980s "band in a room" sound** (Iron Maiden and Black Sabbath with Martin Birch; early Motörhead and
  Metallica): one guitar per side, mid-forward and not scooped; an audible, clanking bass; natural drums with real
  room around them; moderate compression, so the kit breathes. Snippets describe Birch's approach as midrange-forward
  and favouring the guitars, and a forum thread reports a close and a room microphone on the guitars.
  [source: Kerrang!, "How Martin Birch captured the magic of heavy metal", https://www.kerrang.com/how-martin-birch-captured-the-magic-of-heavy-metal, unread: snippet only]
  [source: Ultimate Metal forum, "IRON MAIDEN - Martin Birch guitars mixing technique", https://ultimatemetal.com/threads/iron-maiden-martin-birch-guitars-mixing-technique.1693719, unread: snippet only]
- **The modern "tight and huge" sound** (Andy Sneap; Jens Bogren on Amon Amarth; DragonForce): quad-tracked,
  surgically equalised guitars; a kit built on layered, sample-reinforced kick and snare; everything controlled and
  loud. Snippets: Bogren starts a mix from a punchy kit and blends several snare layers; Sneap controls the rhythm
  guitar bus with a multiband compressor.
  [source: Nail The Mix, "How Jens Bogren Mixes Modern Metal", https://nailthemix.com/jens-bogren, unread: snippet only]
  [source: Nail The Mix, "Jens Bogren's Snare Blending Techniques for Massive Amon Amarth Drums", https://www.nailthemix.com/?p=9188, unread: snippet only]
  [source: Nail The Mix, "The Andy Sneap Sound: Deconstructing His Iconic Metal Mixes", https://www.nailthemix.com/?p=11586, unread: snippet only]
- **Doom** (Candlemass, Sabbath): slower, so longer reverb and more room on the kit; thicker low mids on the guitars.
- **Symphonic and blackened** (Nightwish, Dimmu Borgir): the orchestra, choir and organ in a large hall behind a
  tight, dry band; tremolo guitars wide and bright; fast kicks kept short and clicky so they stay separate.

The operator's words, "a real rock band playing live music", point at the first signature. The ladder (§5.2) makes
it the default target (rung 4, "live room") and keeps the second as the rung above it (rung 5, "album").

### 4.3 How references may be used

- **Never copied, never shipped, never committed.** No audio of a commercial recording enters the repo, the bank, a
  render, or a published page.
- **Listening**: the operator plays a reference on their own system beside the A/B page.
- **Measuring**: the operator's own copy, on the host, through the same meter (§5.3). Only the numbers enter the
  repo, with the record's name and the date. The host's `audio.separate` (Demucs) can split a reference into drums,
  bass and other for per-role figures; its licence is acknowledged for this project for analysis and reference only,
  separated audio never ships (`openspec/specs/third-party-licence-demucs-weights-unstated/spec.md`), and its first
  run asks the operator for a download consent.

## 5. Steering: how the operator directs the production

### 5.1 The principle

The operator should never need to name a compressor. They hear two versions at the same loudness, say which is better
and one or two plain words about what is still wrong; each word moves one knob one step; the meter confirms the move.

### 5.2 The preset ladder

Each rung adds one layer of §3 to the rung below, so a step up the ladder is one audible idea. The ladder is data
(`art/music/bank/production.json`, packed into `bank.json` by the bank builder), and the player takes a rung number.

| Rung | Name | Adds | What it should sound like |
|---|---|---|---|
| 0 | raw | nothing: today's bank | the instruments, each alone |
| 1 | balanced | levels, carving, sub control, the echo on the tempo, cymbals up (§3.5, rows 3 partly, 7, 9) | clearer, brighter, same band |
| 2 | band | the double-tracked guitars and their amp, the kit's sub-buses and pans, humanised timing (rows 1-3, 8) | two guitarists and a drummer |
| 3 | room | the room, the hall's pre-delay and filtered return (row 5) | the band in one place |
| 4 | live room | parallel kit compression, the band glue and tilt (rows 4, 6) | a band recorded live: the default target |
| 5 | album | more drive, more compression, more room on the kit | a modern studio record |

The phone tier maps each rung to what it can afford (§6): rungs 3-5 without the second convolver and with one
guitar compressor fewer.

### 5.3 Measurable targets

`tools/mix_meter` gains a `production` command: it renders each case through the shipped players at a rung and
prints the figures of §2 plus a low-band correlation and a mono fold-down loss, for the full mix and per solo role.
`production_meter.lua` (this branch) is its prototype.

The "target" column is a **starting proposal from the researcher's judgement and §2's gaps, not a sourced standard**.
`[UNSOURCED: plan/provenance-audit.md#sp-targets]` Task 0.2 replaces it with ranges measured from the references
the operator confirms; until then the gate only checks the *direction* of each rung against rung 0.

| Figure | Scope | Today (bank) | Target, rung 4 | Why |
|---|---|---|---|---|
| Integrated loudness | full mix | −19.0 to −19.5 LUFS | unchanged (`mix-balance`) | level is not production |
| Peak − LUFS | full mix | 15 dB | 11-13 dB | the peaks rounded, not flattened; the synth is 11-13 |
| Crest, 400 ms median | full mix | 14-15 dB | 10-13 dB | the same |
| Left/right correlation | full mix, band sections | 0.95-0.97 | 0.5-0.8 | two guitars, a spread kit |
| Side/mid | full mix | −16 to −18 dB | −12 to −7 dB | width without losing the centre |
| Correlation below 120 Hz | full mix | not measured | 0.9 or more | kick and bass stay centred |
| Mono fold-down loss | full mix | not measured | 3 dB or less | phones have one speaker |
| 5-12 kHz share | full mix | −25 to −27 dB | −19 to −15 dB | the synth is −14 to −16 |
| 20-60 Hz share | full mix | −5 to −6 dB | −9 dB or less | headroom; phones cannot play it |
| Guitars against drums | solo LUFS | −2.4 to −6.5 LU | −1 to +2 LU | the guitars are the wall |
| Guitar left/right correlation | solo | 0.63-0.71 | 0.3 or less | two takes |
| Guitar crest | solo | 11.5 dB | 6-9 dB | a saturated amp sustains |
| Drums 2-5 kHz share | solo | −25 to −27 dB | −18 to −12 dB | snare crack, kick click |
| Drums 5-12 kHz share | solo | −31 dB | −22 to −16 dB | cymbals |
| Limiter gain reduction | master | 0 dB | 0 dB | the limiter stays a safety stage |
| Voices, CPU | runtime | within the cap | within the cap; phone budget in §6 | |

### 5.4 The A/B protocol

One round, about ten minutes of the operator's time:

1. **The page.** An A/B page (a private artifact, built as the bank and bass pages were: clips rendered offline
   through the shipped players, `plan/render-runs/sample-bank.md` §7 and §9.8). Four sections: `k:A@1` (calm),
   `k:B@3` (band), `h:A@3` (doom, slow), `c1:core@4` (densest). For each, the rungs under review, **all matched to
   the same loudness** (a louder clip always sounds better, so an unmatched comparison steers toward loud, not good).
2. **Blind first.** The clips carry letters, not rung names; the key is at the bottom of the page.
3. **The operator answers three things per section**: the best letter; at most two words from §5.5 about what is
   still wrong with it; optionally which reference record it should sit nearer to.
4. **The agent maps each word to one knob, one step** (§5.5), re-renders, checks the meter moved the right way, and
   logs the round in `plan/render-runs/studio-production.md`: the words, the knobs, the before and after figures.
5. **Per-stage switches** on the same page for a second look: the winning rung with one stage off at a time
   (doubles, kit bus, room, glue, tilt). A stage nobody can hear is removed: it costs CPU.
6. **In the game.** The console's music panel (`lib/widgets/score_listening_panel.dart`, where the VOICES switch is)
   gains a PRODUCTION row: the rung (0-5), and the five stage switches. `?prod=<rung>` sets the rung from the URL, as
   `?bank=1` does the bank. Changes apply from the next scheduled note, as the bank switch does, so the A/B is
   instant while a section loops. The panel shows the rung's measured loudness offset so the comparison stays level.

### 5.5 The vocabulary: one word, one knob

| The operator says | It usually means | The knob (one step) |
|---|---|---|
| dry, close, "in a box with no air" | too little space | room send +2 dB; if still dry, hall return +1.5 dB |
| washy, far, distant, blurry | too much space, or no pre-delay | hall return −2 dB; pre-delay +10 ms |
| boxy, cardboard, honky | too much at 300-600 Hz | −2 dB at 400 Hz on the named role, else on the output |
| muddy, boomy, woolly | too much at 100-300 Hz, or sub | pads' and guitars' high-pass up a third of an octave; kick 20-60 Hz −2 dB |
| thin, weak, no weight | too little at 60-250 Hz | bass low band +1.5 dB; guitars' high-pass down |
| harsh, fizzy, piercing | too much at 2.5-6 kHz | guitar cabinet low-pass −500 Hz; presence −1.5 dB; cymbals −1.5 dB |
| dull, muffled, "under a blanket" | too little above 5 kHz | output high shelf +1.5 dB; cymbals +2 dB; cabinet low-pass +500 Hz |
| small, narrow, "in the middle" | too little width | guitar pans out; the right side's timing offset +3 ms; kit spread up |
| soft drums, no punch | transients lost or drums low | parallel blend +2 dB; kick click +2 dB; snare +1.5 dB |
| robotic, machine-gun, drum machine | no performance | timing spread up; more round robins on the named drum |
| sloppy, flammy | too much timing spread | timing spread down |
| squashed, flat, pumping, tiring | too much compression | glue ratio or blend one step down |
| buzzy, "still a synth", plastic guitars | wrong drive or cabinet | drive −1; pre-drive compression up; cabinet presence moved |
| guitars buried / drums buried / bass gone | balance | that role +1.5 dB (and the trims regenerated) |
| too loud, too quiet against the radio | level, not production | `mix-balance`'s music level, not this change |

Words outside the table are welcome; the agent asks one question ("more like A or B?") rather than guessing twice.

## 6. Web Audio constraints (read sources)

- **Cost order.** Spotify's benchmark finds "the most expensive node types are CompressorNode and the nodes involving
  FFT; WaveShaperNode, ConvolverNode and PannerNode, with variations across browsers".
  [source: Spotify, "web-audio-bench" README, https://raw.githubusercontent.com/spotify/web-audio-bench/master/README.md, read 2026-12-01]
  So: few compressors (four are proposed: one per guitar side, the kit's, the band's; the bass has one already), one
  added convolver on desktops only, `StereoPannerNode` (as the engine uses now) and never `PannerNode`.
- **ConvolverNode** takes a mono, stereo or four-channel buffer, and `normalize` scales the impulse response by an
  equal-power normalisation when the buffer is set. A generated room and hall therefore need no gain calibration of
  their own, but their loudness changes when their length changes: the returns are trimmed by the meter.
  [source: MDN, "ConvolverNode", https://raw.githubusercontent.com/mdn/content/main/files/en-us/web/api/convolvernode/index.md, read 2026-12-01]
- **DynamicsCompressorNode**: 6 ms of look-ahead, an automatic make-up gain, two channels at most
  (`plan/bass-tone-research.md` §3, read there on 2026-11-18 from the W3C spec and Chromium's source). A parallel
  path must delay its dry side by the same 6 ms (§3.2).
- **AudioWorklet** would allow a custom compressor, transient shaper or tape stage. It runs custom scripts on the
  audio thread and requires a secure context.
  [source: MDN, "AudioWorklet", https://raw.githubusercontent.com/mdn/content/main/files/en-us/web/api/audioworklet/index.md, read 2026-12-01]
  It is **not proposed**: the offline renderer implements native nodes only (`tools/mix_meter/offline-audio.mjs`
  lists gain, oscillator, buffer source, biquad, wave shaper, convolver, panner, delay and compressor), so a worklet
  stage could be neither metered nor gated, and it would be a second code path to keep alive on phones.
- **The render quantum is 128 frames** by default, so any feedback loop needs at least that delay; the proposal has
  no loops beyond the lead's existing echo.
  [source: W3C Audio WG, "Web Audio API" (index.bs), https://raw.githubusercontent.com/WebAudio/web-audio-api/main/index.bs, read 2026-12-01]
- **The offline renderer's limits** matter for the gate: its compressor is a hard-knee peak limiter model with
  Chromium's make-up gain, and its wave shaper ignores `oversample` (the file's own fidelity notes). Compressors in
  this change use knee 0, as the bass chain does, so the browser and the meter agree; the final check of each rung is
  a browser capture (task 0.4), as bass-tone measured its latency.
- **Phone budget** (to confirm by measurement, task 0.4): at most the bass chain's cost again. That allows the kit's
  compressor and the band's, the sub-bus biquads and panners, and no second convolver; the guitars' compressors only
  if the capture shows room. `phoneClass()` (238-245) already selects the tier.

## 7. Local tools and impulse responses

### 7.1 Host tools (checked on 2026-12-01 by their schemas; none was run)

| Tool | What it offers | Use here |
|---|---|---|
| `audio.separate` | Demucs `htdemucs` (drums, bass, other, vocals) or `htdemucs_6s` (adds guitar, piano), on CPU; non-commercial weights, acknowledged for this project; the first run needs a download consent | splitting a reference into stems for per-role targets (§4.3). Analysis only |
| `audio.transform` | `loudness_normalise` (default −16 LUFS), `time_stretch`, `to_opus`, `to_aac`, `resample` | loudness-matching A/B clips outside our own meter; not needed, `bass_tone.mjs clips --lufs` already does it |
| `audio.detect_glitches` | clicks, dropouts, spectral holes, clipping, loop seams | a check on each rung's renders: a new chain must add none |
| `studio.*`, `image.*` | ComfyUI and image models | none. Music and voice generation stay blocked on tillandsias#1103 (CLAUDE.md §5) |

No local model is needed for this change, and none was started or downloaded.

### 7.2 Impulse responses: candidates, pinned by licence only

**Nothing was downloaded.** Only README and API text was fetched.

| Candidate | Kind | Licence as found | Status |
|---|---|---|---|
| Generated in the engine or by a Lua tool | room, hall, plate-like; a cabinet from a designed curve | ours, no third party | **recommended**: what the hall already is (`reverb`, 413-425) |
| MIT Acoustical Reverberation Scene Statistics Survey (Traer and McDermott), as mirrored at https://huggingface.co/datasets/benjamin-paine/mit-impulse-response-survey | measured rooms and everyday places | the mirror's card is tagged `license:cc-by-4.0` (Hugging Face API, read 2026-12-01); the original page, https://mcdermottlab.mit.edu/Reverb/IR_Survey.html, could not be reached to confirm it | candidate for a real small room; needs the origin's licence read first |
| OpenAIR, University of York, https://www.openair.hosted.york.ac.uk/ | halls, churches, studios | per-item Creative Commons licences (reported; site unreachable) `[UNSOURCED: plan/provenance-audit.md#sp-openair]` | candidate for the hall; each item's licence must be read |
| Reverb.js library, https://github.com/andigamesandmusic/Reverb.js | a collection of others' rooms | the code is CC0 1.0, but "most of the impulse responses are copyright and come with their own licenses" [source: andigamesandmusic, "Reverb.js" README, https://raw.githubusercontent.com/andigamesandmusic/Reverb.js/master/README.md, read 2026-12-01] | not a source by itself: follow each item to its origin |
| Voxengo free reverb IRs; Greg Hopkins' EMT 140 plate (listed at https://oramics.github.io/sampled/IR/, read 2026-12-01) | halls, a plate | not stated on the listing; not CC as far as found | not admissible until a licence is read |
| MAIR, APL Huddersfield, https://github.com/APL-Huddersfield/MAIR-Library-and-Renderer | a concert hall, many positions | GitHub reports CC-BY-4.0 (API, read 2026-12-01); the README could not be fetched | candidate for the hall |
| Guitar cabinet packs (the list at https://github.com/fnpngn/IR: Dauntless, Line 6 Allure, ML Sound Lab, DYNAX and others) | 4x12 and 2x12 cabinets | free of charge, with terms such as "free to share ... not for resale" or none stated [source: fnpngn, "IR" README, https://raw.githubusercontent.com/fnpngn/IR/master/README.md, read 2026-12-01] | **not admissible**: free is not a licence |

GitHub repository searches for cabinet impulse responses under CC0 or CC BY returned no repository (api.github.com,
seven queries, 2026-12-01), and a web search found free packs without stated licences only. **No CC0 or CC BY guitar cabinet
impulse response is known to this research.** That, and the convolver's cost, is why the cabinet stays biquads (§3
row 11). If a later round wants one, the route with no licence question is a minimum-phase impulse response
generated from our own cabinet curve.

Any third-party impulse response would be pinned like the samples (`plan/sample-bank-pins.md`: repo or URL,
revision, file hash, licence text hash), admitted by the operator, and credited; a CC BY one adds an attribution line
to the credits page.

## 8. Open questions for the operator

1. **Which bands and records did you have in mind?** The repo names only DragonForce. §4.1 proposes records by each
   sector's genre; confirm, strike or replace them. The targets (§5.3) are calibrated from your answer.
2. **"Live room" or "album"?** Your words point at a band playing live (rung 4). Should the default stop there, or
   go to the tighter, louder modern sound (rung 5)? Or differ by sector (doom roomier, the carrier tighter)?
3. **May reference records be measured on the host** from your own copies (numbers only enter the repo), and may
   Demucs split them for per-role figures (a one-time model download that needs your consent)?
4. **The drums.** You heard the sampled kit as fine clean in round 8. The plan adds parallel compression and a room
   as separate switches so you can refuse them; is brighter, louder cymbals wanted in any case?
5. **Phones.** Is a simpler production on phones acceptable (no second room, fewer compressors), or must the phone
   match the desktop at the cost of battery?
6. **More samples.** More kick and snare round robins would grow the bank (now within 6 MB Opus). Is that budget
   fixed?
7. **Whole-game loudness** has never been measured over a played run (§3.4). Should a later change do that?

## 9. What could not be sourced

Every row of `plan/provenance-audit.md` Part SP: double-tracking practice and guitar filtering; drum bus practice;
the two-space reading of "dry"; bus glue; game loudness guidance; Mynett's clarity framing; the machine-gun effect;
every production signature in §4.2 and the choice of records in §4.1; the target ranges of §5.3; OpenAIR's
licences. The Linkwitz-Riley and bass rows of Part BT are unchanged.
