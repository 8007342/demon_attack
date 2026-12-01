-- studio-production: the production meter's prototype (plan/studio-production-research.md §2.2).
--
--   lua tools/mix_meter/production_meter.lua FILE.f32 [FILE.f32 ...]
--
-- Each file is interleaved float32 stereo at 48 kHz, as written by
--   node tools/mix_meter/bank_fidelity.mjs render --mode bank --cases k:B@3,c1:core@4 --solo ROLE[+ROLE] --out DIR
-- The first 1.5 s (the settle) is skipped. Prints, per file: sample peak, RMS and crest (overall, and the median over
-- 400 ms windows); the left/right correlation and the side/mid energy ratio; and the share of the mid signal's energy
-- in six bands (4th-order Butterworth band edges at 20, 60, 250, 500, 2000, 5000 and 12000 Hz), in dB re their sum.
-- Loudness (LUFS) comes from bank_fidelity.mjs's own table. Pure Lua 5.4, no modules.
local RATE = 48000
local function bq(kind, f)
  local c, s = math.cos(2 * math.pi * f / RATE), math.sin(2 * math.pi * f / RATE)
  local a = s / (2 * 0.70710678)
  local b0, b1, b2
  if kind == 'lp' then b0, b1, b2 = (1 - c) / 2, 1 - c, (1 - c) / 2 else b0, b1, b2 = (1 + c) / 2, -(1 + c), (1 + c) / 2 end
  local a0 = 1 + a
  return { b0 / a0, b1 / a0, b2 / a0, -2 * c / a0, (1 - a) / a0, 0, 0, 0, 0 }
end
local function run(f, x)
  local y = f[1] * x + f[2] * f[6] + f[3] * f[7] - f[4] * f[8] - f[5] * f[9]
  f[7] = f[6]; f[6] = x; f[9] = f[8]; f[8] = y
  return y
end
local edges = { 20, 60, 250, 500, 2000, 5000, 12000 }
local names = { 'sub20-60', 'low60-250', 'lowmid250-500', 'mid500-2k', 'pres2k-5k', 'air5k-12k' }
for _, path in ipairs(arg) do
  local fh = assert(io.open(path, 'rb')); local data = fh:read('a'); fh:close()
  local n = #data // 8
  local bands = {}
  for i = 1, #names do bands[i] = { bq('hp', edges[i]), bq('hp', edges[i]), bq('lp', edges[i + 1]), bq('lp', edges[i + 1]), 0 } end
  local peak, sll, srr, slr, smm, sss, total = 0, 0, 0, 0, 0, 0, 0
  local skip = math.floor(1.5 * RATE)
  -- crest per 400 ms window (median) as well as overall
  local win, wpk, wsq, wn, crests = math.floor(.4 * RATE), 0, 0, 0, {}
  for i = 0, n - 1 do
    local l, r = string.unpack('<ff', data, i * 8 + 1)
    if i >= skip then
      local m, sd = (l + r) / 2, (l - r) / 2
      local al, ar = math.abs(l), math.abs(r)
      if al > peak then peak = al end; if ar > peak then peak = ar end
      sll = sll + l * l; srr = srr + r * r; slr = slr + l * r; smm = smm + m * m; sss = sss + sd * sd
      for b = 1, #names do
        local f = bands[b]; local y = run(f[4], run(f[3], run(f[2], run(f[1], m))))
        f[5] = f[5] + y * y
      end
      local p = math.max(al, ar); if p > wpk then wpk = p end
      wsq = wsq + (l * l + r * r) / 2; wn = wn + 1
      if wn == win then if wsq > 0 then crests[#crests + 1] = 20 * math.log(wpk / math.sqrt(wsq / wn), 10) end; wpk, wsq, wn = 0, 0, 0 end
      total = total + 1
    end
  end
  local rms = math.sqrt((sll + srr) / (2 * total))
  local db = function(v) return v > 0 and 10 * math.log(v, 10) or -math.huge end
  local sum = 0; for b = 1, #names do sum = sum + bands[b][5] end
  table.sort(crests)
  io.write(string.format('%s\n  peak %.1f dBFS  rms %.1f dBFS  crest %.1f dB  median 400ms crest %.1f dB  corr %.2f  side/mid %.1f dB\n  ',
    path:match('([^/]+/[^/]+)$'), 20 * math.log(peak, 10), 20 * math.log(rms, 10), 20 * math.log(peak / rms, 10),
    crests[#crests // 2 + 1] or 0, slr / math.sqrt(sll * srr), db(sss / smm)))
  for b = 1, #names do io.write(string.format('%s %.1f  ', names[b], db(bands[b][5] / sum))) end
  io.write('\n')
end
