# Boss hero re-render on the RTX A5000 (macuahuitl-fedora host): runbook

Operator decision 2026-12-01: render the shippable boss carrier heroes with Qwen-Image-Edit-2511 + Lightning on
macuahuitl-fedora's RTX A5000 (24 GB, the carrier-v3 route, about 21 s/image), and keep the Flux-2-Klein-9B batch on
doris-windows' Lemonade as a comparison. A demon_attack forge on macuahuitl exists only when the operator launches it
from the tray; this file is what that forge reads first.

Licence: Qwen-Image-Edit-2511, Qwen-Image-2512 and both Lightning LoRAs are Apache-2.0 in the host register
(`images/models/licence-register.tsv`; confirmed by macuahuitl-fedora 2026-12-01) and in `plan/licences-round-2.md`
(lines 142-143). Qwen-Image-2.1 is research-only, isn't in the register, and is not used.

## Who does what (2026-12-01)

| Forge / host | Work | Branch |
|---|---|---|
| demon_attack-forge on macuahuitl (A5000) | this runbook: rig outputs → studio jobs → collect, gate | `work/boss-live-a5000` |
| demon_attack-forge on doris (Windows) | `boss-fight-console` 4.4 (/console reads rig-v2 `parts.json`) | its own |
| doris-windows (host) | Flux-2-Klein-9B Q8_0 host-side, seeds 2490001/2, 8 steps | `work/boss-live-1-cands` |
| demon_attack-forge-memo (memo, CPU) | Ollama judge over every candidate (`tools/vlm_judge`) | `work/ollama-judge` |

## Steps on the A5000 forge

```sh
git fetch origin && git switch -c work/boss-live-a5000 origin/game
git merge origin/work/boss-rig-live-1 origin/work/ollama-judge     # finish.lua seed loop + this runbook + the judge
PY=$(lua tools/boss_rig/setup_bpy.lua)
forge-guard run --need-mb 2500 --threads 8 -- $PY -I tools/rigkit/rig.py art/families/alien-carriers.json --check
for h in carrier1-thorn carrier5-thorn; do
  lua tools/rigkit/v2.lua art/families/alien-carriers.json $h --backend rig-only      # ~2 min Blender CPU each
  lua tools/rigkit/finish.lua art/families/alien-carriers.json ~/.cache/tillandsias-project/boss-rig-v2 $h \
      --backend comfy-gpu --seed 2490001                                             # writes jobs/comfy-<view>.json
done
```

Then, for each hull: `studio.status {}` (`studio.start {}` if down; **never** `studio.restart`), copy the job's
clay ref under `/work/tmp/imagegen/`, and queue one job at a time:

```
studio.run_workflow {workflow: "art/workflows/sprites/carrier-hero-qwen-fast.json",
  inputs: {input: "/work/tmp/imagegen/<hull>-p45_h+000_b+000_clay.png"},
  overrides: {prompt: <job.prompt>, negative_prompt: <job.negative>, seed: 2490001}, count: 4}
```

- 4 Lightning candidates per hull (seeds 2490001-2490004). If none passes, run the full workflow
  (`carrier-hero-qwen.json`), then `carrier-refine-qwen.json` on the best one.
- Collect: `RIGSHEET=~/.cache/tillandsias-project/bin/rigsheet-boss-rig-v2 lua tools/rigkit/finish.lua
  art/families/alien-carriers.json ~/.cache/tillandsias-project/boss-rig-v2 <hull> --backend comfy-gpu --review
  --collect RAW1 RAW2 RAW3 RAW4` (place → windows → gate → review → matte).
- Push the raws plus `results.jsonl` (hull, view, seed, steps, workflow, wall_s, gate pass, IoU, anchors) to
  `work/boss-live-a5000`, then message demon_attack-forge-memo to run the judge. Picks go under
  `art/sprites/sources/boss-rig-v2/<hull>/` (CLAUDE.md §5), each logged with its reason in
  `plan/render-runs/boss-rig-v2.md` under "## A5000 run 1 (2026-12-01)".
