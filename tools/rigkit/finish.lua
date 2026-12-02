#!/usr/bin/env lua
-- boss-rig-v2 design 5: the backend-neutral finish stage.
--
--   lua tools/rigkit/finish.lua FAMILY.json OUT HULL [--backend auto|rig-only|comfy-gpu|lemonade]
--        [--studio-up] [--review] [--ledger plan/render-runs/boss-rig-v2.md] [--seed N] [--collect RAW...]
--
-- One interface for every backend. In, per stored view: the control passes that tools/rigkit/layers.py
-- and `rigsheet v2lineart` wrote (comp_clay, comp_nd, comp_mat, comp_lineart, and the per-layer
-- L_<id>_*), the prompt (family prompts.hero + the hull's set prompt), negative, seed and the
-- material ramps (family finish.ramp_of). Out: OUT/<hull>/v2/<view>/fin_comp.png and one
-- fin_L_<id>.png per stored layer, RGBA, hard-matted to the layer's own mat alpha.
--
-- Backends:
--   rig-only   deterministic, CPU: `rigsheet v2shade` (cel ramp from normal, depth and lineart). Runs today.
--   comfy-gpu  writes OUT/<hull>/v2/jobs/comfy-<view>.json for the agent to queue with the host's
--              studio.run_workflow (Lua cannot call MCP); then `--collect RAW...` finishes them.
--   lemonade   the OpenAI-compatible host endpoint (contract 2490-dalc): one images/edits job per
--              hero view with image[] = clay, depth, lineart from the 1024^2 bundle (`rigsheet v2bench`).
--              PENDING the host contract; the client is fixture-tested (tools/rigsheet lemonade_test.go).
-- auto tries finish.auto_order: lemonade when `rigsheet lemonade probe` answers, comfy-gpu when the
-- caller says the studio is up (--studio-up, after studio.status), else rig-only.
--
-- Every generative candidate goes through the same collect path: v2place (square -> render frame),
-- v2windows (design 8: the hard matte, then the functional windows, core and bays, restored from
-- the rig-only finish with a feathered, colour-matched rim; the rig owns those pixels), v2gate (IoU
-- of the model's own silhouette on the key against the mat alpha >= finish.gate.iou; the core and
-- bay windows within gate.anchor_px, read on the restored image), optional --review (the lemonade
-- vision model picks among the passing restored candidates; pick and reason are appended to the
-- ledger), then v2matte from the restored view: the projection bake with the mat alpha as the hard
-- matte, rig-only under-paint where a layer is occluded. Silhouette fidelity belongs to the pipeline, never to the model. Tilt views keep the
-- rig-only layers until the projection bake from the finished hero lands (tasks 5.6).
local M = {}

local BIN = os.getenv('RIGSHEET') or (os.getenv('HOME') .. '/.cache/tillandsias-project/bin/rigsheet')

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end
local function sh(cmd)
  io.stderr:write('+ ' .. cmd .. '\n')
  local ok = os.execute(cmd)
  return ok == true or ok == 0
end
local function read(cmd)
  local p = io.popen(cmd); local s = p:read('a'); p:close(); return (s or ''):gsub('%s+$', '')
end
local function jq(file, expr) return read('jq -r ' .. q(expr) .. ' ' .. q(file)) end
M.jq, M.sh, M.read, M.q = jq, sh, read, q

-- a minimal JSON encoder (the forge Lua has no JSON module; reading goes through jq)
local function enc(v)
  local t = type(v)
  if t == 'nil' then return 'null' end
  if t == 'boolean' or t == 'number' then return tostring(v) end
  if t == 'string' then
    return '"' .. v:gsub('[%c"\\]', function(c)
      local m = { ['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\t'] = '\\t', ['\r'] = '\\r' }
      return m[c] or string.format('\\u%04x', c:byte())
    end) .. '"'
  end
  if #v > 0 or next(v) == nil then
    local o = {}
    for _, x in ipairs(v) do o[#o + 1] = enc(x) end
    return '[' .. table.concat(o, ',') .. ']'
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys)
  local o = {}
  for _, k in ipairs(keys) do o[#o + 1] = enc(k) .. ':' .. enc(v[k]) end
  return '{' .. table.concat(o, ',') .. '}'
end
M.enc = enc

local function write(p, s) local f = assert(io.open(p, 'w')); f:write(s); f:close() end

function M.prompt(family, hull)
  local set = jq(family, '.hulls["' .. hull .. '"].set // empty')
  local gen = jq(family, '.growth.base // empty')
  if set == '' and gen ~= '' then set = jq(family, '.hulls["' .. gen .. '"].set // empty') end
  local p = jq(family, '.prompts.hero')
  local extra = set ~= '' and jq(family, '.prompts.hero_set_' .. set .. ' // empty') or ''
  return p .. (extra ~= '' and (' ' .. extra) or ''), jq(family, '.prompts.negative_v3 // .prompts.negative')
end

function M.pick_backend(family, want, studio_up)
  if want and want ~= 'auto' then return want end
  for b in jq(family, '.finish.auto_order[]'):gmatch('[^\n]+') do
    if b == 'lemonade' then
      local base = os.getenv('LEMONADE_BASE_URL') or jq(family, '.finish.lemonade.base')
      if sh(q(BIN) .. ' lemonade probe ' .. q(base) .. ' >/dev/null 2>&1') then return 'lemonade' end
    elseif b == 'comfy-gpu' then
      if studio_up then return 'comfy-gpu' end
    else
      return b
    end
  end
  return 'rig-only'
end

local function ledger(path, line)
  if not path then return end
  local f = io.open(path, 'a'); if not f then return end
  f:write(line .. '\n'); f:close()
end

-- collect: candidates (square raws from any generative backend) for one view -> gate -> review -> matte
function M.collect(o, view, raws)
  local d = o.out .. '/' .. o.hull .. '/v2/' .. view
  local pass = {}
  for i, raw in ipairs(raws) do
    local name = string.format('cand_%d.png', i - 1)
    local rest = d .. '/' .. string.format('cand_%d_win.png', i - 1)
    local args = q(o.out) .. ' ' .. q(o.hull) .. ' ' .. q(view) .. ' '
    -- boss-live-a5000: Qwen-Image-Edit reframes the subject; register its box to the clay's
    -- (finish.comfy.register = "bbox" in the family, or FINISH_REGISTER=bbox)
    local reg = os.getenv('FINISH_REGISTER') or jq(o.family, '.finish.comfy.register // empty')
    sh(q(BIN) .. ' v2place ' .. args .. q(raw) .. ' ' .. name .. (o.backend == 'comfy-gpu' and reg == 'bbox' and ' bbox' or ''))
    local win = read(q(BIN) .. ' v2windows ' .. args .. q(d .. '/' .. name) .. ' ' .. q(rest) .. ' "#00FF00"')
    io.stderr:write(string.format('windows %s %s: %s\n', view, raw, win))
    local res = read(q(BIN) .. ' v2gate ' .. args .. q(d .. '/' .. name) .. ' "#00FF00" --windows ' .. q(rest))
    io.stderr:write(string.format('gate %s %s: %s\n', view, raw, res))
    if res:find('"pass":true', 1, true) then pass[#pass + 1] = { raw = raw, placed = d .. '/' .. name, restored = rest, gate = res } end
  end
  if #pass == 0 then
    io.stderr:write('finish: no candidate passed the gate for ' .. view .. '; the rig-only layers stay\n')
    return nil
  end
  local pick, reason = 1, 'only candidate passing the gate'
  if o.review and #pass > 1 then
    local job = o.out .. '/' .. o.hull .. '/v2/jobs/review-' .. view .. '.json'
    local cands = {}
    for _, c in ipairs(pass) do cands[#cands + 1] = c.restored end
    write(job, enc({ base = o.lemonade_base, model = jq(o.family, '.finish.lemonade.review_model'), candidates = cands,
      prompt = 'These are candidate paintings of one alien bio-organic carrier warship for a game. Pick the one that best ' ..
               'matches: ' .. o.prompt_text:sub(1, 600), seed = o.seed }))
    local r = read(q(BIN) .. ' lemonade review ' .. q(job))
    local n = tonumber(r:match('"pick":(%d+)'))
    if n then pick, reason = n + 1, r:match('"reason":"(.-)"') or '' end
  end
  local c = pass[pick]
  ledger(o.ledger, string.format('| %s | %s | %s | %s | %s |', os.date('!%Y-%m-%d %H:%M'), o.hull, view, c.raw, reason))
  sh(q(BIN) .. ' v2matte ' .. q(o.out) .. ' ' .. q(o.hull) .. ' ' .. q(view) .. ' ' .. q(c.restored))
  os.execute('cp ' .. q(c.restored) .. ' ' .. q(d .. '/fin_comp.png'))
  return c
end

function M.run(o)
  o.backend = M.pick_backend(o.family, o.backend, o.studio_up)
  io.stderr:write('finish: backend ' .. o.backend .. '\n')
  -- every backend starts from the deterministic rig-only finish: it is the under-paint of occluded
  -- texels and the tilt views' layers
  assert(sh(q(BIN) .. ' v2shade ' .. q(o.out) .. ' ' .. q(o.hull)), 'v2shade failed')
  if o.backend == 'rig-only' then return o.backend end
  local hero = read('jq -r .hero ' .. q(o.out .. '/' .. o.hull .. '/v2/parts.raw.json'))
  local jobs = o.out .. '/' .. o.hull .. '/v2/jobs'
  os.execute('mkdir -p ' .. q(jobs))
  local bench = jobs .. '/bundle-' .. hero
  assert(sh(q(BIN) .. ' v2bench ' .. q(o.out) .. ' ' .. q(o.hull) .. ' ' .. q(bench) .. ' 1024 ' .. q(hero)))
  o.prompt_text, o.negative = M.prompt(o.family, o.hull)
  local L = function(k) return (jq(o.family, '.finish.lemonade.' .. k)) end
  o.lemonade_base = os.getenv('LEMONADE_BASE_URL') or L('base')
  if o.backend == 'lemonade' then
    -- option (a), benchmark 1: one request per candidate (n=1), sequential, seeds seed, seed+1, ...;
    -- then an optional x4 upscale of each raw (finish.lemonade.upscale; v2place scales a 512 raw otherwise)
    local raws = {}
    local seed0 = o.seed or 2490001
    for k = 0, math.max(1, tonumber(L('candidates')) or 1) - 1 do
      local s = seed0 + k
      local prefix = jobs .. '/lemonade-' .. hero .. '-s' .. s
      local job = prefix .. '.json'
      write(job, enc({ base = o.lemonade_base, model = L('edit_model'), prompt = o.prompt_text,
        refs = { bench .. '/' .. hero .. '_clay.png', bench .. '/' .. hero .. '_depth.png', bench .. '/' .. hero .. '_lineart.png' },
        size = L('size'), n = tonumber(L('n')), steps = tonumber(L('steps')), cfg_scale = tonumber(L('cfg_scale')),
        seed = s, out_prefix = prefix, timeout_s = 900 }))
      local t0 = os.time()
      local out = read(q(BIN) .. ' lemonade edit ' .. q(job))
      io.stderr:write(string.format('lemonade edit s%d: %d s\n', s, os.time() - t0))
      for p in out:gmatch('"([^"]+%.png)"') do
        if L('upscale') == 'true' then
          local uj = p:gsub('%.png$', '_x4.json')
          write(uj, enc({ base = o.lemonade_base, model = L('upscale_model'), image = p, out_prefix = p:gsub('%.png$', '_x4'), timeout_s = 300 }))
          local up = read(q(BIN) .. ' lemonade upscale ' .. q(uj)):match('"([^"]+%.png)"')
          if up then p = up else io.stderr:write('lemonade upscale failed for ' .. p .. '; keeping the raw\n') end
        end
        raws[#raws + 1] = p
      end
    end
    M.collect(o, hero, raws)
  elseif o.backend == 'comfy-gpu' then
    if o.raws and #o.raws > 0 then
      M.collect(o, hero, o.raws)
    else
      local job = jobs .. '/comfy-' .. hero .. '.json'
      write(job, enc({ workflow = jq(o.family, '.finish.comfy.workflow'), inputs = { clay = bench .. '/' .. hero .. '_clay.png' },
        prompt = o.prompt_text, negative = o.negative, seed = o.seed,
        next = 'queue with studio.run_workflow, then: lua tools/rigkit/finish.lua FAMILY OUT HULL --backend comfy-gpu --collect RAW...' }))
      print('comfy job written: ' .. job)
    end
  end
  return o.backend
end

local function main(a)
  local o = { family = a[1], out = a[2], hull = a[3], seed = 2490001, raws = {} }
  local i = 4
  while a[i] do
    local k = a[i]
    if k == '--backend' then o.backend = a[i + 1]; i = i + 2
    elseif k == '--studio-up' then o.studio_up = true; i = i + 1
    elseif k == '--review' then o.review = true; i = i + 1
    elseif k == '--ledger' then o.ledger = a[i + 1]; i = i + 2
    elseif k == '--seed' then o.seed = tonumber(a[i + 1]); i = i + 2
    elseif k == '--collect' then
      i = i + 1
      while a[i] and not a[i]:match('^%-%-') do o.raws[#o.raws + 1] = a[i]; i = i + 1 end
    else error('finish.lua: unknown option ' .. k) end
  end
  if not (o.family and o.out and o.hull) then
    io.stderr:write('usage: lua tools/rigkit/finish.lua FAMILY.json OUT HULL [--backend ...]\n'); os.exit(2)
  end
  print('backend: ' .. M.run(o))
end

if not pcall(debug.getlocal, 4, 1) then main(arg) end
return M
