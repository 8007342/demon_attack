#!/usr/bin/env lua
-- VLM judge: a rejection pass over boss hero candidates with a local Ollama vision model.
-- Usage: lua tools/vlm_judge/judge.lua [--model M] [--host URL] [--out FILE.jsonl] REF.png CAND.png [CAND.png ...]
-- REF is the rig's clay pass for the same hull and view; each CAND is judged against it.
-- The judge only REJECTS (design: plan/asset-pipeline/consistency-techniques.md, "VLM-as-judge"); the geometric
-- gates (rigsheet v2gate: IoU, anchors) stay authoritative. Lua builds no JSON itself: jq does (CLAUDE.md §9).

local model, host, out = "qwen3-vl:8b", os.getenv("OLLAMA_HOST") or "http://inference:11434", nil
local files = {}
local i = 1
while i <= #arg do
  local a = arg[i]
  if a == "--model" then model = arg[i + 1]; i = i + 1
  elseif a == "--host" then host = arg[i + 1]; i = i + 1
  elseif a == "--out" then out = arg[i + 1]; i = i + 1
  else files[#files + 1] = a end
  i = i + 1
end
if #files < 2 then
  io.stderr:write("usage: judge.lua [--model M] [--host URL] [--out F.jsonl] REF.png CAND.png...\n"); os.exit(2)
end
if not host:match("^https?://") then host = "http://" .. host end

local here = arg[0]:match("^(.*)/[^/]*$") or "."
local function slurp(p) local f = assert(io.open(p, "rb")); local s = f:read("a"); f:close(); return s end
local function sh_quote(s) return "'" .. s:gsub("'", "'\\''") .. "'" end
local function run(cmd)
  local p = assert(io.popen(cmd, "r")); local s = p:read("a"); local ok, _, code = p:close()
  return s, ok, code
end

local rubric = slurp(here .. "/rubric.txt")
local schema = here .. "/schema.json"
local tmp = os.getenv("TMPDIR") or (os.getenv("HOME") .. "/.cache/tillandsias-project/tmp")
os.execute("mkdir -p " .. sh_quote(tmp))
local ref = files[1]

-- Pixel checks (ImageMagick), relative to the reference so the rig's own framing is not a defect:
-- edge coverage = share of non-key pixels in a 3 px strip per edge (left, right, top, bottom);
-- key share = share of the frame that is the #00FF00 key. Checked against bench 1 (2026-12-01): the clay touches
-- left/right at 0.22 (carrier5: 0.12) and the painted candidates match it within 0.02; a keyless render is 1.0.
-- The second -opaque runs with -fuzz 0: under the 30 % fuzz, near-black hull (dark prows) would count as key.
local function pixel_stats(png)
  local f = io.open(png, "rb")
  if not f or f:seek("end") == 0 then
    io.stderr:write("judge: empty or unreadable image: " .. png .. "\n"); os.exit(5)
  end
  f:close()
  local m = tmp .. "/vlm-judge-mask.png"
  assert(os.execute("magick " .. sh_quote(png) ..
    " -fuzz 30% -fill black -opaque '#00FF00' -fuzz 0 -fill white +opaque black -colorspace gray " .. sh_quote(m)))
  local w, h = run("magick identify -format '%w %h' " .. sh_quote(m)):match("(%d+) (%d+)")
  w, h = tonumber(w), tonumber(h)
  local function mean(geom)
    local g = geom and (" -crop " .. geom .. " +repage") or ""
    return tonumber((run("magick " .. sh_quote(m) .. g .. " -format '%[fx:mean]' info:")))
  end
  return {
    edges = { mean(("3x%d+0+0"):format(h)), mean(("3x%d+%d+0"):format(h, w - 3)),
              mean(("%dx3+0+0"):format(w)), mean(("%dx3+0+%d"):format(w, h - 3)) },
    key = 1 - mean(nil),
  }
end
local refstats = pixel_stats(ref)
local function pixel_json(c)
  local s = pixel_stats(c)
  local bleed = false
  for e = 1, 4 do if s.edges[e] > refstats.edges[e] + 0.05 then bleed = true end end
  local keyless = s.key < 0.5 * refstats.key
  return ('{"edge_cover":[%.3f,%.3f,%.3f,%.3f],"key_share":%.3f,"ref_key_share":%.3f,"edge_bleed":%s,"key_missing":%s}')
    :format(s.edges[1], s.edges[2], s.edges[3], s.edges[4], s.key, refstats.key, tostring(bleed), tostring(keyless))
end

local outf = out and assert(io.open(out, "a")) or nil
local worst = 0
for k = 2, #files do
  local cand = files[k]
  local payload = tmp .. "/vlm-judge-payload.json"
  -- Images go in as base64 through files (--rawfile), never on the command line.
  local b64r, b64c = tmp .. "/vlm-judge-ref.b64", tmp .. "/vlm-judge-cand.b64"
  assert(os.execute("base64 -w0 " .. sh_quote(ref) .. " > " .. sh_quote(b64r)))
  assert(os.execute("base64 -w0 " .. sh_quote(cand) .. " > " .. sh_quote(b64c)))
  local build = table.concat({
    "jq -n --arg model", sh_quote(model), "--arg rubric", sh_quote(rubric),
    "--rawfile r", sh_quote(b64r), "--rawfile c", sh_quote(b64c), "--slurpfile schema", sh_quote(schema),
    [['{model:$model, stream:false, think:false, format:$schema[0], keep_alive:"10m",
        options:{temperature:0, seed:1, num_ctx:8192},
        messages:[{role:"user", content:$rubric, images:[$r, $c]}]}']],
    ">", sh_quote(payload) }, " ")
  assert(os.execute(build), "jq payload build failed")
  local t0 = os.time()
  local resp, ok = run("curl -s -m 1800 " .. sh_quote(host .. "/api/chat") .. " -d @" .. sh_quote(payload))
  local wall = os.time() - t0
  if not ok or resp == "" then io.stderr:write("judge: no answer for " .. cand .. "\n"); os.exit(3) end
  local respf = tmp .. "/vlm-judge-resp.json"
  local f = assert(io.open(respf, "w")); f:write(resp); f:close()
  -- Merge verdict + timing into one JSONL row; reject if any hard flag is set or the style score < 3.
  local row = run(table.concat({
    "jq -c --arg cand", sh_quote(cand), "--arg ref", sh_quote(ref), "--arg model", sh_quote(model),
    "--argjson wall", tostring(wall), "--argjson px", sh_quote(pixel_json(cand)),
    -- Ollama 0.34 can put the structured answer in .message.thinking even with think:false.
    [['((.message.content | select(. != "")) // .message.thinking | fromjson) as $v
      | {candidate:$cand, reference:$ref, model:$model, wall_s:$wall,
         eval_s:((.eval_duration//0)/1e9|floor), prompt_s:((.prompt_eval_duration//0)/1e9|floor)} + $px + $v
      | .reject = (.extra_objects or .text_or_watermark or .edge_bleed or .key_missing
                   or (.silhouette_match < 3) or (.style_score < 3))']],
    sh_quote(respf) }, " "))
  row = row:gsub("%s+$", "")
  if row == "" then io.stderr:write("judge: unparsable answer for " .. cand .. ":\n" .. resp:sub(1, 400) .. "\n"); os.exit(4) end
  print(row)
  if outf then outf:write(row, "\n"); outf:flush() end
  if row:find('"reject":true', 1, true) then worst = 1 end
end
if outf then outf:close() end
os.exit(worst)
