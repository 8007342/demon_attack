// studio-production: the production meter and gate (openspec/changes/studio-production design §6). It renders the
// score offline through the shipped players (page.mjs) with the sample bank on, at a production rung, for the full
// mix and solo roles, and prints the figures of plan/studio-production-research.md §2 plus the low-band correlation and
// the mono fold-down loss. `production_meter.lua` stays as the standalone file meter.
//
//   node tools/mix_meter/production.mjs measure [--rung N] [--cases k:B@3,...] [--solo all|ROLE[+ROLE]] [--seconds 12]
//        [--phone 1] [--off gtr,kit,...] [--set 'stages.amp.comp=null;rungs.5.outputDb=1'] [--json FILE]
//     --set overrides production.json by path for this run (values are JSON), without repacking bank.json.
//   node tools/mix_meter/production.mjs check [--rung N] [--json FILE]
//     The gate: the targets' cases at the rung (default: production.json's `default`) against rung 0, every figure
//     against art/music/bank/production-targets.json (the range and the direction), on the desktop tier, then the
//     phone tier's own rows. Exit 1 when a gated figure is out of range. Below the default rung, only the targets
//     marked `everyRung` (loudness, limiter, low end, fold-down) are checked.
//   node tools/mix_meter/production.mjs calibrate [--rung N]
//     The rung's output level that holds the loudness of the targets' cases at rung 0's (the mean difference, dB).
//
// Figures (each 48 kHz stereo render, the first `skip` seconds dropped): lufs (BS.1770, loudness.mjs), peak (dBFS),
// plr (peak - LUFS), crest (median over 400 ms windows of peak / RMS, dB), corr (left/right), sideMid (dB), lowCorr
// (left/right below 120 Hz, LR4), foldLoss (LUFS of the stereo render minus LUFS of (L+R)/2 on both channels, dB),
// band shares of the mid signal (sub 20-60, low 60-250, lowmid 250-500, mid 0.5-2k, pres 2-5k, air 5-12k: dB re their
// sum), limiterGr (the master limiter's deepest reduction), glueGr and kitGr (the production compressors' deepest
// reduction), driveRange (solo guitars: the first shaper's input, peak over the median of 50 ms RMS while playing).
// Runs for minutes: wrap it in forge-guard (CLAUDE.md §2).
import { readFile, writeFile, mkdir } from 'node:fs/promises';
import { OfflineContext } from './offline-audio.mjs';
import { page, web } from './page.mjs';
import { loudness } from './loudness.mjs';

const args = process.argv.slice(2);
const mode = args[0];
const option = (name, fallback) => { const i = args.indexOf(`--${name}`); return i >= 0 ? args[i + 1] : fallback; };
const RATE = 48000;
const repo = path => new URL(`../../${path}`, import.meta.url);
const production = JSON.parse(await readFile(repo('art/music/bank/production.json'), 'utf8'));
const targets = JSON.parse(await readFile(repo('art/music/bank/production-targets.json'), 'utf8'));

