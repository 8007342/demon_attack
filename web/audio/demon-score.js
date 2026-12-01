/* The MIDI-first score player (adaptive-soundtrack design §5.1, §11.4, §12): one committed multitrack score per
   section (web/audio/score/, written by tools/score/score_gen.lua), played on the song's bar grid by synth voices,
   moved between sections by SongDirector (lib/game/song_director.dart) through demonAudio.song(move). It is the
   game's only music: the overture, every sector, every carrier, the bridges between them, the defeat and the coda.

   It runs inside demon-audio.js's scheduler (one audio clock, one 25 ms timer): tick(until) schedules every note up
   to `until` (a lookahead of LOOKAHEAD seconds) with start(when) on the audio clock, so the main thread only does a
   few node creations per tick and timing never depends on frame rate.

   The combining rules, all on the audio clock:
   - Section moves land on the requested time, which SongDirector puts on a bar or beat line of the playing section.
     A move that would fall inside the already-scheduled window slips to the next line instead (state.slipped counts
     these). The latest pending move replaces an earlier one. A `now` move (the defeat) lands 30 ms ahead and
     cancels whatever was scheduled past it.
   - `enter: same` keeps the bar position (modulo the destination's length); `start` begins at its first bar.
   - Tails and bridges hand over to `next` at their own end; a tail without one repeats its hold bars. `next` may
     name another song (`song:section`), and a move's `then` overrides it (the bridge into the tour's carrier): the
     next song's grid starts on the bridge's last bar line.
   - A section with `fx: worldized` passes the music through a mono band-pass (300 Hz-4 kHz, design §4.4) while it
     plays; the next section opens it again.
   - Intensity is a track mask (song-map tier masks plus the v2, power and fleet layers) applied on the requested
     line: newly audible tracks fade in over 20 ms, silenced ones out over 60 ms, notes of silent tracks are not
     scheduled. Nothing restarts.
   - Held notes of the section being left are released over 30 ms at the move.
   - Stingers are short scores in scale degrees, transposed to the playing section's key and put on its grid.
     A stinger with `break` (the 1UP) silences the section over its stop-time; an unknown accent plays nothing.
   - Voices: a key struck again on its track chokes its previous note; lead and bass are monophonic; at most 48
     voices (32 on phones), stealing pads first, then leads, never kick, snare or bass.
   - Loading: score.json, then each song's sections in parallel, song by song in the run's order (the overture and
     Krybor first). A move to a song still loading runs once it has loaded.

   Voices are synthesis (the guaranteed-everywhere layer, §11.8 step 2) until the CC0 sample bank plays them
   (design §12.9). makeVoice() is the seam: with web/audio/bank/bank.json present (tools/bank/bank_build.lua), a note
   whose zone has decoded plays an AudioBufferSourceNode (zone, playbackRate, velocity layer, round robin, loop)
   into the same role bus, through the same voice rules and cap. The bank loads progressively after the score, one
   Opus sprite at a time in priority order (core, then cymbals, pads, timpani and bells, then extra layers and round
   robins), within 41 MB decoded on desktop and 16 MB on phones (the phone tier skips the sprites the bank marks
   desktop-only). Until a note's zone decodes, the synth voice plays it. A section's track plays from the bank only
   if the bank covers every one of its notes, so a part never changes timbre in the middle of a section. With no
   bank.json, nothing else is fetched or created: the synth path is exactly as before.

   The bank is off by default (BANK_DEFAULT) until the operator approves it (design §12.9.7): `?bank=1` (or 0) in the
   page's URL decides for that load, else the per-device choice the /console music panel stores
   (demonAttack.scoreBank = 'on' | 'off'), else BANK_DEFAULT. While it is off not even bank.json is fetched.

   The brood choir (openspec/changes/demon-choir): a second bank, audio/bank/choir.json (tools/bank/bank_build.lua
   --recipe art/music/bank/choir-recipe.json), joins the first while the switch is on, on desktops only. Its roles
   (`brood` doom-choir drones, `grunt` shouts, `warcry` the dive war cries) are sampled-only: they have no synth voice,
   so their notes sound only from decoded zones and are never scheduled while the bank is off. A stinger marked
   `speech: yield` (the war cry) gives way while a radio line speaks (host.speaking()). */
