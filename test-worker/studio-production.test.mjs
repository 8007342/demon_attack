// studio-production (openspec/changes/studio-production): the sampled score's production chain. The synth and the
// bank at rung 0 render byte for byte as before; the chain is data, resolved per rung, tier and switch; the double
// plays two recordings with bounded, seeded offsets; renders are deterministic; the parallel kit sums in phase; the
// master limiter stays a safety stage; the phone tier builds no second convolver. The shipped players run in the
// offline renderer (tools/mix_meter). The full gate is `node tools/mix_meter/production.mjs check`.
import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { execFileSync } from 'node:child_process';
import { page, web } from '../tools/mix_meter/page.mjs';
import { OfflineContext } from '../tools/mix_meter/offline-audio.mjs';

const hasFfmpeg = (() => { try { execFileSync('ffmpeg', ['-version'], { stdio: 'ignore' }); return true; } catch { return false; } })();
const bankJson = JSON.parse(await readFile(web('audio/bank/bank.json'), 'utf8'));
const production = JSON.parse(await readFile(new URL('../art/music/bank/production.json', import.meta.url), 'utf8'));

// sha256 of 4 s of the full mix, rendered from origin/game at 168c8277 (before this change) through the same
// renderer: the synth (bank off; the same digests as bass-tone's) and the bank. A deliberate change to either sound
// changes these: re-record them from that change's tree.
const BEFORE = {
  synth: { 'k:B@3': '10a4211eae3c56ce8262c8ee9b25312396e7d46a5c075814847394cab208d821', 'c1:core@4': 'f3a6697879d73af2629a6bfd3a6e568af48ec85972af3d9fa5a8fcfb49a99c7d' },
  bank: { 'k:B@3': 'ec5c3e034e76b04f74d76daec60f278b9d523125c38528bc173c81919843740e', 'c1:core@4': '26df25bdda3b2e65b77436838c875ee3dea7b8777b7c731e162ae3246e11c5a7' },
};
const sha = ({ L, R }) => createHash('sha256').update(Buffer.from(L.buffer)).update(Buffer.from(R.buffer)).digest('hex');
const soloFilter = roles => map => {
  const keep = name => roles.includes(map.tracks[name]?.role);
  const list = l => (Array.isArray(l) ? l.filter(keep) : l);
  const masks = m => (m ? Object.fromEntries(Object.entries(m).map(([k, v]) => [k, list(v)])) : m);
  map.masks = masks(map.masks);
  for (const k of Object.keys(map.layers)) map.layers[k] = list(map.layers[k]);
  for (const s of Object.values(map.songs)) { s.masks = masks(s.masks); for (const x of Object.values(s.sections)) { x.masks = masks(x.masks); x.tracks = list(x.tracks); } }
  return map;
};
async function render(key, { bank = false, rung = null, seconds = 4, solo = null, phone = false } = {}) {
  const [song, rest] = key.split(':'), [section, tier] = rest.split('@');
  const p = await page(undefined, { bank, phone, production: rung === null ? null : { rung }, scoreFilter: solo ? soloFilter(solo) : null });
  p.audio.song({ song, section, at: -1, quantum: 'bar', enter: 'start', tier: Number(tier), reason: 'test' });
  return { p, out: await p.render(seconds) };
}

test('studio-production: the synth and the bank at rung 0 render byte for byte as before, with no production node', { skip: !hasFfmpeg && 'needs ffmpeg' }, async () => {
  for (const [mode, digests] of Object.entries(BEFORE)) for (const [key, digest] of Object.entries(digests)) {
    const { p, out } = await render(key, { bank: mode === 'bank', rung: mode === 'bank' ? 0 : null });
    assert.equal(sha(out), digest, `${mode} ${key}: the render changed`);
    assert.equal(p.audio.graph.production, null, `${mode} ${key}: no production graph`);
    assert.equal(p.audio.state.score.production.rung, 0);
  }
});

test('studio-production: production.json is packed into bank.json, and its default is the album rung', () => {
  const { comment, ...data } = production;
  assert.ok(comment);
  assert.deepEqual(bankJson.production, data, 'bank.json carries production.json (rerun bank_build.lua --pack-production)');
  assert.equal(production.default, 5);
  assert.equal(production.rungs[production.default].name, 'album');
});

test('studio-production: the chain resolves per rung, tier and switch, and is clamped where it is built', async () => {
  const { p } = await render('k:B@3', { seconds: .05 });
  const spec = (...a) => JSON.parse(JSON.stringify(p.window.demonScore.productionSpec(...a)));   // out of the page's realm
  assert.deepEqual(spec(production, 0).stages, {}, 'rung 0: no stage');
  for (let r = 1; r <= 5; r++) {
    const s = spec(production, r);
    for (const [name, st] of Object.entries(production.stages)) assert.equal(name in s.stages, st.from <= r, `rung ${r}: ${name}`);
    assert.equal(s.outputDb, production.rungs[r].outputDb);
  }
  const album = spec(production, 5);
  for (const [path, v] of Object.entries(production.rungs[5].set)) {
    const [stage, ...rest] = path.split('.');
    let o = album.all[stage]; for (const k of rest.slice(0, -1)) o = o[k];
    assert.deepEqual(rest.length ? o[rest[rest.length - 1]] : o, v, `album sets ${path}`);
  }
  const phone = spec(production, 5, { phone: true });
  assert.equal(phone.stages.room.convolver, false, 'the phone tier has no room convolver');
  assert.equal(phone.stages.amp.comp, null);
  const off = spec(production, 5, { off: ['kit', 'glue', 'bogus'] });
  assert.deepEqual(off.off, ['glue', 'kit']);
  for (const name of ['kit', 'kitComp', 'glue']) assert.ok(!(name in off.stages), `${name} is off`);
  assert.ok('double' in off.stages && 'room' in off.stages, 'the other groups stay');
  assert.equal(spec(production, 99).rung, 5);
  assert.equal(p.window.demonScore.productionSpec(null, 5), null);
  const h = p.window.demonScore.hash01;
  assert.equal(h(1982, 'k:B', 'kit', 3), h(1982, 'k:B', 'kit', 3));
  assert.ok(h(1982, 'k:B', 'kit', 3) >= 0 && h(1982, 'k:B', 'kit', 3) < 1);
});