// --- DSP: Butterworth sections (RBJ), as production_meter.lua.
function biquad(kind, f) {
  const w = 2 * Math.PI * f / RATE, c = Math.cos(w), s = Math.sin(w), a = s / (2 * Math.SQRT1_2), a0 = 1 + a;
  const b = kind === 'lp' ? [(1 - c) / 2, 1 - c, (1 - c) / 2] : [(1 + c) / 2, -(1 + c), (1 + c) / 2];
  return { b0: b[0] / a0, b1: b[1] / a0, b2: b[2] / a0, a1: -2 * c / a0, a2: (1 - a) / a0 };
}
function run(x, ...sections) {
  let y = Float64Array.from(x);
  for (const f of sections) {
    const o = new Float64Array(y.length);
    let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    for (let i = 0; i < y.length; i++) { const v = y[i], r = f.b0 * v + f.b1 * x1 + f.b2 * x2 - f.a1 * y1 - f.a2 * y2; x2 = x1; x1 = v; y2 = y1; y1 = r; o[i] = r; }
    y = o;
  }
  return y;
}
const dB = v => (v > 0 ? 10 * Math.log10(v) : -Infinity);
const EDGES = [20, 60, 250, 500, 2000, 5000, 12000], BANDS = ['sub', 'low', 'lowmid', 'mid', 'pres', 'air'];
const corrOf = (L, R) => { let ll = 0, rr = 0, lr = 0; for (let i = 0; i < L.length; i++) { ll += L[i] * L[i]; rr += R[i] * R[i]; lr += L[i] * R[i]; } return ll > 0 && rr > 0 ? lr / Math.sqrt(ll * rr) : 1; };
export function figures(L, R) {
  const n = L.length, M = new Float64Array(n), S = new Float64Array(n);
  for (let i = 0; i < n; i++) { M[i] = (L[i] + R[i]) / 2; S[i] = (L[i] - R[i]) / 2; }
  let mm = 0, ss = 0; for (let i = 0; i < n; i++) { mm += M[i] * M[i]; ss += S[i] * S[i]; }
  const shares = BANDS.map((_, b) => { const y = run(M, biquad('hp', EDGES[b]), biquad('hp', EDGES[b]), biquad('lp', EDGES[b + 1]), biquad('lp', EDGES[b + 1])); let e = 0; for (const v of y) e += v * v; return e; });
  const total = shares.reduce((a, b) => a + b, 0);
  const lp = x => run(x, biquad('lp', 120), biquad('lp', 120));
  const win = Math.round(.4 * RATE), crests = [];
  for (let s = 0; s + win <= n; s += win) {
    let pk = 0, sq = 0;
    for (let i = s; i < s + win; i++) { pk = Math.max(pk, Math.abs(L[i]), Math.abs(R[i])); sq += (L[i] * L[i] + R[i] * R[i]) / 2; }
    if (sq > 0 && pk > 1e-5) crests.push(20 * Math.log10(pk / Math.sqrt(sq / win)));
  }
  crests.sort((a, b) => a - b);
  const Mf = Float32Array.from(M);
  const lu = loudness([L, R]), mono = loudness([Mf, Mf]);
  const out = { lufs: lu.integrated, peak: lu.peakDbfs, plr: lu.peakDbfs - lu.integrated, crest: crests[crests.length >> 1] ?? 0,
    corr: corrOf(L, R), sideMid: dB(ss / mm), lowCorr: corrOf(lp(L), lp(R)), foldLoss: lu.integrated - mono.integrated };
  BANDS.forEach((b, i) => { out[b] = dB(shares[i] / total); });
  return out;
}

