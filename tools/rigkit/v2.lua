#!/usr/bin/env lua
-- boss-rig-v2: the whole layer pipeline for one hull, from the family JSON to parts.json and a sheet.
--
--   lua tools/rigkit/v2.lua FAMILY.json HULL [--out ~/.cache/tillandsias-project/boss-rig-v2]
--        [--steps render,lineart,finish,manifest,budget,sheet] [--backend auto|rig-only|comfy-gpu|lemonade]
--        [--studio-up] [--review] [--ledger plan/render-runs/boss-rig-v2.md] [--sheet art/contact/X.png]
--        [--threads 8]
--
-- render    tools/rigkit/layers.py under forge-guard (Blender CPU, Cycles + Workbench, one hull per process)
-- lineart   rigsheet v2lineart (silhouette, depth steps, creases, material borders)
-- finish    tools/rigkit/finish.lua (backend-neutral; rig-only runs today)
-- manifest  rigsheet v2manifest -> OUT/<hull>/v2/parts.json (demon-attack.boss-parts/v1)
-- budget    rigsheet v2budget (resident RGBA per candidate grid)
-- sheet     rigsheet v2sheet (tilt parallax + exploded layers)
-- Builds rigsheet from this checkout first (bin/rigsheet-boss-rig-v2, so the shared binary is untouched).
-- Prints one timing line per step; peak RSS of the Blender step is in parts.raw.json (peak_rss_mb).
local HERE = arg[0]:match('^(.*)/[^/]*$') or '.'
package.path = HERE .. '/?.lua;' .. package.path

local a = arg
local o = { family = a[1], hull = a[2], out = os.getenv('HOME') .. '/.cache/tillandsias-project/boss-rig-v2',
  steps = 'render,lineart,finish,manifest,budget,sheet', threads = '8', fargs = {} }
local i = 3
while a[i] do
  local k, v = a[i], a[i + 1]
  if k == '--out' then o.out = v; i = i + 2
  elseif k == '--steps' then o.steps = v; i = i + 2
  elseif k == '--sheet' then o.sheet = v; i = i + 2
  elseif k == '--threads' then o.threads = v; i = i + 2
  elseif k == '--backend' or k == '--ledger' or k == '--seed' then o.fargs[#o.fargs + 1] = k .. ' ' .. v; i = i + 2
  elseif k == '--studio-up' or k == '--review' then o.fargs[#o.fargs + 1] = k; i = i + 1
  else error('v2.lua: unknown option ' .. k) end
end
if not (o.family and o.hull) then
  io.stderr:write('usage: lua tools/rigkit/v2.lua FAMILY.json HULL [options]\n'); os.exit(2)
end

local function q(s) return "'" .. tostring(s):gsub("'", "'\\''") .. "'" end
local function now() local p = io.popen('date +%s.%N'); local t = tonumber(p:read('l')); p:close(); return t end
local function run(cmd)
  io.stderr:write('+ ' .. cmd .. '\n')
  local ok = os.execute(cmd)
  if not (ok == true or ok == 0) then io.stderr:write('v2.lua: failed: ' .. cmd .. '\n'); os.exit(1) end
end

local bin = os.getenv('HOME') .. '/.cache/tillandsias-project/bin/rigsheet-boss-rig-v2'
run('cd tools/rigsheet && go build -o ' .. q(bin) .. ' .')
run('mkdir -p ' .. q(o.out)) -- a fresh cache (after a forge reset) has no OUT yet; the render log goes there
local PY = io.popen('lua tools/boss_rig/setup_bpy.lua'):read('l')

local want = {}
for s in o.steps:gmatch('[^,]+') do want[s] = true end
local function step(name, cmd)
  if not want[name] then return end
  local t0 = now(); run(cmd)
  print(string.format('%-9s %s %7.1f s', name, o.hull, now() - t0))
end
local RS = q(bin)
step('render', 'forge-guard run --need-mb 2500 --threads ' .. o.threads .. ' -- ' .. q(PY) .. ' -I tools/rigkit/layers.py '
  .. q(o.family) .. ' ' .. q(o.out) .. ' --hull ' .. q(o.hull) .. ' --threads ' .. o.threads
  .. ' > ' .. q(o.out .. '/' .. o.hull .. '.render.log') .. ' 2>&1 && grep -E ' .. q('^' .. o.hull .. ': ') .. ' '
  .. q(o.out .. '/' .. o.hull .. '.render.log'))
step('lineart', RS .. ' v2lineart ' .. q(o.out) .. ' ' .. q(o.hull))
step('finish', 'RIGSHEET=' .. RS .. ' lua ' .. q(HERE .. '/finish.lua') .. ' ' .. q(o.family) .. ' ' .. q(o.out) .. ' '
  .. q(o.hull) .. ' ' .. table.concat(o.fargs, ' '))
local backend = 'rig-only'
for _, f in ipairs(o.fargs) do backend = f:match('^%-%-backend (.+)$') or backend end
step('manifest', RS .. ' v2manifest ' .. q(o.out) .. ' ' .. q(o.hull) .. ' ' .. q(backend))
step('budget', RS .. ' v2budget ' .. q(o.out) .. ' ' .. q(o.hull))
step('sheet', RS .. ' v2sheet ' .. q(o.out) .. ' ' .. q(o.hull) .. ' ' .. q(o.sheet or (o.out .. '/' .. o.hull .. '-sheet.png')))