test('studio-production: the double plays two recordings, the right side late by a bounded seeded offset', { skip: !hasFfmpeg && 'needs ffmpeg' }, async () => {
  const { p } = await render('k:B@3', { bank: true, rung: 2, seconds: 6, solo: ['guitarL', 'guitarR'] });
  const trace = p.audio.scoreProductionTrace;
  const left = trace.filter(n => n.role === 'guitarL'), right = trace.filter(n => n.role === 'guitarR');
  assert.ok(left.length > 20 && right.length > 20, `guitar notes produced: ${left.length} left, ${right.length} right`);
  let pairs = 0, differ = 0;
  for (const r of right) {
    const l = left.find(x => x.pitch === r.pitch && Math.abs(x.at - r.at) < .02);
    if (!l) continue;
    pairs++;
    if (l.zones[0] !== r.zones[0]) differ++;
    assert.ok(r.at - l.at <= .015 + 1e-6 && r.at - l.at >= -.015 - 1e-6, `starts ${((r.at - l.at) * 1000).toFixed(1)} ms apart`);
  }
  assert.ok(pairs > 10, `${pairs} unison notes`);
  assert.equal(differ, pairs, `${differ} of ${pairs} unison notes play different zones`);
});

test('studio-production: a rung renders identically twice (seeded humanisation)', { skip: !hasFfmpeg && 'needs ffmpeg' }, async () => {
  const a = await render('k:B@3', { bank: true, rung: 5, seconds: 3 }), b = await render('k:B@3', { bank: true, rung: 5, seconds: 3 });
  assert.equal(sha(a.out), sha(b.out));
  assert.notEqual(sha(a.out), BEFORE.bank['k:B@3'], 'the album rung changes the sound');
});

test('studio-production: the parallel kit sums in phase (a click through dry and compressed paths is one peak)', { skip: !hasFfmpeg && 'needs ffmpeg' }, async () => {
  const p = await page(undefined, { bank: true, production: { rung: 4 } });
  const g = p.audio.graph.production;
  assert.ok(g?.kit && g.kitComp, 'rung 4 builds the kit and its parallel compressor');
  assert.equal(g.latency.drums, .006, 'drums are scheduled one look-ahead early');
  const ctx = p.context, buffer = ctx.createBuffer(1, 4800, 48000);
  buffer.getChannelData(0)[0] = .5;
  await p.render(.3);   // past the 50 ms fade from the direct path
  const src = ctx.createBufferSource(); src.buffer = buffer; src.connect(g.kit.sum); src.start(ctx.currentTime + .01);
  const { L } = await p.render(.15);
  let max = 0; for (const v of L) max = Math.max(max, Math.abs(v));
  const peaks = [];
  for (let i = 1; i < L.length - 1; i++) if (Math.abs(L[i]) >= .3 * max && Math.abs(L[i]) >= Math.abs(L[i - 1]) && Math.abs(L[i]) >= Math.abs(L[i + 1])) peaks.push(i);
  assert.ok(max > 0, 'the click passes');
  assert.ok(peaks.length && peaks[peaks.length - 1] - peaks[0] <= 48, `peaks at ${peaks.join(', ')} (one cluster within 1 ms)`);
});

test('studio-production: at the album rung the limiter never reduces, and the phone tier builds no convolver', { skip: !hasFfmpeg && 'needs ffmpeg' }, async () => {
  for (const phone of [false, true]) {
    let limiter = null;
    const make = OfflineContext.prototype.createDynamicsCompressor;
    OfflineContext.prototype.createDynamicsCompressor = function () { const c = make.call(this); limiter ||= c; return c; };
    try {
      const { p } = await render('c1:core@4', { bank: true, rung: 5, seconds: 6, phone });
      assert.ok(limiter && limiter.maxReduction > -.01, `${phone ? 'phone' : 'desktop'}: limiter ${limiter?.maxReduction}`);
      const g = p.audio.graph.production, kinds = g.nodes.map(n => n.constructor.name);
      const count = k => kinds.filter(x => x === k).length;
      assert.equal(p.audio.state.score.production.rung, 5);
      assert.equal(count('Convolver'), phone ? 0 : 1, 'the room convolver on desktops only');
      assert.ok(count('DynamicsCompressor') + count('Compressor') <= 3, 'glue, the kit bus and the parallel kit');
    } finally { OfflineContext.prototype.createDynamicsCompressor = make; }
  }
});