// --- rendering through the shipped players.
const soloFilter = solo => {
  if (!solo || solo === 'all') return null;
  const roles = solo.split('+');
  return map => {
    const keep = name => roles.includes(map.tracks[name]?.role);
    const list = l => (Array.isArray(l) ? l.filter(keep) : l);
    const masks = m => (m ? Object.fromEntries(Object.entries(m).map(([k, v]) => [k, list(v)])) : m);
    map.masks = masks(map.masks);
    for (const k of Object.keys(map.layers)) map.layers[k] = list(map.layers[k]);
    for (const s of Object.values(map.songs)) { s.masks = masks(s.masks); for (const x of Object.values(s.sections)) { x.masks = masks(x.masks); x.tracks = list(x.tracks); } }
    return map;
  };
};
let firstCompressor = null;
{
  const make = OfflineContext.prototype.createDynamicsCompressor;
  OfflineContext.prototype.createDynamicsCompressor = function () { const c = make.call(this); firstCompressor ||= c; return c; };
}
// One case: { figures, probes }.
export async function measureCase(key, { rung = production.default, solo = 'all', seconds = 12, skip = 1.5, phone = false, off = [], bankFilter = null, trims = true } = {}) {
  const [song, rest] = key.split(':'), [section, tier] = rest.split('@');
  firstCompressor = null;
  const p = await page({ music: 'full', speech: 'full' }, { bank: true, phone, trims, scoreFilter: soloFilter(solo), bankFilter, production: { rung, off } });
  const limiter = firstCompressor;
  p.audio.song({ song, section, at: -1, quantum: 'bar', enter: 'start', tier: Number(tier || 4), reason: 'production' });
  const total = seconds + skip, frames = Math.round(total * RATE / 128) * 128;
  const g = p.audio.graph.production;
  const taps = g?.driveIn ? Object.values(g.driveIn).map(n => p.context.tap(n, frames)) : [];
  const out = await p.render(total);
  const from = Math.round(skip * RATE);
  const f = figures(out.L.subarray(from), out.R.subarray(from));
  const state = p.audio.state.score;
  f.limiterGr = limiter ? limiter.maxReduction : 0;
  f.glueGr = g?.glueComp ? g.glueComp.maxReduction : null;
  f.kitGr = g?.kitComp ? g.kitComp.maxReduction : null;
  if (taps.length) {
    // 50 ms RMS of the drive input over the playing windows (above -50 dBFS): peak window over the median.
    const w = Math.round(.05 * RATE), levels = [];
    for (const t of taps) for (let s = from; s + w <= t.L.length; s += w) { let sq = 0; for (let i = s; i < s + w; i++) sq += t.L[i] * t.L[i]; const v = 10 * Math.log10(sq / w + 1e-30); if (v > -50) levels.push(v); }
    levels.sort((a, b) => a - b);
    f.driveRange = levels.length ? levels[levels.length - 1] - levels[levels.length >> 1] : null;
  }
  f.sampled = state.bank?.sampled ?? 0;
  f.rung = state.production?.rung ?? 0;
  return { figures: f, state };
}

const fmt = v => (v === null || v === undefined ? '-' : typeof v === 'number' ? (Number.isFinite(v) ? v.toFixed(2) : String(v)) : String(v));
const COLUMNS = ['lufs', 'peak', 'plr', 'crest', 'corr', 'sideMid', 'lowCorr', 'foldLoss', ...BANDS, 'limiterGr', 'glueGr', 'kitGr', 'driveRange', 'sampled'];

if (mode === 'measure') {
  const rung = Number(option('rung', production.default));
  const cases = option('cases', targets.cases.join(',')).split(',');
  const solos = option('solo', 'all').split(',');
  const phone = option('phone', '0') === '1', off = option('off', '') ? option('off', '').split(',') : [];
  const rows = [];
  console.log(['case', 'rung', 'tier', 'solo', ...COLUMNS].join('\t'));
  for (const key of cases) for (const solo of solos) {
    const sets = (option('set', '') || '').split(';').filter(Boolean).map(kv => { const i = kv.indexOf('='); return [kv.slice(0, i), JSON.parse(kv.slice(i + 1))]; });
    const bankFilter = sets.length ? b => { for (const [path, v] of sets) { const keys = path.split('.'); let o = b.production; for (const k of keys.slice(0, -1)) o = o[k] ??= {}; o[keys[keys.length - 1]] = v; } return b; } : null;
    const { figures: f } = await measureCase(key, { rung, solo, seconds: Number(option('seconds', 12)), phone, off, bankFilter });
    rows.push({ case: key, rung, phone, solo, ...f });
    console.log([key, rung, phone ? 'phone' : 'desktop', solo, ...COLUMNS.map(c => fmt(f[c]))].join('\t'));
  }
  if (option('json', null)) await writeFile(option('json'), JSON.stringify(rows, null, 1) + '\n');
  process.exit(0);
}