(() => {
  'use strict';
  const LOOKAHEAD = .25;          // seconds of score scheduled ahead of the audio clock
  const MARGIN = .03;
  const OUT_GAIN = .55;           // the score's output gain before its section trim             // a requested time closer than this to now is re-quantised
  const root = new URL('./audio/score/', document.baseURI);
  // --- sample-bank: the switch. Flip to true once the operator approves the sampled score (design §12.9.7).
  const BANK_DEFAULT = false;
  const BANK_KEY = 'demonAttack.scoreBank';
  function storage() { try { return window.localStorage || null; } catch { return null; } }
  function bankChoice() {
    try {
      const q = String(window.location?.search || '').match(/[?&]bank=([^&#]*)/);
      if (q) return q[1] === '1' || q[1] === 'on' || q[1] === 'true';
    } catch { /* no location */ }
    try { const v = storage()?.getItem(BANK_KEY); if (v === 'on' || v === 'off') return v === 'on'; } catch { /* denied storage */ }
    return BANK_DEFAULT;
  }

  // --- SMF type 1 with track names (the conductor track first). Notes: {beat, len, pitch, vel}, sorted by beat.
  function parseScore(buffer) {
    const data = new Uint8Array(buffer), view = new DataView(buffer);
    const text = (from, size) => { let s = ''; for (let i = 0; i < size; i++) s += String.fromCharCode(data[from + i]); return s; };
    if (text(0, 4) !== 'MThd') throw new Error('not a MIDI file');
    const tracks = view.getUint16(10), ppq = view.getUint16(12);
    let pos = 8 + view.getUint32(4);
    const out = { ppq, tracks: {}, markers: [] };
    for (let n = 0; n < tracks; n++) {
      if (text(pos, 4) !== 'MTrk') throw new Error('missing track chunk');
      const end = pos + 8 + view.getUint32(pos + 4);
      let p = pos + 8, tick = 0, status = 0, name = `track${n}`;
      const notes = [], open = new Map();
      const vlq = () => { let v = 0, b; do { b = data[p++]; v = (v << 7) | (b & 127); } while (b & 128); return v; };
      while (p < end) {
        tick += vlq();
        if (data[p] & 128) status = data[p++];
        if (status === 0xff) {
          const type = data[p++], size = vlq();
          if (type === 0x03) name = text(p, size);
          if (type === 0x06) out.markers.push({ beat: tick / ppq, name: text(p, size) });
          p += size;
          if (type === 0x2f) break;
          continue;
        }
        if (status === 0xf0 || status === 0xf7) { p += vlq(); continue; }
        const kind = status & 0xf0;
        if (kind === 0xc0 || kind === 0xd0) { p += 1; continue; }
        const pitch = data[p++], vel = data[p++];
        if (kind === 0x90 && vel) {
          const list = open.get(pitch) || []; list.push({ tick, vel }); open.set(pitch, list);
        } else if (kind === 0x80 || kind === 0x90) {
          const on = open.get(pitch)?.shift();
          if (on) notes.push({ beat: on.tick / ppq, len: (tick - on.tick) / ppq, pitch, vel: on.vel });
        }
      }
      if (n > 0) { notes.sort((a, b) => a.beat - b.beat || a.pitch - b.pitch); out.tracks[name] = notes; }
      pos = end;
    }
    return out;
  }
  // First index with notes[i].beat >= beat.
  function lowerBound(notes, beat) {
    let lo = 0, hi = notes.length;
    while (lo < hi) { const mid = (lo + hi) >> 1; if (notes[mid].beat < beat - 1e-9) lo = mid + 1; else hi = mid; }
    return lo;
  }
  const scales = { minor: [0, 2, 3, 5, 7, 8, 10], major: [0, 2, 4, 5, 7, 9, 11] };
  const frequency = pitch => 440 * 2 ** ((pitch - 69) / 12);

  // --- bass-tone: the sampled bass's amp chain (design §12.12; research in plan/bass-tone-research.md). The tone is
  // data (bank.json `roles.bass.tone`, from art/music/bank/recipe.json): a fast compressor on the DI peaks, then a
  // Linkwitz-Riley split at `split` Hz. The low band stays clean and tight (`lowEq`: the weight the DI lacks); the band above it goes through pre-EQ, a
  // tanh drive and a cabinet of low-passes ("grind"), blended back at `grind` (re that band clean). `post` EQ on the sum. The phone tier
  // applies `tone.phone`'s overrides (a cheaper variant). Every gain is clamped here, so a typo cannot drive the shaper
  // past full scale (its curve saturates before ±1, so an input over ±1 only holds the saturated end).
  const clamp = (v, lo, hi, fallback) => (Number.isFinite(v) ? Math.min(hi, Math.max(lo, v)) : fallback);
  function toneSpec(tone, phone) {
    if (!tone || typeof tone !== 'object') return null;
    const t = phone && tone.phone ? { ...tone, ...tone.phone } : tone;
    // [type, Hz, Q, dB]: a low- or high-pass Q is in dB (the spec's reading; Butterworth is -3.01), any other type's is linear.
    const pass = type => type === 'lowpass' || type === 'highpass';
    const eq = list => (Array.isArray(list) ? list.slice(0, 6).map(([type, f, q, db]) => [String(type), clamp(f, 20, 20000, 1000),
      pass(type) ? clamp(q, -12, 12, -3.0103) : clamp(q, .1, 12, .7), clamp(db, -12, 12, 0)]) : []);
    const comp = t.comp && typeof t.comp === 'object' ? { threshold: clamp(t.comp.threshold, -60, 0, -24), knee: clamp(t.comp.knee, 0, 40, 0),
      ratio: clamp(t.comp.ratio, 1, 20, 4), attack: clamp(t.comp.attack, 0, 1, .003), release: clamp(t.comp.release, .01, 1, .12) } : null;
    return { input: clamp(t.input, 0, 1, .2), comp, split: clamp(t.split, 40, 1000, 200), order: t.order === 2 ? 2 : 4,
      low: clamp(t.low, 0, 2, 1), lowEq: eq(t.lowEq), pre: eq(t.pre), drive: clamp(t.drive, 1, 30, 3), bias: clamp(t.bias, -.3, .3, 0),
      oversample: ['none', '2x', '4x'].includes(t.oversample) ? t.oversample : (phone ? '2x' : '4x'),
      cab: eq(t.cab), grind: clamp(t.grind, 0, 2, .5), post: eq(t.post), output: clamp(t.output, 0, 16, 1) };
  }
  // Builds the chain on `ctx`: { input, output, stages } (stages: the meter's taps), or null without a tone.
  function bassTone(ctx, tone, { phone = false } = {}) {
    const t = toneSpec(tone, phone);
    if (!t) return null;
    const make = (factory, ...args) => (typeof ctx[factory] === 'function' ? ctx[factory](...args) : null);
    const gain = value => { const g = ctx.createGain(); g.gain.value = value; return g; };
    const biquad = ([type, f, q, db]) => {
      const b = make('createBiquadFilter');
      if (b) { b.type = type; b.frequency.value = f; b.Q.value = q; if (b.gain) b.gain.value = db; }
      return b;
    };
    const series = (from, nodes) => { let at = from; for (const n of nodes) if (n) { at.connect(n); at = n; } return at; };
    const input = gain(t.input), output = gain(t.output), sum = gain(1);
    let head = input, comp = null;
    if (t.comp) {
      comp = make('createDynamicsCompressor');
      if (comp) {
        for (const k of ['threshold', 'knee', 'ratio', 'attack', 'release']) if (comp[k]) comp[k].value = t.comp[k];
        // The compressor always outputs stereo; the bass is mono, so fold it back (half the work downstream: Chrome
        // 156 measured 0.84 -> 0.59 % of a core for the phone chain).
        const fold = gain(1);
        fold.channelCount = 1; fold.channelCountMode = 'explicit'; fold.channelInterpretation = 'speakers';
        head = series(input, [comp, fold]);
      }
    }
    // Linkwitz-Riley: two Butterworth sections per side (order 4), or one each (order 2, the second side inverted).
    // Web Audio reads a low- or high-pass Q in dB: Butterworth (linear 0.7071) is -3.0103 dB, LR2's 0.5 is -6.0206.
    const sections = t.order === 4 ? 2 : 1, butter = -3.0103, lr2 = -6.0206;
    const lowGain = gain(t.order === 2 ? -t.low : t.low), grindIn = gain(1);
    const lowEnd = series(head, [...Array.from({ length: sections }, () => biquad(['lowpass', t.split, t.order === 2 ? lr2 : butter, 0])), ...t.lowEq.map(biquad)]);
    lowEnd.connect(lowGain); lowGain.connect(sum);
    series(head, Array.from({ length: sections }, () => biquad(['highpass', t.split, t.order === 2 ? lr2 : butter, 0]))).connect(grindIn);
    const shaper = make('createWaveShaper');
    if (shaper) {
      // Unity gain for small signals (tanh(d x) / d), so `grind` is the dirt's level re the clean band it replaces,
      // and a hotter input only saturates: the output never passes 1 / drive.
      const n = 2048, curve = new Float32Array(n), norm = t.drive;
      for (let i = 0; i < n; i++) { const x = i * 2 / (n - 1) - 1; curve[i] = Math.tanh(t.drive * (x + t.bias * x * x)) / norm; }
      shaper.curve = curve; shaper.oversample = t.oversample;
    }
    const preEnd = series(grindIn, t.pre.map(biquad));
    const grindOut = gain(t.grind);
    // A bias makes even harmonics and a DC offset: a 30 Hz high-pass after the shaper removes the DC.
    const dc = t.bias ? biquad(['highpass', 30, butter, 0]) : null;
    series(series(preEnd, [shaper, dc]), t.cab.map(biquad)).connect(grindOut);
    grindOut.connect(sum);
    series(sum, t.post.map(biquad)).connect(output);
    // align(seconds): delays the clean band by the shaper's oversampling latency, so the two bands meet in phase at
    // the split (Chrome 156: 128 frames at 2x, 192 at 4x; an un-delayed low band would comb near the crossover).
    let delay = null;
    const align = seconds => {
      if (!(seconds > 0) || delay) return;
      delay = make('createDelay', .05);
      if (!delay) return;
      delay.delayTime.value = seconds;
      lowEnd.disconnect(); lowEnd.connect(delay); delay.connect(lowGain);
    };
    return { input, output, spec: t, align, stages: { input, comp, low: lowGain, grindIn, pre: preEnd, shaper, grind: grindOut, sum, output } };
  }
  // The engine's WaveShaper latency at an oversample setting, measured once on an impulse (an OfflineAudioContext of
  // 1 024 frames: well under a millisecond of work). 0 where there is no OfflineAudioContext (the offline meter,
  // whose shaper ignores oversampling) or the setting is 'none'.
  const latencies = new Map();
  function shaperLatency(oversample, rate) {
    const Offline = typeof window !== 'undefined' ? window.OfflineAudioContext || window.webkitOfflineAudioContext : null;
    if (oversample === 'none' || typeof Offline !== 'function') return Promise.resolve(0);
    const key = `${oversample}@${rate}`;
    if (!latencies.has(key)) latencies.set(key, (async () => {
      const c = new Offline(1, 1024, rate), b = c.createBuffer(1, 1024, rate);
      b.getChannelData(0)[0] = .5;
      const s = c.createBufferSource(), w = c.createWaveShaper(), n = 1025, line = new Float32Array(n);
      for (let i = 0; i < n; i++) line[i] = i * 2 / (n - 1) - 1;
      w.curve = line; w.oversample = oversample; s.buffer = b; s.connect(w); w.connect(c.destination); s.start(0);
      const d = (await c.startRendering()).getChannelData(0);
      let at = 0;
      for (let i = 1; i < d.length; i++) if (Math.abs(d[i]) > Math.abs(d[at])) at = i;
      return at / rate;
    })().catch(() => 0));
    return latencies.get(key);
  }

  // --- studio-production: the sampled score's production chain (openspec/changes/studio-production). It is data
  // (bank.json `production`, packed by tools/bank/bank_build.lua from art/music/bank/production.json): rungs 0 (raw) to
  // 5 (album), each adding stages; `set` overrides by path per rung, `phone.set` on the phone tier; five groups the
  // console can switch off. Rung 0, or the bank off, builds nothing: the score renders exactly as without it.
  // `?prod=<0-5>` decides the rung for one page load, else the stored choice, else the data's `default`.
  const PROD_KEY = 'demonAttack.scoreProduction';
  const PROD_GROUPS = ['gtr', 'kit', 'room', 'glue', 'tilt'];
  const COMP_LATENCY = .006;   // DynamicsCompressorNode's look-ahead (Chromium and the offline renderer)
  function prodChoice() {
    let rung = null, off = [];
    try {
      const q = String(window.location?.search || '').match(/[?&]prod=(\d)/);
      if (q) rung = Number(q[1]);
    } catch { /* no location */ }
    try {
      const v = JSON.parse(window.localStorage?.getItem(PROD_KEY) || 'null');
      if (v && typeof v === 'object') {
        if (rung === null && Number.isInteger(v.rung)) rung = v.rung;
        if (Array.isArray(v.off)) off = v.off.filter(g => PROD_GROUPS.includes(g));
      }
    } catch { /* denied storage or a bad value */ }
    return { rung, off };
  }
  const dbGain = db => 10 ** (db / 20);
  // [type, Hz, Q, dB] as the bass tone's lists: a pass filter's Q in dB (Butterworth -3.01), any other type's linear.
  function eqSpec(list, max = 6) {
    const pass = type => type === 'lowpass' || type === 'highpass';
    return Array.isArray(list) ? list.slice(0, max).filter(Array.isArray).map(([type, f, q, db]) => [String(type), clamp(f, 20, 20000, 1000),
      pass(type) ? clamp(q, -12, 12, -3.0103) : clamp(q, .1, 12, .7), clamp(db, -12, 12, 0)]) : [];
  }
  function compSpec(c) {
    if (!c || typeof c !== 'object') return null;
    return { threshold: clamp(c.threshold, -60, 0, -24), knee: clamp(c.knee, 0, 40, 0), ratio: clamp(c.ratio, 1, 20, 2),
      attack: clamp(c.attack, 0, 1, .01), release: clamp(c.release, .01, 1, .2), inputDb: clamp(c.inputDb, -40, 40, 0) };
  }
  function setPath(obj, path, value) {
    const keys = String(path).split('.');
    let o = obj;
    for (const k of keys.slice(0, -1)) { if (!o[k] || typeof o[k] !== 'object') o[k] = {}; o = o[k]; }
    o[keys[keys.length - 1]] = value;
  }
  // The resolved chain for a rung: { rung, name, stages (the active ones), all (every stage, resolved), outputDb,
  // seed, variants, key }, or null without production data.
  function productionSpec(spec, rung, { phone = false, off = [] } = {}) {
    if (!spec || !Array.isArray(spec.rungs) || !spec.rungs.length || !spec.stages || typeof spec.stages !== 'object') return null;
    const r = Math.max(0, Math.min(spec.rungs.length - 1, Math.round(Number(rung) || 0)));
    const all = JSON.parse(JSON.stringify(spec.stages));
    for (let i = 0; i <= r; i++) for (const [path, v] of Object.entries(spec.rungs[i]?.set || {})) setPath(all, path, v);
    if (phone) for (const [path, v] of Object.entries(spec.phone?.set || {})) setPath(all, path, v);
    const offGroups = (Array.isArray(off) ? off : []).filter(g => PROD_GROUPS.includes(g)).sort();
    const offStages = new Set(offGroups.flatMap(g => spec.groups?.[g] || []));
    const stages = {};
    for (const [name, st] of Object.entries(all)) if (r > 0 && st && Number.isFinite(st.from) && st.from <= r && !offStages.has(name)) stages[name] = st;
    // The phone tier's chain is lighter (no room convolver), so it has its own output level per rung.
    const outputDb = phone && Number.isFinite(spec.phone?.outputDb?.[r]) ? spec.phone.outputDb[r] : spec.rungs[r]?.outputDb;
    return { rung: r, name: String(spec.rungs[r]?.name ?? r), stages, all, outputDb: clamp(outputDb, -12, 12, 0),
      seed: Number.isFinite(spec.seed) ? spec.seed : 1982, variants: spec.variants || {}, phone: !!phone, off: offGroups,
      key: `${r}|${phone ? 'p' : 'd'}|${offGroups.join(',')}` };
  }
  // A seeded hash in [0, 1) of its parts: humanisation is a function of the seed, the section, the track and the note,
  // so a loop repeats identically and a re-entry is deterministic.
  function hash01(...parts) {
    const s = parts.join('|');
    let h = 2166136261;
    for (let i = 0; i < s.length; i++) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619); }
    h ^= h >>> 13; h = Math.imul(h, 0x5bd1e995); h ^= h >>> 15;
    return (h >>> 0) / 4294967296;
  }

  function create(host) {
    // host: { input(), lifeLoss: [names] }
    let manifest = null, failed = false, context = null, out = null, wanted = null, loadError = null, fx = null;
    const songs = new Map();       // id -> { spec, sections: Map(id -> { spec, score }) }
    let current = null;            // { id, song, section, startAt, entry, spec, data, songSpec }
    let pending = null;            // a section move { at, song, section, enter, reason }
    let maskEvents = [];           // [{ at, tier?, variant?, fleet?, power? }] in time order
    let breaks = [];               // stop-times of a stinger's `break`: [{ from, to }] (the section's own notes rest)
    const mask = { tier: 1, variant: 'v1', fleet: false, power: 0 };
    let audible = new Set();
    let scheduledUntil = 0, segment = 0, slipped = 0, stolen = 0;
    const voices = new Set(), moveLog = [], stingLog = [], lastSting = new Map();
    const trackGains = new Map(), buses = {};
    let bassPost = null, toneGraph = null;
    let mix = null, hall = null, leadDelay = null;   // studio-production: the bus sum, the hall's nodes, the lead's echo   // bass-tone: the sampled bass's chain, once the bank brings one
    const cap = phoneClass() ? 32 : 48;

    function phoneClass() {
      try { if ((navigator.deviceMemory ?? 8) <= 4) return true; } catch { /* no navigator */ }
      try { return !!window.matchMedia?.('(pointer: coarse)').matches; } catch { return false; }
    }

    // --- loading: score.json (~50 KB), then the songs in the run's order, each song's sections fetched in
    // parallel and parsed as they arrive (a section is a few KB: no long task). The whole run is ~340 KB of MIDI,
    // ~115 KB gzipped; the overture and Krybor are ready first.
    function loadOrder(map) {
      const family = id => (map.songs[id]?.form === 'carrier' ? 'c' : id);
      const order = [];
      const add = id => { if (id && map.songs[id] && !order.includes(id)) order.push(id); };
      for (const scene of ['menu', 'credits', 'gameover']) add(map.scenes?.[scene]?.split(':')[0]); // credits-page: the title's CREDITS song early
      for (const play of map.plays || []) {
        for (const [pair, bridge] of Object.entries(map.bridges || {})) if (pair.split('>')[1] === family(play.song)) add(bridge);
        add(play.song);
      }
      for (const id of Object.keys(map.songs)) add(id);
      return order;
    }
    async function loadSong(id, spec) {
      const parsed = await Promise.all(Object.entries(spec.sections).map(async ([sid, sspec]) => {
        const res = await fetch(new URL(sspec.file, root));
        if (!res.ok) throw new Error(`score section ${sspec.file} unavailable`);
        return [sid, { spec: sspec, score: parseScore(await res.arrayBuffer()) }];
      }));
      songs.set(id, { spec, sections: new Map(parsed) });
    }
    // --- mix-retune: per-section level trims (dB), generated by tools/mix_meter/trim.mjs into mix-trim.json. Keys
    // are `song:section@tier` (sections that follow the tier masks) or `song:section` (fixed-mask sections). A missing
    // file or key is 0 dB: the score plays as written.
    // With the bank on, the trims measured on the sampled score (mix-trim.json `bank`), when the file has them.
    let trimFile = null, trims = null, trimDb = 0;
    // --- studio-production: a rung measured by trim.mjs has its own block (`bank.rungs[rung]`); other rungs use rung 0's.
    const pickTrims = () => { trims = (bankOn && (trimFile?.bank?.rungs?.[String(prod?.cfg.rung ?? 0)]?.trims || trimFile?.bank?.trims)) || trimFile?.trims || null; };
    const trimFetch = Promise.resolve().then(() => fetch(new URL('mix-trim.json', root)))
      .then(r => (r.ok ? r.json() : null)).catch(() => null);
    // --- score-sampler: the CC0 sample bank (design §12.9). bank.json is tiny; the sprites load after attach().
    // --- sample-bank: only when the switch is on (host.bank overrides it, for tests and the meter).
    let bankOn = typeof host?.bank === 'boolean' ? host.bank : bankChoice();
    const bankRoot = new URL('./audio/bank/', document.baseURI);
    let bankFetch = null;
    // --- demon-choir: choir.json is fetched beside bank.json (desktops only: the choir has no phone tier) and joins it.
    const bankJson = name => Promise.resolve().then(() => fetch(new URL(name, bankRoot)))
      .then(r => (r.ok ? r.json() : null)).catch(() => null);
    // --- studio-production: the spec, once fetched, so the production chain can be built before any note plays.
    let bankSpecValue = null;
    const bankSpec = () => (bankFetch ||= Promise.all([bankJson('bank.json'), phoneClass() ? null : bankJson('choir.json')])
      .then(([main, choir]) => joinBanks(main, choir))
      .then(spec => { bankSpecValue = spec; if (context) refreshProduction(Math.max(scheduledUntil, context.currentTime)); return spec; }));
    if (bankOn) bankSpec();
    let bank = null, bankLoading = null;
    const bankState = { present: false, tier: null, sprites: 0, loaded: 0, skipped: 0, failedSprites: 0, decodedBytes: 0, budget: 0,
      zones: 0, ready: 0, sampled: 0, synth: 0, error: null, tone: null };
    const loading = (async () => {
      try {
        const response = await fetch(new URL('score.json', root));
        if (!response.ok) throw new Error('score unavailable');
        const map = await response.json();
        trimFile = await trimFetch;
        pickTrims();
        for (const id of loadOrder(map)) {
          await loadSong(id, map.songs[id]);
          if (!manifest) manifest = map;   // ready once the first song is parsed
          flushWanted();
        }
      } catch (error) { failed = true; loadError = String(error?.message || error); }
      flushWanted();
    })();
    const ready = () => !!manifest && !failed && !!context;
    const loaded = id => songs.has(id);
    // `next` (or a move's `then`): a section of the same song, or `song:section`.
    function successor(seg) {
      const next = seg.then || seg.spec.next;
      if (!next) return null;
      const i = next.indexOf(':');
      return i < 0 ? { song: seg.song, section: next } : { song: next.slice(0, i), section: next.slice(i + 1) };
    }

    // --- the grid of the playing section ----------------------------------------------------------------------
    const beatSeconds = (songId) => songs.get(songId).spec.barSamples / 48000 / 4;
    const segBeat = (seg, t) => seg.entry + (t - seg.startAt) / beatSeconds(seg.song);
    const segTime = (seg, beat) => seg.startAt + (beat - seg.entry) * beatSeconds(seg.song);
    function nextLine(seg, after, beats) {
      const g = segBeat(seg, after);
      return segTime(seg, Math.ceil(g / beats - 1e-9) * beats);
    }
    // When a tail or bridge with a successor reaches its end (Infinity for loops and held tails).
    function boundary(seg) {
      if (!seg || seg.spec.kind === 'loop' || seg.stalled || !successor(seg)) return Infinity;
      return segTime(seg, seg.spec.bars * 4);
    }

    // --- masks ------------------------------------------------------------------------------------------------
    function audibleSet(seg) {
      const set = new Set();
      if (!seg) return set;
      const layers = manifest.layers;
      if (seg.spec.mask === 'all') {
        for (const name of seg.spec.tracks) if (!layers.fleet.includes(name)) set.add(name);
      } else {
        const masks = seg.spec.masks || seg.songSpec.masks || manifest.masks;
        for (const name of masks[String(mask.tier)] || masks['1']) set.add(name);
        if (mask.variant === 'v2') for (const name of layers.v2) set.add(name);
        if (mask.power > 0) for (const name of layers.power) set.add(name);
      }
      if (mask.fleet) for (const name of layers.fleet) set.add(name);
      return set;
    }
    // Ramps every track gain to the new mask at `at`: 20 ms in, 60 ms out.
    function applyMask(at) {
      const next = audibleSet(current);
      for (const [name, gain] of trackGains) {
        const on = next.has(name), was = audible.has(name);
        if (on === was) continue;
        for (const g of [...(gain.sampled ? [gain, gain.sampled] : [gain]), ...(gain.twins ? gain.twins.values() : [])]) {
          g.gain.cancelScheduledValues?.(at);
          g.gain.setValueAtTime(on ? 0 : 1, at);
          g.gain.linearRampToValueAtTime(on ? 1 : 0, at + (on ? .02 : .06));
        }
      }
      audible = next;
    }
    // The playing section's trim, ramped on the score's own output gain at the line where the section or tier changes
    // (moves and mask changes land on bar or beat lines), so the level follows the music's own grid.
    const TRIM_GLIDE = .05;
    const trimKey = seg => (seg.spec.mask === 'all' ? `${seg.song}:${seg.section}` : `${seg.song}:${seg.section}@${mask.tier}`);
    function applyTrim(at) {
      const db = current && trims ? (trims[trimKey(current)] ?? 0) : 0;
      if (!out || db === trimDb) return;
      trimDb = db;
      out.gain.cancelScheduledValues?.(at);
      out.gain.setTargetAtTime(OUT_GAIN * 10 ** (db / 20), at, TRIM_GLIDE);
    }
    // --- bank-fidelity: a role whose synth bus distorts (the bass's drive) gets a twin gain into its clean bus for
    // sampled voices (`sampled`), masked together with the track's gain (design §12.11).
    function trackGain(name) {
      let gain = trackGains.get(name);
      if (!gain) {
        const role = manifest.tracks[name]?.role || 'lead';
        gain = context.createGain();
        gain.gain.value = 1;
        gain.connect(bus(role));
        gain.sampled = sampledInput(role, 1);
        trackGains.set(name, gain);
      }
      return gain;
    }
    function sampledInput(role, value) {
      const clean = buses[sampledBus[roleBus[role]]];
      if (!clean) return null;
      const g = gainNode(value);
      g.connect(clean);
      return g;
    }

    // --- the bus graph: per role, into the music chain (host.input(): demon-audio's music bus input) ----------
    const node = (factory, ...args) => (typeof context[factory] === 'function' ? context[factory](...args) : null);
    function chain(...nodes) {
      const list = nodes.filter(Boolean);
      for (let i = 0; i + 1 < list.length; i++) list[i].connect(list[i + 1]);
      return list;
    }
    function filter(type, freq, q = .7, gainDb = 0) {
      const f = node('createBiquadFilter');
      if (!f) return null;
      f.type = type; f.frequency.value = freq; f.Q.value = q; if (f.gain) f.gain.value = gainDb;
      return f;
    }
    function gainNode(value) { const g = context.createGain(); g.gain.value = value; return g; }
    // tanh drive curve; `drive` sets the gain stage, `bias` a little asymmetry (even harmonics).
    function shaper(drive, bias = 0) {
      const s = node('createWaveShaper');
      if (!s) return null;
      const n = 2048, curve = new Float32Array(n), norm = Math.tanh(drive * (1 + Math.abs(bias)));
      for (let i = 0; i < n; i++) { const x = i * 2 / (n - 1) - 1; curve[i] = Math.tanh(drive * (x + bias * x * x)) / norm; }
      s.curve = curve; s.oversample = phoneClass() ? '2x' : '4x';
      return s;
    }
    function reverb(seconds) {
      const conv = node('createConvolver');
      if (!conv || typeof context.createBuffer !== 'function') return null;
      const rate = context.sampleRate || 48000, length = Math.floor(rate * seconds);
      const ir = context.createBuffer(2, length, rate);
      let seed = 1982;
      for (let ch = 0; ch < 2; ch++) {
        const d = ir.getChannelData(ch);
        for (let i = 0; i < length; i++) { seed = (seed * 16807) % 2147483647; d[i] = (seed / 1073741823.5 - 1) * Math.exp(-4.5 * i / length); }
      }
      conv.buffer = ir;
      return conv;
    }
    function buildBuses() {
      out = gainNode(OUT_GAIN);
      // The worldized chain (design §4.4): a band-pass that is wide open until a section asks for it, and a mono
      // fold (a one-channel gain downmixes, the next stage upmixes to the centre) crossfaded with the stereo path.
      const low = filter('highpass', 20, .7), high = filter('lowpass', 20000, .7);
      if (low && high) {
        chain(out, low, high);
        const stereo = gainNode(1), mono = gainNode(0), fold = gainNode(1);
        fold.channelCount = 1; fold.channelCountMode = 'explicit'; fold.channelInterpretation = 'speakers';
        high.connect(stereo); stereo.connect(host.input());
        high.connect(fold); fold.connect(mono); mono.connect(host.input());
        fx = { low, high, stereo, mono, on: false };
      } else out.connect(host.input());
      // --- studio-production: the role buses sum into `mix`; at rung 0 it feeds `out` (the trim) directly.
      mix = gainNode(1); mix.connect(out);
      const wet = gainNode(.32), room = reverb(phoneClass() ? 1.1 : 1.7);
      if (room) chain(room, wet, mix);
      hall = { conv: room, wet };
      const send = (from, amount) => { if (room) { const g = gainNode(amount); from.connect(g); g.connect(room); } };
      const pan = value => { const p = node('createStereoPanner'); if (p) p.pan.value = value; return p; };
      // Drums: dry, with a little room.
      buses.drums = gainNode(.9); buses.drums.connect(mix); send(buses.drums, .1);
      // Bass: light drive, then a low-pass blend.
      buses.bass = gainNode(.8);
      chain(buses.bass, shaper(1.6, .08), filter('lowpass', 2800, .8), gainNode(.9), mix);
      // --- bank-fidelity: the sampled bass skips the drive. Growlybass is a DI recording, and its role level (3.7, to
      // match the synth's loudness) drove this shaper three times hotter than the synth does: THD+N -7.6 dB across the
      // stage, against the synth's -22.6 dB (design §12.11). Its own bus has the same gains; the bank brings its
      // amp chain (bass-tone, design §12.12: installTone()), with every stage bounded below the old drive.
      buses.bassSampled = gainNode(.8);
      bassPost = gainNode(.9);
      chain(buses.bassSampled, bassPost, mix);
      // Guitars: pre-EQ -> two gain stages through tanh shapers -> a cabinet of filters (high-pass 80 Hz, a notch
      // near 400 Hz, presence at 2-3 kHz, low-pass 5.5 kHz) -> left and right doubles with different curves.
      const guitar = (side, drive, bias, presence) => {
        const input = gainNode(1);
        const output = gainNode(.42);
        chain(input, filter('highpass', 110, .7), gainNode(3.2), shaper(drive, bias), gainNode(.9), shaper(2.2, 0),
          filter('highpass', 80, .7), filter('peaking', 400, 1.2, -5), filter('peaking', presence, .9, 4),
          filter('lowpass', 5500, .7), pan(side), output, mix);
        send(output, .06);
        return input;
      };
      buses.guitarL = guitar(-.65, 5.5, .12, 2400);
      buses.guitarR = guitar(.65, 6.2, -.08, 2900);
      // Lead: medium drive, a cabinet, a dotted-eighth echo and room.
      buses.lead = gainNode(1);
      const leadOut = gainNode(.32);
      chain(buses.lead, gainNode(2), shaper(3, .05), filter('peaking', 1800, 1, 3), filter('lowpass', 5200, .7), leadOut, mix);
      const delay = node('createDelay', 1);
      if (delay) {
        leadDelay = delay;
        delay.delayTime.value = .3;
        const fb = gainNode(.28), dwet = gainNode(.16);
        leadOut.connect(delay); delay.connect(fb); fb.connect(delay); delay.connect(dwet); dwet.connect(mix);
      }
      send(leadOut, .22);
      // Pads and the clean guitar: dry plus a long room.
      buses.pad = gainNode(.5); buses.pad.connect(mix); send(buses.pad, .45);
      buses.clean = gainNode(.5); buses.clean.connect(mix); send(buses.clean, .35);
      buses.perc = gainNode(.7); buses.perc.connect(mix); send(buses.perc, .3);
      buses.sting = gainNode(1);
      // demon-choir: the grunts and war cries, dry and close with a little of the room (the brood drones use the pads').
      buses.voice = gainNode(.8); buses.voice.connect(mix); send(buses.voice, .18);
    }
    const roleBus = { drums: 'drums', bass: 'bass', guitarL: 'guitarL', guitarR: 'guitarR', lead: 'lead', clean: 'clean',
      organ: 'pad', strings: 'pad', brass: 'pad', choir: 'pad', timpani: 'perc', bells: 'perc', uke: 'clean',
      brood: 'pad', grunt: 'voice', warcry: 'voice' };
    function bus(role) { return buses[roleBus[role] || 'pad']; }
    const sampledBus = { bass: 'bassSampled' };

    // --- demon-choir: the brood choir's roles have no synth voice: they sound only from decoded bank zones.
    const SAMPLED_ONLY = new Set(['brood', 'grunt', 'warcry']);
    const sampledOnly = role => SAMPLED_ONLY.has(role);
    // The first bank plus the choir's: instruments tried after the first bank's, roles, zones and sprites appended,
    // the decoded budgets added. No bank.json: no bank at all (the choir never plays alone).
    function joinBanks(main, choir) {
      if (!main || !choir) return main;
      const budgets = { ...(main.budgets || {}) };
      for (const k of ['decodedDesktop', 'decodedPhone', 'opusBytes']) if (choir.budgets?.[k] != null) budgets[k] = (budgets[k] ?? 0) + choir.budgets[k];
      return { ...main, budgets, roles: { ...main.roles, ...choir.roles }, instruments: [...main.instruments, ...choir.instruments],
        sprites: [...main.sprites, ...choir.sprites], zones: [...main.zones, ...choir.zones], choir: true };
    }

    // --- voices -------------------------------------------------------------------------------------------------
    let noise = null;
    function noiseBuffer() {
      if (noise || typeof context.createBuffer !== 'function') return noise;
      const rate = context.sampleRate || 48000;
      noise = context.createBuffer(1, rate, rate);
      const d = noise.getChannelData(0);
      let seed = 7;
      for (let i = 0; i < d.length; i++) { seed = (seed * 16807) % 2147483647; d[i] = seed / 1073741823.5 - 1; }
      return noise;
    }
    // One voice: sources -> (per-voice filter) -> envelope gain -> destination. Returns { sources, gain, end }.
    function voiceFrame(destination, at) {
      const env = context.createGain();
      env.gain.value = 0;
      env.gain.setValueAtTime(0, at);
      env.connect(destination);
      return { env, sources: [], nodes: [env] };
    }
    function osc(frame, type, freq, at, input, detune = 0) {
      const o = context.createOscillator();
      o.type = type;
      o.frequency.setValueAtTime(freq, at);
      if (detune && o.detune) o.detune.value = detune;
      o.connect(input || frame.env);
      frame.sources.push(o);
      return o;
    }
    function noiseSource(frame, at, input) {
      const buffer = noiseBuffer();
      if (!buffer || typeof context.createBufferSource !== 'function') return null;
      const s = context.createBufferSource();
      s.buffer = buffer;
      s.connect(input || frame.env);
      frame.sources.push(s);
      return s;
    }
    function perNoteFilter(frame, type, freq, q) {
      const f = filter(type, freq, q);
      if (!f) return frame.env;
      f.connect(frame.env);
      frame.nodes.push(f);
      return f;
    }
    // Envelope: attack to `peak`, exponential decay toward `sustain` over `decay`, release at the note's end.
    function envelope(frame, at, dur, peak, attack, decay, sustain, release) {
      const g = frame.env.gain;
      g.setValueAtTime(0, at);
      g.linearRampToValueAtTime(peak, at + attack);
      if (sustain < 1) g.setTargetAtTime(peak * Math.max(sustain, .0001), at + attack, decay / 3);
      const off = at + Math.max(attack + .005, dur);
      g.setTargetAtTime(0, off, release / 3);
      return off + release * 2;
    }
    const tomHz = { 41: 82, 43: 98, 45: 116, 47: 134, 48: 156, 50: 182 };
    // The seam for the sample bank: role, pitch, velocity -> a voice into `dest`. A bank zone when the note's track
    // may sample (`sample`) and its zone has decoded, else synthesis.
    function makeVoice(role, pitch, vel, at, dur, dest, sample = true, pr = null) {
      if (bankOn && bank && sample) {
        const voice = sampleVoice(role, pitch, vel, at, dur, dest, pr);
        if (voice) return voice;
      }
      if (sampledOnly(role)) return null;   // demon-choir: no synth voice; the note rests until its zone decodes
      return synthVoice(role, pitch, vel, at, dur, dest);
    }
    function synthVoice(role, pitch, vel, at, dur, dest) {
      const v = vel / 127, frame = voiceFrame(dest, at);
      let end;
      const f = frequency(pitch);
      switch (role) {
        case 'drums': {
          if (pitch === 35 || pitch === 36) {
            const o = osc(frame, 'sine', 150, at);
            o.frequency.exponentialRampToValueAtTime(46, at + .07);
            end = envelope(frame, at, .02, 1.1 * v, .002, .32, .0001, .2);
            const click = noiseSource(frame, at, perNoteFilter(frame, 'highpass', 2600, .7));
            if (click) click.playbackRate.value = 1.2;
          } else if (pitch === 38 || pitch === 40 || pitch === 37) {
            const body = osc(frame, 'triangle', pitch === 37 ? 420 : 190, at);
            body.frequency.exponentialRampToValueAtTime(pitch === 37 ? 380 : 150, at + .06);
            noiseSource(frame, at, perNoteFilter(frame, 'bandpass', 1900, .75));
            end = envelope(frame, at, .01, (pitch === 37 ? .5 : .95) * v, .001, .16, .0001, .1);
          } else if (pitch === 42 || pitch === 44 || pitch === 46) {
            noiseSource(frame, at, perNoteFilter(frame, 'highpass', 7600, .8));
            const decay = pitch === 46 ? .3 : pitch === 44 ? .03 : .05;
            end = envelope(frame, at, .005, .38 * v, .001, decay, .0001, decay);
          } else if (pitch === 51 || pitch === 53) {
            noiseSource(frame, at, perNoteFilter(frame, 'bandpass', 5400, 1.4));
            osc(frame, 'sine', pitch === 53 ? 2500 : 3100, at);
            end = envelope(frame, at, .005, .2 * v, .001, pitch === 53 ? .6 : .42, .0001, .3);
          } else if (tomHz[pitch]) {
            const o = osc(frame, 'sine', tomHz[pitch] * 1.5, at);
            o.frequency.exponentialRampToValueAtTime(tomHz[pitch], at + .09);
            noiseSource(frame, at, perNoteFilter(frame, 'lowpass', 700, .7));
            end = envelope(frame, at, .01, .9 * v, .002, .38, .0001, .25);
          } else {
            // Crash, china, splash.
            const s = noiseSource(frame, at, perNoteFilter(frame, 'highpass', pitch === 52 ? 3200 : 4600, .6));
            if (s) s.playbackRate.value = pitch === 55 ? 1.3 : .9;
            const decay = pitch === 55 ? .55 : pitch === 52 ? .9 : 1.5;
            end = envelope(frame, at, .01, .42 * v, .002, decay, .0001, decay * .6);
          }
          break;
        }
        case 'bass': {
          const input = perNoteFilter(frame, 'lowpass', 260 + v * 900, 2.2);
          osc(frame, 'sawtooth', f, at, input);
          osc(frame, 'sine', f, at, input);
          if (input.frequency) input.frequency.setTargetAtTime(220 + v * 260, at + .01, .08);
          end = envelope(frame, at, dur, .7 * v, .004, .2, .75, .06);
          break;
        }
        case 'guitarL': case 'guitarR': {
          // A power chord from its root (root + fifth, and the octave on the right double); a velocity <= 92 is
          // palm-muted: darker before the amp and quickly damped.
          const palm = vel <= 92, right = role === 'guitarR';
          const input = perNoteFilter(frame, 'lowpass', palm ? 720 : 3000, palm ? 1.4 : .8);
          const cents = right ? 7 : -7;
          osc(frame, 'sawtooth', f, at, input, cents);
          osc(frame, 'sawtooth', f * 1.4983, at, input, -cents);
          if (right) osc(frame, 'square', f * 2, at, input, cents * .5);
          end = palm ? envelope(frame, at, dur, .5 * v, .002, .1, .32, .03)
            : envelope(frame, at, dur, .5 * v, .003, .6, .8, .05);
          break;
        }
        case 'lead': {
          const input = perNoteFilter(frame, 'lowpass', 3400, .9);
          const a = osc(frame, 'sawtooth', f, at, input), b = osc(frame, 'sawtooth', f, at, input, 8);
          if (dur > .45 && a.detune) {
            const lfo = context.createOscillator(), depth = context.createGain();
            lfo.frequency.value = 5.6; depth.gain.setValueAtTime(0, at); depth.gain.linearRampToValueAtTime(14, at + Math.min(.6, dur));
            lfo.connect(depth); depth.connect(a.detune); depth.connect(b.detune);
            frame.sources.push(lfo); frame.nodes.push(depth);
          }
          end = envelope(frame, at, dur, .42 * v, .006, .3, .85, .08);
          break;
        }
        case 'clean': {
          osc(frame, 'triangle', f, at);
          osc(frame, 'sine', f * 2, at, perNoteFilter(frame, 'lowpass', 2400, .7));
          end = envelope(frame, at, dur, .5 * v, .003, 1.4, .25, .3);
          break;
        }
        case 'uke': {
          // A plucked nylon string: triangle and its octave through a soft low-pass, a quick decay. The sampled
          // ukulele's zone replaces this (a gap until the bank has one).
          const input = perNoteFilter(frame, 'lowpass', 2200 + v * 1400, .8);
          osc(frame, 'triangle', f, at, input);
          osc(frame, 'sine', f * 2, at, input, 4);
          end = envelope(frame, at, dur, .5 * v, .002, .55, .12, .22);
          break;
        }
        case 'organ': {
          osc(frame, 'sine', f, at); osc(frame, 'sine', f * 2, at); osc(frame, 'triangle', f * 4, at, perNoteFilter(frame, 'lowpass', 3000, .7));
          end = envelope(frame, at, dur, .26 * v, .02, .2, .9, .25);
          break;
        }
        case 'strings': {
          const input = perNoteFilter(frame, 'lowpass', 2300, .6);
          osc(frame, 'sawtooth', f, at, input, -7); osc(frame, 'sawtooth', f, at, input, 7);
          end = envelope(frame, at, dur, .22 * v, .2, .4, .9, .35);
          break;
        }
        case 'brass': {
          const input = perNoteFilter(frame, 'lowpass', 420, 1.1);
          if (input.frequency) { input.frequency.setValueAtTime(420, at); input.frequency.linearRampToValueAtTime(2600, at + .07); input.frequency.setTargetAtTime(1700, at + .07, .15); }
          osc(frame, 'sawtooth', f, at, input); osc(frame, 'sawtooth', f, at, input, 5);
          end = envelope(frame, at, dur, .3 * v, .035, .3, .8, .14);
          break;
        }
        case 'choir': {
          const input = perNoteFilter(frame, 'bandpass', 880, .9);
          osc(frame, 'sawtooth', f, at, input, -5); osc(frame, 'triangle', f, at, input, 5);
          end = envelope(frame, at, dur, .55 * v, .28, .4, .9, .4);
          break;
        }
        case 'timpani': {
          const o = osc(frame, 'sine', f * 1.03, at);
          o.frequency.exponentialRampToValueAtTime(f, at + .12);
          osc(frame, 'triangle', f * 1.5, at, perNoteFilter(frame, 'lowpass', 600, .7));
          noiseSource(frame, at, perNoteFilter(frame, 'lowpass', 320, .7));
          end = envelope(frame, at, .02, .9 * v, .003, 1.5, .0001, .6);
          break;
        }
        case 'bells': {
          // Inharmonic partials with their own decays (a tubular bell).
          for (const [ratio, level, decay] of [[1, 1, 2.6], [2.76, .5, 1.4], [5.4, .28, .8], [8.93, .14, .4]]) {
            const g = context.createGain();
            g.gain.setValueAtTime(level, at); g.gain.setTargetAtTime(0, at, decay / 3);
            g.connect(frame.env); frame.nodes.push(g);
            osc(frame, 'sine', f * ratio, at, g);
          }
          end = envelope(frame, at, .02, .28 * v, .002, 2.6, .0001, 1.2);
          break;
        }
        default: {
          osc(frame, 'triangle', f, at);
          end = envelope(frame, at, dur, .3 * v, .01, .3, .7, .1);
        }
      }
      for (const s of frame.sources) { s.start(at); try { s.stop(end + .02); } catch { /* already stopped */ } }
      return { ...frame, end };
    }
    // --- score-sampler: zones -----------------------------------------------------------------------------------
    // bank.json (tools/bank/bank_build.lua): instruments in the order they are tried, each with roles and an optional
    // `when` (velMax, durMax in seconds); zones with a sprite, offset and length (s), root and key range (pitched) or
    // keys (drums), a velocity range, a round robin, a loop (s from the zone's start) and a gain. The device's tier:
    // every sprite on desktop, the sprites marked `phone` on phones.
    function prepareBank(spec) {
      const phone = phoneClass(), tierZones = spec.zones.filter(z => !phone || z.phone);
      const instruments = spec.instruments.map(inst => ({ ...inst, byPitch: new Map() }));
      const byId = new Map(instruments.map(inst => [inst.id, inst]));
      for (const z of tierZones) {
        const inst = byId.get(z.inst);
        if (!inst) continue;
        const keys = z.keys || Array.from({ length: z.hi - z.lo + 1 }, (_, i) => z.lo + i);
        for (const k of keys) { if (!inst.byPitch.has(k)) inst.byPitch.set(k, []); inst.byPitch.get(k).push(z); }
        if (z.root != null) { if (!inst.byRoot) inst.byRoot = new Map(); if (!inst.byRoot.has(z.root)) inst.byRoot.set(z.root, []); inst.byRoot.get(z.root).push(z); }
      }
      const sprites = spec.sprites.filter(s => !phone || s.phone);
      const budget = phone ? spec.budgets?.decodedPhone ?? 16e6 : spec.budgets?.decodedDesktop ?? 41e6;
      Object.assign(bankState, { present: true, tier: phone ? 'phone' : 'desktop', sprites: sprites.length, budget, zones: tierZones.length });
      return { spec, roles: spec.roles || {}, instruments, sprites, buffers: new Map(), rr: new Map(), coverage: new Map() };
    }
    // The instrument that plays a note (plan only: decode state does not matter): the first whose role, `when` and
    // zones (every chord tone of guitar parts) fit.
    function instrumentFor(role, pitch, vel, seconds) {
      const tones = role === 'drums' ? [0] : bank.roles[role]?.chord || [0];
      for (const inst of bank.instruments) {
        if (!inst.roles.includes(role)) continue;
        const w = inst.when;
        if (w && ((w.velMax != null && vel > w.velMax) || (w.durMax != null && seconds > w.durMax))) continue;
        if (tones.every(t => inst.byPitch.has(pitch + t))) return inst;
      }
      return null;
    }
    // Whether a section's track plays from the bank: only if the bank covers all its notes (one timbre per part).
    function trackSampled(seg, name, role, notes, bs) {
      const key = `${seg.song}/${seg.section}/${name}`;
      let ok = bank.coverage.get(key);
      if (ok === undefined) {
        ok = !!bank.roles[role] && notes.every(n => instrumentFor(role, n.pitch, n.vel, n.len * bs));
        bank.coverage.set(key, ok);
      }
      return ok;
    }
    // A decoded zone of `inst` for pitch and velocity: the velocity layer that contains it (else the nearest one
    // decoded), cycling its round robins.
    function zoneFor(inst, pitch, vel, shift = 0) {
      const list = inst.byPitch.get(pitch);
      if (!list) return null;
      let best = null, bestDistance = Infinity;
      for (const z of list) {
        if (!bank.buffers.has(z.sprite)) continue;
        const distance = vel < z.vlo ? z.vlo - vel : vel > z.vhi ? vel - z.vhi : 0;
        if (distance < bestDistance) { best = z; bestDistance = distance; }
      }
      if (!best) return null;
      const layer = list.filter(z => bank.buffers.has(z.sprite) && z.vlo === best.vlo && z.vhi === best.vhi && (z.root ?? z.keys?.[0]) === (best.root ?? best.keys?.[0]));
      if (layer.length < 2) return best;
      const key = `${inst.id}:${best.root ?? best.keys[0]}:${best.vlo}${shift ? ':R' : ''}`, n = bank.rr.get(key) || 0;
      bank.rr.set(key, n + 1);
      return layer[(n + shift) % layer.length];
    }
    // --- studio-production: the right guitar of a double plays another recording: the decoded zone of the
    // next-nearest root within `maxShift` semitones (its own round robin), else the same root's opposite round robin.
    function zoneAlt(inst, pitch, vel, maxShift) {
      const list = inst.byPitch.get(pitch);
      if (!list) return null;
      const home = list[0].root;
      if (home != null && inst.byRoot) {
        const roots = [...inst.byRoot.keys()].filter(r => r !== home && Math.abs(pitch - r) <= maxShift)
          .sort((a, b) => Math.abs(pitch - a) - Math.abs(pitch - b) || b - a);
        for (const r of roots) {
          const zs = inst.byRoot.get(r).filter(z => bank.buffers.has(z.sprite) && vel >= z.vlo && vel <= z.vhi);
          if (!zs.length) continue;
          const key = `${inst.id}:${r}:${zs[0].vlo}:alt`, n = bank.rr.get(key) || 0;
          bank.rr.set(key, n + 1);
          return zs[n % zs.length];
        }
      }
      return zoneFor(inst, pitch, vel, 1);
    }
    // A sampled voice, or null (no instrument, or a tone's zone not decoded yet: the synth plays the note).
    function sampleVoice(role, pitch, vel, at, dur, dest, pr = null) {
      const inst = instrumentFor(role, pitch, vel, dur);
      if (!inst) return null;
      const spec = bank.roles[role] || {}, tones = role === 'drums' ? [0] : spec.chord || [0];
      const zones = [];
      for (const t of tones) {
        const z = pr?.alt ? zoneAlt(inst, pitch + t, vel, pr.alt) : zoneFor(inst, pitch + t, vel);
        if (!z) { bankState.synth++; return null; }
        zones.push(z);
      }
      bankState.sampled++;
      if (pr) { prodTrace.push({ role, pitch, at, zones: zones.map(z => z.id) }); if (prodTrace.length > 512) prodTrace.shift(); }
      const v = vel / 127, frame = voiceFrame(pr?.input ? twin(dest, pr.input) : dest.sampled || dest, at);
      // Palm-muted guitar (velocity <= 92) keeps the synth's darker pre-amp colour; the staccato zones damp it.
      const input = (role === 'guitarL' || role === 'guitarR') && vel <= 92 ? perNoteFilter(frame, 'lowpass', 1800, .9) : frame.env;
      let stopAt = Infinity, looped = false;
      zones.forEach((z, i) => {
        const buffer = bank.buffers.get(z.sprite), src = context.createBufferSource();
        const cents = (spec.cents || 0) * (i % 2 ? -1 : 1);
        let rate = z.keys ? 1 : 2 ** ((pitch + tones[i] - z.root) / 12 + cents / 1200);
        if (pr?.cents) rate *= 2 ** (pr.cents / 1200);
        src.buffer = buffer;
        src.playbackRate.value = rate;
        src.connect(input);
        frame.sources.push(src);
        src.zone = z;
        if (z.loop && z.art === 'sus') {
          src.loop = true; src.loopStart = z.offset + z.loop[0]; src.loopEnd = z.offset + z.loop[1]; looped = true;
        } else stopAt = Math.min(stopAt, at + z.length / rate);
      });
      let level = (spec.level ?? .5) * 10 ** ((zones[0].gainDb || 0) / 20) * (.35 + .65 * v);
      if (pr?.levelDb) level *= dbGain(pr.levelDb);
      const g = frame.env.gain;
      g.setValueAtTime(level, at);
      let end;
      if (inst.art === 'hit') end = stopAt;
      else {
        const release = zones[0].release ?? .06, off = at + Math.max(.005, dur);
        g.setTargetAtTime(0, off, release / 3);
        end = Math.min(off + release * 2, looped ? Infinity : stopAt);
      }
      for (const s of frame.sources) {
        const z = s.zone;
        s.start(at, z.offset, s.loop ? undefined : z.length);
        try { s.stop(end + .005); } catch { /* already stopped */ }
      }
      return { ...frame, end, sampled: true };
    }
    // --- bass-tone: the sampled bass bus gets its amp chain (design §12.12) when the bank is prepared, before any
    // sampled note can play. The synth's buses never change, and with the bank off this never runs.
    function installTone(tone) {
      if (toneGraph || !buses.bassSampled || !bassPost) return;
      const graph = bassTone(context, tone, { phone: phoneClass() });
      if (!graph) return;
      buses.bassSampled.disconnect();
      buses.bassSampled.connect(graph.input);
      graph.output.connect(bassPost);
      toneGraph = graph;
      shaperLatency(graph.spec.oversample, context.sampleRate || 48000).then(graph.align);
      bankState.tone = tone.name || 'tone';
    }
    // --- studio-production: the live chain (`prod`), built once per configuration (rung, tier, stages off). A change
    // builds the new one and crossfades the score's output over 50 ms; the old one keeps its sounding voices and is
    // disconnected 8 s later. Sampled voices reach it through per-track twin gains (masked with their track).
    let prodWant = prodChoice(), prod = null, direct = null, echoSet = false;
    const prodTrace = [];   // the last 512 produced sampled notes { role, pitch, at, zones } (tests and the meter)
    const retired = [];
    const prodData = () => bank?.spec?.production || bankSpecValue?.production || null;
    function prodRung() {
      const spec = prodData();
      if (!spec) return 0;
      const r = prodWant.rung ?? spec.default ?? 0;
      return Math.max(0, Math.min(spec.rungs.length - 1, Math.round(r) || 0));
    }
    const ramp = (param, value, at) => { param.cancelScheduledValues?.(at); param.setTargetAtTime(value, at, .05 / 3); };
    function twin(dest, input) {
      if (!dest.twins) dest.twins = new Map();
      let t = dest.twins.get(input);
      if (!t) {
        t = gainNode(1); t.connect(input); dest.twins.set(input, t);
        (input.owner || prod)?.twins.push([dest, input, t]);
      }
      return t;
    }
    // The generated band room: seeded stereo noise decaying -60 dB over `seconds`, faded in over 8 ms, plus `early`
    // discrete reflections in the first 60 ms, different per channel. No file, no licence (research §7.2).
    function roomReverb(R) {
      const conv = node('createConvolver');
      if (!conv || typeof context.createBuffer !== 'function') return null;
      const rate = context.sampleRate || 48000, length = Math.floor(rate * clamp(R.seconds, .1, 1.5, .45));
      const ir = context.createBuffer(2, length, rate);
      let seed = Number.isFinite(R.seed) ? R.seed : 1983;
      const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
      const early = Math.round(clamp(R.early, 0, 16, 6)), onset = rate * .008;
      for (let ch = 0; ch < 2; ch++) {
        const d = ir.getChannelData(ch);
        for (let i = 0; i < length; i++) d[i] = (2 * rnd() - 1) * Math.exp(-6.9 * i / length) * Math.min(1, i / onset) * clamp(R.tail, 0, 1, .5);
        for (let k = 0; k < early; k++) {
          const ms = 3 + rnd() * 57, i = Math.min(length - 1, Math.round(ms / 1000 * rate));
          d[i] += (rnd() < .5 ? -1 : 1) * .9 * (1 - ms / 80);
        }
      }
      conv.buffer = ir;
      return conv;
    }
    function buildProduction(cfg) {
      const S = cfg.stages, inst = { cfg, nodes: [], twins: [], fades: [], latency: { drums: 0, guitar: 0 }, base: {} };
      const keep = n => { if (n) { n.owner = inst; inst.nodes.push(n); } return n; };
      const g = v => keep(gainNode(v));
      const bq = ([type, f, q, db]) => keep(filter(type, f, q, db));
      const series = (from, list) => { let at = from; for (const n of list) if (n) { at.connect(n); at = n; } return at; };
      const pan = v => { const p = keep(node('createStereoPanner')); if (p) p.pan.value = v; return p; };
      // A compressor between a pad (`inputDb`: the score's buses run hot, and a threshold cannot pass 0 dBFS) and the
      // inverse of the pad and of its automatic make-up gain (Chromium: (1 / gain at 0 dBFS) ^ 0.6), so every stage is
      // unity for quiet signals and its level is the data's, not the compressor's.
      const compChain = c => {
        const cs = compSpec(c), k = cs && keep(node('createDynamicsCompressor'));
        if (!k) return [];
        for (const key of ['threshold', 'knee', 'ratio', 'attack', 'release']) if (k[key]) k[key].value = cs[key];
        const makeup = .6 * -cs.threshold * (1 - 1 / cs.ratio);
        return cs.inputDb ? [g(dbGain(cs.inputDb)), k, g(dbGain(-cs.inputDb - makeup))] : [k, g(dbGain(-makeup))];
      };
      const hallSend = (from, amount) => { if (hall?.conv && amount > 0) { const s = g(amount); from.connect(s); s.connect(hall.conv); } };
      // Master: mix -> glue -> tilt -> the rung's level -> fade -> out (the section trim).
      const mixIn = g(1);
      let m = mixIn;
      if (S.glue) { const c = compChain(S.glue.comp); inst.glueComp = c.find(n => n.ratio) || null; m = series(m, c); }
      if (S.tilt) {
        const T = S.tilt, ls = Array.isArray(T.lowShelf) ? T.lowShelf : [120, 0], hs = Array.isArray(T.highShelf) ? T.highShelf : [6000, 0];
        m = series(m, [bq(['highpass', clamp(T.highpass, 10, 200, 30), -3.0103, 0]), bq(['lowshelf', clamp(ls[0], 20, 1000, 120), .7, clamp(ls[1], -12, 12, 0)]),
          bq(['highshelf', clamp(hs[0], 1000, 16000, 6000), .7, clamp(hs[1], -12, 12, 0)])]);
      }
      // Every master path has the same latency (one look-ahead), so a crossfade between two chains, or with the
      // direct path, never sums a signal with a late copy of itself.
      if (!S.glue) { const pad = keep(node('createDelay', .05)); if (pad) { pad.delayTime.value = COMP_LATENCY; m.connect(pad); m = pad; } }
      const level = g(dbGain(cfg.outputDb)), master = g(0);
      m.connect(level); level.connect(master); master.connect(out);
      mix.connect(mixIn);
      inst.master = master; inst.fades.push([master, 1]);
      // The room (desktop: its own short convolver; phone: the room's sends go to the hall, one convolver).
      let roomIn = null;
      if (S.room) {
        const R = S.room;
        if (R.convolver !== false) {
          const conv = keep(roomReverb(R));
          if (conv) {
            roomIn = conv; inst.base.room = clamp(R.wet, 0, 8, 3); inst.roomWet = g(inst.base.room);
            conv.connect(inst.roomWet); inst.roomWet.connect(mix);
          }
        } else if (hall?.conv) { roomIn = g(clamp(R.phoneHall, 0, 2, .5)); roomIn.connect(hall.conv); }
      }
      const sends = S.room?.sends || {};
      const roomSend = (from, amount) => { if (roomIn && amount > 0) { const s = g(amount); from.connect(s); s.connect(roomIn); return s; } return null; };
      if (roomIn && bassPost && clamp(sends.bass, 0, 1, 0) > 0) {
        const s = g(0); bassPost.connect(s); s.connect(roomIn); inst.fades.push([s, clamp(sends.bass, 0, 1, 0)]);
      }
      // The hall: pre-delay and a band-limited return, crossfaded with its plain return (delay and convolution commute,
      // so the pre-delay sits on the return).
      if (S.hall && hall?.wet) {
        if (!hall.direct) { hall.wet.disconnect(); hall.direct = gainNode(1); hall.wet.connect(hall.direct); hall.direct.connect(mix); }
        const pre = keep(node('createDelay', .2));
        if (pre) {
          pre.delayTime.value = clamp(S.hall.predelay, 0, .15, .02);
          hall.wet.connect(pre);
          inst.base.hall = dbGain(clamp(S.hall.returnDb, -12, 12, 0));
          inst.hallGain = g(inst.base.hall);
          const fade = g(0);
          series(pre, eqSpec(S.hall.return).map(bq)).connect(inst.hallGain); inst.hallGain.connect(fade); fade.connect(mix);
          inst.fades.push([fade, 1]);
        }
      }
      // Carving: the sampled pads (organ, brass, choir, strings), clean guitar and percussion through their EQ slot.
      if (S.carve) {
        inst.carve = {};
        for (const [name, list] of Object.entries(S.carve.buses || {})) {
          if (!buses[name] || name === 'drums' || name.startsWith('guitar') || name.startsWith('bass')) continue;
          const i = g(1);
          series(i, eqSpec(list).map(bq)).connect(buses[name]);
          inst.carve[name] = i;
        }
      }
      // The rhythm guitars, sampled: a twin of the synth's amp per side, with a compressor before the drive (the DI
      // decays; the amp should hold it), the cabinet and the level from data, and the double's pans.
      if (S.amp || S.double) {
        const A = S.amp || {}, D = S.double || {}, two = (v, i, lo, hi, d) => clamp(Array.isArray(v) ? v[i] : v, lo, hi, d[i]);
        const comp = compChain(A.comp);
        if (comp.length) inst.latency.guitar = COMP_LATENCY;
        inst.gtr = {}; inst.driveIn = {};
        [['guitarL', -1, 0], ['guitarR', 1, 1]].forEach(([role, side, i], k) => {
          const input = g(1), output = g(.42 * dbGain(clamp(A.levelDb, -12, 12, 0)));
          const c = k === 0 ? comp : compChain(A.comp), driveIn = g(clamp(A.input, 0, 8, 3.2));
          // A compressor outputs stereo; the side stays mono so its panner pans (not balances) on every tier.
          driveIn.channelCount = 1; driveIn.channelCountMode = 'explicit'; driveIn.channelInterpretation = 'speakers';
          inst.driveIn[role] = driveIn;   // the meter's tap: the first shaper's input
          series(input, [bq(['highpass', clamp(A.highpass, 20, 400, 110), -3.0103, 0]), ...c, driveIn,
            keep(shaper(two(A.drive, i, 1, 30, [5.5, 6.2]), two(A.bias, i, -.3, .3, [.12, -.08]))), g(.9), keep(shaper(clamp(A.drive2, 1, 30, 2.2), 0)),
            ...eqSpec(A.cab).map(bq), bq(['peaking', two(A.presence, i, 500, 8000, [2400, 2900]), .9, clamp(A.presenceDb, -12, 12, 4)]),
            bq(['lowpass', clamp(A.cabLowpass, 1000, 16000, 5500), -3.0103, 0]), pan(side * clamp(D.pan, 0, 1, .65)), output]).connect(mix);
          hallSend(output, .06);
          roomSend(output, clamp(sends.guitar, 0, 1, 0));
          input.owner = inst;
          inst.gtr[role] = input;
        });
      }
      // The kit: a bus per piece (level, EQ), a panner per distinct pan, then dry plus a parallel compressor.
      if (S.kit) {
        const K = S.kit, eqMax = Math.round(clamp(K.eqMax, 0, 6, 3)), sum = g(1);
        inst.kit = { byKey: new Map(), sum };
        for (const [name, p] of Object.entries(K.pieces || {})) {
          const pieceIn = g(dbGain(clamp(p.gainDb, -12, 12, 0)));
          series(pieceIn, eqSpec(p.eq, eqMax).map(bq)).connect(sum);
          const byPan = new Map();
          for (const key of p.keys || []) {
            const pv = clamp(p.pan && typeof p.pan === 'object' ? p.pan[key] : p.pan, -1, 1, 0);
            let input = byPan.get(pv);
            if (!input) { input = pan(pv) || pieceIn; if (input !== pieceIn) input.connect(pieceIn); byPan.set(pv, input); }
            inst.kit.byKey.set(Number(key), { input, piece: name });
          }
        }
        const kitOut = g(1);
        let split = sum;
        // Album: a drum-bus compressor in series before the split (both paths see it, so they stay in phase).
        if (S.kitComp?.bus) { const bc = compChain(S.kitComp.bus); if (bc.length) { split = series(sum, bc); inst.latency.drums += COMP_LATENCY; inst.kitBusComp = bc.find(n => n.ratio) || null; } }
        if (S.kitComp) {
          const dry = keep(node('createDelay', .05));
          if (dry) { dry.delayTime.value = COMP_LATENCY; split.connect(dry); dry.connect(kitOut); inst.latency.drums += COMP_LATENCY; } else split.connect(kitOut);
          inst.base.kit = dbGain(clamp(S.kitComp.blendDb, -40, 12, -8));
          inst.kitBlend = g(inst.base.kit);
          const kc = compChain(S.kitComp.comp);
          inst.kitComp = kc.find(n => n.ratio) || null;
          series(split, [...kc, inst.kitBlend]).connect(kitOut);
        } else split.connect(kitOut);
        const kitLevel = g(.9 * dbGain(clamp(K.levelDb, -12, 12, 0)));
        kitOut.connect(kitLevel); kitLevel.connect(mix);
        hallSend(kitOut, .1);
        roomSend(kitOut, clamp(sends.drums, 0, 1, 0));
      }
      return inst;
    }
    function disposeProduction(inst) {
      for (const [dest, input, t] of inst.twins) { try { t.disconnect(); } catch { /* detached */ } dest.twins?.delete(input); }
      for (const n of inst.nodes) { try { n.disconnect(); } catch { /* detached */ } }
      inst.nodes = []; inst.twins = [];
    }
    // Builds or retires the chain for the wanted configuration from `at` (the scheduled edge: notes already scheduled
    // keep the old routing).
    function refreshProduction(at) {
      if (!context || !mix) return;
      const spec = prodData();
      const cfg = bankOn && spec ? productionSpec(spec, prodRung(), { phone: phoneClass(), off: prodWant.off }) : null;
      const want = cfg && cfg.rung > 0 ? cfg : null;
      if ((prod?.cfg.key ?? null) === (want?.key ?? null)) return;
      const t = Math.max(at ?? 0, context.currentTime);
      // Nothing sounds yet (the usual case: the chain is built as bank.json arrives, before the first note): switch at
      // once. Otherwise crossfade over 50 ms.
      const quiet = !current && !pending && voices.size === 0;
      const set = (param, value) => { if (quiet) { param.cancelScheduledValues?.(0); param.value = value; } else ramp(param, value, t); };
      if (want && !direct) {
        // The direct path carries the same latency as a chain (one look-ahead). Inserting that delay into a live path
        // would jump the music by 6 ms, so mid-music its pad goes in once the path has faded out (tick()).
        mix.disconnect(); direct = gainNode(1); mix.connect(direct);
        direct.pad = node('createDelay', .05);
        if (direct.pad) direct.pad.delayTime.value = COMP_LATENCY;
        if (quiet && direct.pad) { direct.connect(direct.pad); direct.pad.connect(out); } else { direct.connect(out); direct.padAt = direct.pad ? t + .3 : null; }
      }
      if (prod) { for (const [gn] of prod.fades) ramp(gn.gain, 0, t); retired.push({ inst: prod, at: t + 8 }); }
      prod = want ? buildProduction(want) : null;
      if (prod) for (const [gn, v] of prod.fades) set(gn.gain, v);
      if (direct) set(direct.gain, prod ? 0 : 1);
      if (hall?.direct) set(hall.direct.gain, prod?.hallGain ? 0 : 1);
      setEcho(t);
      applyVariant(t);
      pickTrims();
      applyTrim(t);
    }
    // The lead's echo on the playing section's tempo (a dotted eighth by default) while the chain has `echo`.
    function setEcho(at) {
      if (!leadDelay) return;
      const E = prod?.cfg.stages.echo;
      if (E && current) { leadDelay.delayTime.setTargetAtTime(clamp(E.beats, .25, 2, .75) * beatSeconds(current.song), at, .02); echoSet = true; }
      else if (echoSet) { leadDelay.delayTime.setTargetAtTime(.3, at, .02); echoSet = false; }
    }
    // Per-song variants (data only): the hall, the room, the kit's parallel blend and the pads, in dB re the preset.
    function applyVariant(at) {
      if (!prod || !current) return;
      const family = current.songSpec?.form === 'carrier' ? 'c' : String(current.song).split('-')[0];
      const v = prod.cfg.variants[family] || {};
      const set = (gn, base, db) => { if (gn) { gn.gain.cancelScheduledValues?.(at); gn.gain.setTargetAtTime(base * dbGain(clamp(db, -6, 6, 0)), at, .1); } };
      set(prod.hallGain, prod.base.hall, v.hallDb); set(prod.roomWet, prod.base.room, v.roomDb);
      set(prod.kitBlend, prod.base.kit, v.kitDb); set(prod.carve?.pad, 1, v.padDb);
      prod.variant = family;
    }
    const drumPiece = (cfg, pitch) => {
      for (const [name, p] of Object.entries(cfg.all.kit?.pieces || {})) if ((p.keys || []).map(Number).includes(pitch)) return name;
      return 'kit';
    };
    // One note's production: { shift (s), levelDb, cents, alt (the double's max root shift), input (a chain input) }.
    function prodNote(seg, name, role, n) {
      const cfg = prod.cfg, S = cfg.stages, key = `${seg.song}:${seg.section}`;
      const out = { shift: 0, levelDb: 0, cents: 0, alt: 0, input: null };
      const u = (...p) => hash01(cfg.seed, key, ...p) * 2 - 1;
      const guitar = role === 'guitarL' || role === 'guitarR';
      if (role === 'drums') {
        const piece = prod.kit?.byKey.get(n.pitch);
        if (prod.kit) { out.input = piece ? piece.input : prod.kit.sum; out.shift -= prod.latency.drums; }
        if (S.human) {
          const H = S.human, p = piece?.piece || drumPiece(cfg, n.pitch);
          out.shift += clamp(H.ms?.[p], 0, 20, 0) / 1000 * u(p === 'kick' ? 'kit' : p, n.beat);
          out.levelDb += clamp(H.levelDb?.drums, 0, 6, 0) * u('lv', p, n.beat, n.pitch);
          out.cents += clamp(H.cents?.drums, 0, 50, 0) * u('ct', p, n.beat, n.pitch);
        }
      } else if (guitar) {
        if (prod.gtr) { out.input = prod.gtr[role]; out.shift -= prod.latency.guitar; }
        if (S.double) {
          const D = S.double, right = role === 'guitarR', [lo, hi] = (right ? D.spreadMs?.R : D.spreadMs?.L) || [0, 0];
          out.shift += (clamp(lo, 0, 15, 0) + (clamp(hi, 0, 15, 0) - clamp(lo, 0, 15, 0)) * hash01(cfg.seed, key, role, n.beat, n.pitch)) / 1000;
          out.levelDb += clamp(D.levelDb, 0, 6, 0) * u(role, 'lv', n.beat, n.pitch);
          if (right && D.otherRoot) out.alt = clamp(D.maxShift, 1, 6, 3);
        }
      } else if (role === 'bass') {
        if (S.human) out.shift += clamp(S.human.ms?.bass, 0, 20, 0) / 1000 * u('kit', n.beat);   // the bass follows the kick
      } else if (prod.carve?.[roleBus[role]]) out.input = prod.carve[roleBus[role]];
      return out;
    }
    function productionState() {
      const spec = prodData();
      return { available: !!spec, rung: prod?.cfg.rung ?? 0, name: prod?.cfg.name ?? (spec?.rungs?.[0]?.name ?? 'raw'), wanted: prodWant.rung,
        default: spec?.default ?? null, off: [...prodWant.off], stages: Object.keys(prod?.cfg.stages || {}), outputDb: prod?.cfg.outputDb ?? 0,
        trimDb, variant: prod?.variant ?? null, tier: prod ? (prod.cfg.phone ? 'phone' : 'desktop') : null, rungs: (spec?.rungs || []).map(r => r.name),
        latency: prod ? { ...prod.latency } : null, nodes: prod?.nodes.length ?? 0 };
    }
    // The console's PRODUCTION row and `?prod`: { rung (0-5, or null for the data's default), off: [groups] }.
    function setProduction(choice = {}) {
      const r = choice.rung === undefined ? prodWant.rung : choice.rung === null ? null : Math.round(Number(choice.rung));
      prodWant = { rung: Number.isFinite(r) ? r : null, off: Array.isArray(choice.off) ? choice.off.filter(x => PROD_GROUPS.includes(x)) : prodWant.off };
      try { storage()?.setItem(PROD_KEY, JSON.stringify(prodWant)); } catch { /* private mode */ }
      refreshProduction(Math.max(scheduledUntil, context?.currentTime ?? 0));
      return productionState();
    }
    // Progressive loading: one sprite at a time in bank.json's order (fetch, decode), within the tier's decoded budget.
    async function loadBank() {
      const spec = await bankSpec();
      if (!spec || !context || failed) return;
      if (typeof context.decodeAudioData !== 'function') { bankState.error = 'no decodeAudioData'; return; }
      try { bank = prepareBank(spec); } catch (error) { bankState.error = String(error?.message || error); bank = null; return; }
      installTone(spec.roles?.bass?.tone);
      refreshProduction(context.currentTime);
      for (const sprite of bank.sprites) {
        if (bankState.decodedBytes + sprite.decodedBytes > bankState.budget) { bankState.skipped++; continue; }
        try {
          const res = await fetch(new URL(sprite.file, bankRoot));
          if (!res.ok) throw new Error(`${sprite.file} unavailable`);
          const bytes = await res.arrayBuffer();
          // Safari before 18.4 cannot decode Opus: the sprite fails and its notes stay synthesized (design §11.8).
          const buffer = await new Promise((resolve, reject) => {
            const p = context.decodeAudioData(bytes, resolve, reject);
            if (p && typeof p.then === 'function') p.then(resolve, reject);
          });
          bank.buffers.set(sprite.file, buffer);
          bankState.loaded++;
          bankState.decodedBytes += buffer.length * buffer.numberOfChannels * 4;
          bankState.ready = bank.spec.zones.filter(z => bank.buffers.has(z.sprite)).length;
        } catch (error) { bankState.failedSprites++; bankState.error = String(error?.message || error); }
      }
    }
    const priority = role => (role === 'organ' || role === 'strings' || role === 'brass' || role === 'choir' || role === 'brood') ? 0
      : (role === 'lead' || role === 'clean' || role === 'bells' || role === 'uke' || role === 'grunt' || role === 'warcry') ? 1 : role === 'bass' ? 3 : 2;
    const mono = role => role === 'lead' || role === 'bass';
    function releaseVoice(entry, at, seconds = .03) {
      if (entry.released) return;
      entry.released = true;
      if (entry.at >= at - 1e-4) {
        // Not started yet: it never plays.
        for (const s of entry.sources) { try { s.stop(at); } catch { /* stopped */ } }
        return;
      }
      const g = entry.env.gain;
      g.cancelScheduledValues?.(at);
      g.setTargetAtTime(0, at, seconds / 3);
      for (const s of entry.sources) { try { s.stop(at + seconds * 1.5 + .01); } catch { /* stopped */ } }
      entry.end = Math.min(entry.end, at + seconds * 1.5);
    }
    function play(trackName, role, pitch, vel, at, dur, dest, seg, sample = true, pr = null) {
      const now = context.currentTime;
      if (at < now - .01) return null;
      if (sampledOnly(role) && !(bankOn && bank && sample)) return null;   // demon-choir: silent without the bank
      const isKickSnare = role === 'drums' && (pitch === 35 || pitch === 36 || pitch === 38 || pitch === 40);
      // Choke and mono rules, then the cap.
      let sounding = 0, victim = null;
      for (const v of voices) {
        if (v.end <= now) { voices.delete(v); continue; }
        if (!v.released && v.track === trackName && v.dest === dest && (v.pitch === pitch || mono(role)) && v.at < at + 1e-6) releaseVoice(v, at, .008);
        if (!v.released && v.end > at) {
          sounding++;
          if (v.priority < 3 && !v.kickSnare && (!victim || v.priority < victim.priority || (v.priority === victim.priority && v.at < victim.at))) victim = v;
        }
      }
      const voice = makeVoice(role, pitch, vel, at, dur, dest, sample, pr);
      if (!voice) return null;   // a sampled-only note whose zone has not decoded: it rests, and steals nothing
      if (sounding >= cap && victim) { releaseVoice(victim, at, .02); stolen++; }
      const entry = { ...voice, track: trackName, pitch, at, priority: isKickSnare ? 3 : priority(role), kickSnare: isKickSnare, dest, seg };
      voices.add(entry);
      const last = voice.sources[voice.sources.length - 1];
      if (last) last.onended = () => { voices.delete(entry); for (const n of [...entry.sources, ...entry.nodes]) { try { n.disconnect(); } catch { /* detached */ } } };
      return entry;
    }

    // --- scheduling ---------------------------------------------------------------------------------------------
    // Schedules the notes of `seg` that start in [a, b).
    function scheduleNotes(seg, a, b) {
      const len = seg.spec.bars * 4, hold = (seg.spec.hold || 0) * 4, bs = beatSeconds(seg.song);
      let g0 = segBeat(seg, a);
      const g1 = segBeat(seg, b);
      let guard = 0;
      while (g0 < g1 - 1e-9 && guard++ < 64) {
        let local, span;
        if (seg.spec.kind === 'loop') { local = ((g0 % len) + len) % len; span = len - local; }
        else if (g0 < len) { local = g0; span = len - g0; }
        else if (hold > 0) { local = len + (g0 - len) % hold; span = len + hold - local; }
        else return;
        const take = Math.min(span, g1 - g0);
        const origin = segTime(seg, g0) - local * bs;   // time of local beat 0 in this piece
        for (const [name, notes] of Object.entries(seg.data.score.tracks)) {
          if (!audible.has(name)) continue;
          const role = manifest.tracks[name]?.role || 'lead';
          const dest = trackGain(name);
          const sample = bankOn && !!bank && trackSampled(seg, name, role, notes, bs);
          if (!sample && sampledOnly(role)) continue;   // demon-choir: a brood or grunt track rests without its zones
          for (let i = lowerBound(notes, local); i < notes.length && notes[i].beat < local + take - 1e-9; i++) {
            const n = notes[i];
            if (breaks.length && resting(origin + n.beat * bs)) continue;
            // --- studio-production: timing, level and the double per note (sampled tracks, rung > 0 only).
            const pr = sample && prod ? prodNote(seg, name, role, n) : null;
            let at = origin + n.beat * bs;
            if (pr) at = Math.max(at + pr.shift, at <= seg.startAt + 1e-6 ? seg.startAt : -Infinity, context.currentTime);
            play(name, role, n.pitch, n.vel, at, n.len * bs, dest, seg.id, sample, pr);
          }
        }
        g0 += take;
      }
    }
    function enter(move, at) {
      const song = songs.get(move.song);
      const data = song?.sections.get(move.section);
      if (!data) {
        // Its song is still loading: the section being left holds, and the move runs once the song has loaded.
        if (current) current.stalled = true;
        wanted = { ...move, at: -1 };
        return;
      }
      const old = current;
      if (old) for (const v of voices) if (v.seg === old.id && v.end > at) releaseVoice(v, at, .03);
      let entry = 0;
      if (move.enter === 'same' && old) {
        const g = Math.round(segBeat(old, at)), oldLen = old.spec.bars * 4, len = data.spec.bars * 4;
        const local = old.spec.kind === 'loop' ? ((g % oldLen) + oldLen) % oldLen : g;
        entry = ((local % len) + len) % len;
      }
      current = { id: ++segment, song: move.song, section: move.section, startAt: at, entry, spec: data.spec, data, songSpec: song.spec,
        then: move.then || null };
      applyMask(at);
      applyTrim(at);
      worldize(at, data.spec.fx === 'worldized');
      if (prod || echoSet) { setEcho(at); applyVariant(at); }
      moveLog.push({ song: move.song, section: move.section, at, entry, requestedAt: move.requestedAt, reason: move.reason || null });
      if (moveLog.length > 16) moveLog.shift();
    }
    function tick(until) {
      if (!context) return;
      const now = context.currentTime;
      while (retired.length && retired[0].at <= now) disposeProduction(retired.shift().inst);
      if (direct?.padAt && now >= direct.padAt && prod) { direct.disconnect(); direct.connect(direct.pad); direct.pad.connect(out); direct.padAt = null; }
      if (scheduledUntil < now) scheduledUntil = now;  // fell behind (a long frame): never schedule into the past
      let guard = 0;
      while (scheduledUntil < until - 1e-9 && guard++ < 64) {
        let end = until;
        const edge = boundary(current);
        if (pending && pending.at < end) end = Math.max(scheduledUntil, pending.at);
        if (edge < end) end = Math.max(scheduledUntil, edge);
        if (maskEvents.length && maskEvents[0].at < end) end = Math.max(scheduledUntil, maskEvents[0].at);
        if (current && end > scheduledUntil) scheduleNotes(current, scheduledUntil, end);
        scheduledUntil = end;
        // What happens at `end`, in order: mask changes, then a pending move (it wins over an auto-advance).
        while (maskEvents.length && maskEvents[0].at <= end + 1e-9) {
          const e = maskEvents.shift();
          for (const key of ['tier', 'variant', 'fleet', 'power']) if (e[key] !== undefined) mask[key] = e[key];
          applyMask(e.at);
          applyTrim(e.at);
        }
        if (pending && pending.at <= end + 1e-9) {
          const move = pending; pending = null;
          enter(move, move.at);
        }
        else if (current && boundary(current) <= end + 1e-9) enter({ ...successor(current), enter: 'start', reason: 'end' }, boundary(current));
      }
    }
    // A requested time at or after what is already scheduled (else the next line after it).
    function settle(at, quantum) {
      const floor = Math.max(scheduledUntil, context.currentTime + MARGIN);
      if (at >= floor - 1e-9) return at;
      slipped++;
      const beats = quantum === 'beat' ? 1 : quantum === 'now' ? 0 : 4;
      return current && beats ? nextLine(current, floor, beats) : floor;
    }
    function resolve(move) {
      const now = context.currentTime, floor = Math.max(scheduledUntil, now + MARGIN);
      if (move.quantum === 'now') return now + MARGIN;
      if (typeof move.at === 'number' && move.at >= 0) return settle(move.at, move.quantum);
      if (current) return nextLine(current, floor, move.quantum === 'beat' ? 1 : 4);
      return floor;
    }
    // A move from SongDirector: { song, section?, at, quantum, enter, tier?, variant?, fleet?, then?, reason }.
    // Returns the time it lands on, -1 while the score, the move's song or the audio context is not ready (it runs
    // once they are), or -2 when the score failed to load (the game is silent then).
    function move(m) {
      if (failed) return -2;
      if (!ready() || (m.section && !loaded(m.song))) { wanted = m.section ? m : (wanted ? { ...wanted, ...maskOf(m) } : null); return -1; }
      const startsScore = !current && !pending && m.section;
      if (!m.section && !current && !pending) return -1;
      const at = resolve(m);
      // A `now` move cancels what was scheduled past it (enter() releases those notes before they start).
      if (m.quantum === 'now' && at < scheduledUntil) scheduledUntil = Math.max(context.currentTime, at);
      const mk = maskOf(m);
      if (Object.keys(mk).length) {
        maskEvents = maskEvents.filter(e => e.at < at - 1e-9);   // the latest request wins
        maskEvents.push({ at, ...mk });
      }
      if (m.section) pending = { ...m, at, requestedAt: context.currentTime };
      if (startsScore) scheduledUntil = Math.max(scheduledUntil, context.currentTime);
      return at;
    }
    function maskOf(m) {
      const out = {};
      if (m.tier !== undefined && m.tier !== null) out.tier = Math.min(4, Math.max(1, Math.round(m.tier)));
      if (m.variant) out.variant = m.variant;
      if (m.fleet !== undefined && m.fleet !== null) out.fleet = !!m.fleet;
      return out;
    }
    function flushWanted() {
      if (!wanted || failed || !ready()) return;
      if (wanted.section && !loaded(wanted.song)) return;
      const w = wanted; wanted = null;
      move({ ...w, at: -1 });
    }
    // The worldized chain: the band-pass closes in over a beat or so while a worldized section plays, and opens
    // again when the next one starts.
    function worldize(at, on) {
      if (!fx || fx.on === on) return;
      fx.on = on;
      const glide = on ? .6 : .08;
      fx.low.frequency.cancelScheduledValues?.(at); fx.high.frequency.cancelScheduledValues?.(at);
      fx.low.frequency.setTargetAtTime(on ? 300 : 20, at, glide / 3);
      fx.high.frequency.setTargetAtTime(on ? 4000 : 20000, at, glide / 3);
      fx.stereo.gain.setTargetAtTime(on ? 0 : 1, at, glide / 3);
      fx.mono.gain.setTargetAtTime(on ? 1 : 0, at, glide / 3);
    }
    // --- bonus-music: a stinger's `break` [from, to] (beats from its anchor) is a stop-time. The playing section's
    // notes that would sound in it are released at `from` (60 ms) or never start, and none is scheduled inside it;
    // the section's grid runs on, so the band comes back on the line at `to`.
    function resting(t) { return breaks.some(b => t >= b.from - 1e-6 && t < b.to - 1e-6); }
    function rest(from, to) {
      const now = context.currentTime;
      breaks = breaks.filter(b => b.to > now);
      breaks.push({ from, to });
      for (const v of voices) if (current && v.seg === current.id && !v.released && v.end > from) releaseVoice(v, Math.max(from, v.at), .06);
    }
    // Stingers: the accent's score in the playing section's key, on its grid. An unknown name plays nothing (null).
    // --- round8: `inSeconds` (optional) lands the stinger on a moment, e.g. a dive war cry's dive start: on the
    // stinger's grid line nearest it within 0.3 s, else at `fallbackIn` (the tell), never before now + MARGIN.
    function accent(name, inSeconds, fallbackIn) {
      if (!ready() || !current) return null;
      const stingName = manifest.accents[name];
      const sting = stingName && manifest.stingers[stingName];
      if (!sting) return null;
      const now = context.currentTime, bs = beatSeconds(current.song);
      const last = lastSting.get(stingName) ?? -Infinity;
      if (now - last < (sting.spacing || 1) * bs) return null;
      // --- demon-choir: a stinger of sampled-only tracks needs the bank; one marked `speech: yield` gives way to a
      // radio line (the radio outranks the music's war cries: mix-balance's speech duck is holding).
      if (sting.notes.every(n => sampledOnly(manifest.tracks[n.track]?.role)) && !(bankOn && bank)) return null;
      if (sting.speech === 'yield' && host.speaking?.()) return null;
      const lifeLoss = host.lifeLoss?.includes(name);
      const live = stingLog.filter(s => s.end > now).length;
      if (live >= 2 && !lifeLoss && !sting.always) return null;
      const lead = Math.min(0, ...sting.notes.map(n => n.t));
      const earliest = now + MARGIN - lead * bs;
      let anchor = segTime(current, Math.ceil(segBeat(current, earliest) / sting.quantum - 1e-9) * sting.quantum);
      if (Number.isFinite(inSeconds)) {
        const want = now + inSeconds, snap = segTime(current, Math.round(segBeat(current, want) / sting.quantum) * sting.quantum);
        anchor = Math.abs(snap - want) <= .3 && snap >= earliest ? snap : Math.max(earliest, now + (Number.isFinite(fallbackIn) ? fallbackIn : inSeconds));
      }
      const tonic = current.spec.tonic ?? current.songSpec.tonic, mode = current.spec.mode ?? current.songSpec.mode;
      const scale = scales[mode] || scales.minor;
      let end = anchor;
      if (sting.break) rest(anchor + sting.break[0] * bs, anchor + sting.break[1] * bs);
      for (const n of sting.notes) {
        const role = manifest.tracks[n.track]?.role || 'lead';
        let pitch = n.drum;
        if (pitch === undefined) {
          const step = n.deg !== undefined ? scale[(n.deg - 1) % 7] + 12 * Math.floor((n.deg - 1) / 7) : n.semi || 0;
          pitch = 12 * ((n.oct ?? 4) + 1) + tonic + step;
        }
        const at = anchor + n.t * bs;
        play(`sting:${n.track}`, role, pitch, n.v, at, n.len * bs, stingInput(role), 0, true);
        end = Math.max(end, at + n.len * bs);
      }
      lastSting.set(stingName, now);
      stingLog.push({ name, sting: stingName, at: anchor, end, requestedAt: now });
      if (stingLog.length > 16) stingLog.shift();
      return anchor;
    }
    const stingInputs = new Map();
    function stingInput(role) {
      let g = stingInputs.get(role);
      if (!g) { g = gainNode(.9); g.connect(bus(role)); g.sampled = sampledInput(role, .9); stingInputs.set(role, g); }
      return g;
    }
    function attach(ctx) {
      if (context) return;
      context = ctx;
      buildBuses();
      scheduledUntil = context.currentTime;
      if (bankOn) refreshProduction(context.currentTime);   // studio-production: before the first note, when bank.json is in
      flushWanted();
      // The bank after the score: the music never waits for it.
      if (bankOn) startBank();
    }
    function startBank() {
      if (!bankLoading && context) bankLoading = loading.then(loadBank).catch(error => { bankState.error = String(error?.message || error); });
    }
    // --- sample-bank: the /console switch. Stores the choice on this device and applies from the next scheduled
    // notes (a part already sounding keeps its voices). Switching off keeps the decoded sprites until the page
    // reloads, so an A/B is instant; a page that never switches on never fetches the bank.
    function setBank(on) {
      bankOn = !!on;
      try { storage()?.setItem(BANK_KEY, bankOn ? 'on' : 'off'); } catch { /* private mode */ }
      pickTrims();
      if (bankOn) { bankSpec(); startBank(); }
      refreshProduction(Math.max(scheduledUntil, context?.currentTime ?? 0));
      pickTrims();
      applyTrim(Math.max(scheduledUntil, context?.currentTime ?? 0));
      return bankOn;
    }
    // The power-up layer (ride and double kick) follows the active powers on the next bar line.
    function power(active) {
      if (!ready() || !current) { mask.power = active; return; }
      const level = Math.max(0, Math.round(active) || 0);
      if (level === mask.power && !maskEvents.some(e => e.power !== undefined)) return;
      const at = nextLine(current, Math.max(scheduledUntil, context.currentTime + MARGIN), 4);
      maskEvents = maskEvents.filter(e => !(e.power !== undefined && e.at >= at));
      maskEvents.push({ at, power: level });
      maskEvents.sort((x, y) => x.at - y.at);
    }
    function nextBar(after) { return current && context ? nextLine(current, Math.max(after, scheduledUntil), 4) : after; }
    return {
      attach, tick, move, accent, power, nextBar, loading, parseScore, setBank, setProduction,
      get production() { return productionState(); },
      get productionGraph() { return prod; },
      get productionTrace() { return prodTrace.slice(); },   // studio-production: the meter's taps (tools/mix_meter/production.mjs)
      get toneGraph() { return toneGraph; },   // bass-tone: the meter's taps (tools/mix_meter/bass_tone.mjs)
      get bankOn() { return bankOn; },
      // Resolves once the bank's sprites for this device have loaded (or immediately when there is no bank or it is off).
      get bankLoading() { return bankLoading || (bankOn ? bankSpec().then(() => undefined) : Promise.resolve()); },
      get playing() { return !!(pending || current || wanted); },
      get time() { return context?.currentTime ?? -1; },
      // The playing section and the time of its beat 0 (its bar lines are start + k bars): SongDirector's sync.
      get position() { return current ? { song: current.song, section: current.section, start: segTime(current, 0), startAt: current.startAt, entry: current.entry } : null; },
      get state() {
        const now = context?.currentTime ?? 0;
        return { loaded: !!manifest, songs: [...songs.keys()], failed, loadError, song: current?.song ?? null, section: current?.section ?? null,
          then: current?.then ?? null, worldized: !!fx?.on, trimDb, trims: !!trims,
          startAt: current?.startAt ?? null, entry: current?.entry ?? null, beat: current ? segBeat(current, now) : null,
          pending: pending ? { song: pending.song, section: pending.section, at: pending.at, then: pending.then ?? null } : null,
          wanted: wanted ? { song: wanted.song, section: wanted.section } : null,
          mask: { ...mask }, audible: [...audible].sort(), queuedMasks: maskEvents.map(e => ({ ...e })),
          // Sounding now (scheduled voices that have not started yet are not counted).
          voices: [...voices].filter(v => !v.released && v.at <= now && v.end > now).length,
          scheduled: [...voices].filter(v => !v.released && v.end > now).length, cap, stolen, slipped, scheduledUntil,
          moves: moveLog.slice(), stingers: stingLog.slice(),
          // The sample bank (design §12.9): absent, loading or loaded; notes sampled and notes the synth played while
          // their zone was not decoded yet.
          bankLoaded: bankState.present && bankState.loaded + bankState.skipped + bankState.failedSprites >= bankState.sprites && bankState.loaded > 0,
          bankDecodedBytes: bankState.decodedBytes, bankOn, bank: { ...bankState, enabled: bankOn, choir: !!bank?.spec?.choir },
          production: productionState() };
      },
    };
  }
  window.demonScore = Object.freeze({ create, parseScore, LOOKAHEAD, bassTone, toneSpec, shaperLatency, productionSpec, hash01, PROD_GROUPS });
})();