if (mode === 'calibrate') {
  const rung = Number(option('rung', production.default));
  const phone = option('phone', '0') === '1';
  const current = phone ? production.phone?.outputDb?.[rung] ?? production.rungs[rung].outputDb ?? 0 : production.rungs[rung].outputDb ?? 0;
  let sum = 0;
  for (const key of targets.cases) {
    const a = (await measureCase(key, { rung: 0, phone })).figures.lufs, b = (await measureCase(key, { rung, phone })).figures.lufs;
    console.log(`${key}\trung 0 ${a.toFixed(2)}\trung ${rung} ${b.toFixed(2)}\tdelta ${(b - a).toFixed(2)}`);
    sum += b - a;
  }
  const mean = sum / targets.cases.length;
  console.log(`rung ${rung}${phone ? ' phone' : ''}: mean ${mean.toFixed(2)} LU; outputDb ${current.toFixed(2)} -> ${(current - mean).toFixed(2)}`);
  process.exit(0);
}

if (mode === 'check') {
  const rung = Number(option('rung', production.default));
  const seconds = targets.seconds ?? 12;
  const results = [], failures = [], warnings = [];
  const cache = new Map();
  const get = async (key, r, solo, phone) => {
    const id = `${key}|${r}|${solo}|${phone}`;
    if (!cache.has(id)) cache.set(id, (await measureCase(key, { rung: r, solo, seconds, phone })).figures);
    return cache.get(id);
  };
  // Below the default rung (a debug or override rung) only the safety figures (`everyRung`) are gated.
  for (const t of targets.targets.filter(x => rung === production.default || x.everyRung)) {
    const tiers = t.tier === 'phone' ? [true] : t.tier === 'both' ? [false, true] : [false];
    for (const phone of tiers) for (const key of t.aggregate === 'max' ? ['max'] : t.cases || targets.cases) {
      const solo = t.solo || 'all';
      let value;
      if (t.aggregate === 'max') {
        // The loudest case at the rung against the loudest at rung 0 (the spec's "loudest gameplay section").
        const top = async r => Math.max(...await Promise.all((t.cases || targets.cases).map(async k => (await get(k, r, solo, phone))[t.figure])));
        value = await top(rung) - await top(0);
      } else {
        value = (await get(key, rung, solo, phone))[t.figure];
        if (t.relative === 'rung0') value -= (await get(key, 0, solo, phone))[t.figure];
        // The phone against the desktop's rung 0: the trims are measured on the desktop tier.
        if (t.relative === 'rung0-desktop') value -= (await get(key, 0, solo, false))[t.figure];
      }
      if (t.minus) value -= (await get(key, rung, t.minus.solo, phone))[t.minus.figure];
      if (value === null || value === undefined || Number.isNaN(value)) { console.log(`n/a  ${t.id.padEnd(22)} ${key.padEnd(10)} (no such stage at rung ${rung})`); continue; }
      const [lo, hi] = t.ranges?.[key] || t.range;
      const ok = value >= lo - 1e-9 && value <= hi + 1e-9;
      let dirOk = true;
      if (t.direction && key !== 'max') {
        const base = (await get(key, 0, solo, phone))[t.figure];
        dirOk = t.direction === 'down' ? value < base : value > base;
      }
      const row = { id: t.id, case: key, tier: phone ? 'phone' : 'desktop', value: +value.toFixed(3), range: [lo, hi], ok: ok && dirOk, gate: t.gate !== false };
      results.push(row);
      const line = `${row.ok ? 'ok  ' : row.gate ? 'FAIL' : 'warn'} ${t.id.padEnd(22)} ${key.padEnd(10)} ${row.tier.padEnd(7)} ${fmt(value).padStart(8)}  [${lo}, ${hi}]${t.direction ? ` ${t.direction} re rung 0` : ''}`;
      console.log(line);
      if (!row.ok) (row.gate ? failures : warnings).push(line);
    }
  }
  if (option('json', null)) await writeFile(option('json'), JSON.stringify({ rung, results }, null, 1) + '\n');
  console.log(`${results.length} figures: ${failures.length} failed, ${warnings.length} warned (rung ${rung})`);
  process.exit(failures.length ? 1 : 0);
}
console.error('usage: node tools/mix_meter/production.mjs measure|check|calibrate [options]');
process.exit(2);
