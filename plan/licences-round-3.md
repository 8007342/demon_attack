# Licences, round 3: the host's local image models (2026-11-30)

The host now offers local image models to the boss-art pipeline through Lemonade Server (Tillandsias inference
contract 2490-dalc, #1784). This file records the licence of every part each model loads: the main model, the text
encoder and the VAE. It covers four models Lemonade has installed and one it only proposes (Flux-2-Klein-9B, not
downloaded). It records what the texts say. It is not legal advice and it approves nothing. Nobody accepts a licence on
the operator's behalf; only the operator signs (`licences/acknowledgements/`, none is added here).

**Operator decisions (2026-11-30, in the demon_attack lead session).** First relayed by the host session
doris-windows as the operator's words, "Yes I approve the licenses", then confirmed by the operator in this project's
session. Asked which items they approve for SHIPPED game art, the operator selected all three:
1. **FLUX.2 VAE (Apache):** accept BFL's GitHub README ("released under Apache 2.0") over the gated `FLUX.2-dev` repo's
   non-commercial tag. This applies to `flux2-vae.safetensors` (LFS `868fe7b3…`) in both the 4B and 9B rows.
2. **Krea-2-Turbo:** the Krea 2 Community License v.1 (§2.2), with its §4.1 third-party clause, §4.2 content filtering
   and §9.2 termination on notice, and its Acceptable Use Policy unread (proxy-blocked). Read as covering the parts
   Lemonade loads for it (text encoder and VAE, whose origin bytes stay unconfirmed, §2.6).
3. **Flux-2-Klein-9B:** the FLUX Non-Commercial License v2.1 (§2.5, §3). The lead recommended against shipped use
   (§4.a "production purposes" against the GPL-3.0 game, §4); the operator chose to approve it.

**Operator ruling, later on 2026-12-01: the 9B art is PROVISIONAL (hold, then replace).** memo-silverblue flagged
(Tillandsias 2494-k9nc) what the confirmation below understated: FLUX Non-Commercial v2.1 §1.c says use "in direct
interactions with or that has impact on end users" is not a Non-Commercial Purpose, and §4.a bars using "any data
produced by the FLUX Model" for "any commercial or production purposes". A public game is both, whether or not it
earns anything, as this round's own lead recommendation said (decision 3). Told this, the operator chose "Hold, then
replace" over reverting or shipping. So: the 9B picks on `game` (1f591288, `art/sprites/sources/boss-rig-v2/`) stay
for development only; `game` is not released to `main` while they are in it; the two hulls are re-rendered on a
cleanly licensed route (Qwen-Image-Edit-2511, Apache-2.0, `plan/render-runs/boss-live-a5000.md`; or Krea-2 /
Klein-4B once their open items are ruled), building on doris-windows' latest host work. The spec's requirement
now says this. **No release: `game` is not merged into `main` while the 9B picks are in it.**
State at the ruling (lead forge, 2026-12-01): the picks are not visible in the game. `boss-rig-v2` 4.6 and
`boss-fight-console` 4.5 are unbuilt and `boss_sheet pack` reads only the v3 bake, so the 9B data sits only in
`art/sprites/sources/boss-rig-v2/` and `art/contact/`. The credits page does show the FLUX 9B row with the
§2.e(ii) disclosure (`tools/generate_credits.lua`). doris-windows (same day): nothing rendered since bench 2; host
Lemonade has no Qwen-Image-Edit-2511 recipe (its image models: Qwen-Image-2512-GGUF, Qwen-Image-2.1-Turbo-INT8,
Krea-2-Turbo, Flux-2-Klein-4B, Flux-2-Klein-4B-TheNoise, Flux-2-Klein-9B-GGUF, SD-Turbo, SDXL-Turbo).

**Operator confirmation (2026-12-01, in the demon_attack forge on memo's host).** After bench 2 (`work/boss-live-1-cands`
8ed81cb0: Flux-2-Klein-9B passed the rig gate and the Ollama judge on both demo hulls, `plan/render-runs/boss-rig-v2.md`),
the lead told the operator that the 9B's VAE origin is unverified (BFL's hashes are gated) and its text encoder is a
GGUF re-host (`unsloth/Qwen3-8B-GGUF`, origin `Qwen/Qwen3-8B`, Apache-2.0). The operator answered, verbatim: "Yes I
accept the license." This confirms decision 3 for shipped art, with the 9B recipe as run on doris-windows: main
`unsloth/FLUX.2-klein-9B-GGUF`@`6db9b2d0` `flux-2-klein-9b-Q8_0.gguf` (`68957129…aab4c6`), text encoder
`unsloth/Qwen3-8B-GGUF`@`a6adef13` `Qwen3-8B-Q8_0.gguf` (`0cfbf745…fe86e`), VAE
`Comfy-Org/vae-text-encorder-for-flux-klein-9b`@`1138ce88` `flux2-vae.safetensors` (`868fe7b3…ce8f3`, decision 1).
The obligations are a spec, `openspec/specs/third-party-licence-flux-non-commercial-license-v2.1/spec.md`:
- §2.e(i)(B) review: the rig gate, the Ollama judge (`tools/vlm_judge`) and a pick reason per FLUX pick, in the ledger.
- §2.e(ii) disclosure, the exact credits wording: "The boss carrier art was generated with AI (FLUX.2 [klein] 9B,
  Black Forest Labs) and then reviewed and post-processed for this game." Licence column "FLUX Non-Commercial
  License v2.1", link `https://huggingface.co/black-forest-labs/FLUX.2-klein-9B`.
- Credits rows beside it: "FLUX.2 VAE / Black Forest Labs · Apache-2.0" (link `https://github.com/black-forest-labs/flux2`)
  and "Qwen3 / Qwen · Apache-2.0" (link `https://huggingface.co/Qwen/Qwen3-8B`, the 9B's text encoder).
- §1.c / §4.a: no revenue from the game while FLUX art ships; if that changes, re-render on the Apache-2.0 Qwen route.
- No FLUX weights in the repository (§1.b Distribution); §8.b termination on notice means re-rendering.
- Still owed: the operator's signed acknowledgement on the host,
  `licences/acknowledgements/flux-non-commercial-license-v2.1--black-forest-labs-flux-2-klein-9b.yaml`
  (`use: non-sale`, `scope: project:demon_attack`), when that gate exists. Shipping stays through `game` only.

Not decided in this round: the Flux-2-Klein-4B **text encoder** (still UNRESOLVED until Lemonade loads BFL's own
`text_encoder/` files; lemonade-sdk issue drafted by the host for the operator's approval). Duties that follow from the
approvals: the §2.e(i) review of FLUX output and its (ii) AI disclosure; Krea §4.2 filtering or review; credits lines
per §5. The formal signatures (`/accept-licence`, `licences/acknowledgements/`) follow when that gate exists, as in
round 1; none is written here. Shipping is through `game` only (no separate PR, the operator's choice).

**Why a sibling file.** Round 1 (`plan/licences-to-sign.md`, voice stack) and round 2 (`plan/licences-round-2.md`,
pipelines and samples) each live in their own file and point to each other. This is the third round, so it follows
round 2's pattern instead of growing round 1.

**Method** (as rounds 1 and 2).
- Every text was fetched raw through the forge proxy on 2026-11-30 between 19:03:47 and 19:08:53 UTC with
  `curl -sS -L <URL>`, at a pinned Hugging Face revision (`/raw/<rev>/` or `/resolve/<rev>/`, revision from
  `https://huggingface.co/api/models/<repo>`, field `sha`) or a GitHub commit (`git ls-remote`). Each was hashed with
  `sha256sum` over the exact bytes received.
- Which file a repo really holds comes from the same API with `?blobs=true` (field `lfs.sha256`, the sha256 of the
  weight file itself). No weights were downloaded.
- **Hash check against the lead's earlier fetches:** all five match (Qwen research `8dc973f0…`, Krea PDF `b82a2805…`,
  Real-ESRGAN `110e4f4c…`, FLUX.2-klein-4B `ca02bc51…`, FLUX Non-Commercial v2.1 `468d9f43…`). No text changed.
- If a later fetch hashes differently, the text changed: re-read it before signing.

**The rules these verdicts apply** (quoted from the repo, not restated):
- `plan/licences-round-2.md` line 21 (coordinator format, 2026-11-17): "Anything gated or research-only is OUT,
  because nobody clicks through." Line 42: "**OUT** means gated, non-commercial or research-only, or unreadable
  through the proxy."
- `plan/asset-pipeline/licence-review.md` line 15, the operator's allowlist of licence ids: "`apache-2.0`, `mit`,
  `bsd-2-clause`, `bsd-3-clause`, `creativeml-openrail-m`, `openrail++`".
- `plan/voice-stack-research.md` §10.4 item 2 (line 404; operator, 2026-11-16): "**Non-commercial with a credit line is
  acceptable**: the game is free and open source, and the credits page lists every model and licence." Item 4:
  "Restricted licences are signed through `/accept-licence`, project by project; Apache-2.0 and MIT need no
  signature."

## 1. Summary

Verdicts: **allowed** (the text permits it and our rules admit the licence id), **blocked** (the text or our rules
forbid it), **OPERATOR DECIDES** (the text leaves a question only the operator can settle; nothing is used until they
do), **UNRESOLVED** (the rights holder's own publication of these exact bytes could not be confirmed, or is gated; not
"allowed" until it is, see §2.6). "Benchmark" means rendering on the host to compare models, with no output shipped or
committed as art.

**Correction (coordinator, 2026-11-30, applied in §2.6):** identical bytes are evidence, but the grant comes from the
rights holder, not from a re-host's tag or a match between two re-hosts. Every row whose verdict rested on a re-host was
re-checked against the origin repo's own LFS sha256; the table below is the corrected one.

| Model | Part | Repo:file (as Lemonade loads it) | Licence | sha256 of the licence text | Benchmark use | Shipped-art use | Attribution / notice needed |
|---|---|---|---|---|---|---|---|
| Qwen-Image-2.1-Turbo-INT8 | main | `Comfy-Org/Qwen-Image-2.1`:`diffusion_models/qwen_image_2.1_turbo_int8_convrot.safetensors` (an int8 conversion of origin `Qwen/Qwen-Image-2.1-Turbo`; the licence follows the origin, §2.6) | Qwen Research License (2026-09-20), `qwen-research` | `8dc973f024ff95966bea25866efa443fd16776dcb1001e681e3d467ea572b28d` | allowed by the text ("evaluation"), after the operator accepts it | **blocked** (research/evaluation only; round-2 rule) | None for outputs. "Notice" line only if we redistribute weights (§3.c); "Built with Qwen" only if we train a model on outputs (§4.b) |
| | text encoder | `Comfy-Org/Qwen-Image-2.1`:`text_encoders/qwen3vl_8b_int8_convrot.safetensors` (a conversion; origin `Qwen/Qwen-Image-2.1-Turbo` `text_encoder/`) | `qwen-research` (follows the origin; §2.6) | same text | as main | **blocked** with the main model (every candidate origin is `qwen-research`) | as main |
| | VAE | `Comfy-Org/Qwen-Image-2.1`:`vae/qwen_image_2.1_vae_bf16.safetensors` (a conversion; origin bytes differ, §2.6) | `qwen-research` (follows the origin) | same text | as main | **blocked** with the main model | as main |
| Krea-2-Turbo | main | `Comfy-Org/Krea-2`:`diffusion_models/krea2_turbo_bf16.safetensors` (origin `krea/Krea-2-Turbo`:`turbo.safetensors` publishes the same bytes, LFS `78bbf8f4…`; origin gated, §2.6) | Krea 2 Community License v.1 (2026-06-22), `krea-2-community-license` | PDF `b82a2805162bde714a4eb27b9063c4fc3345d08a30be055134a6160e5430ba74`; publisher's plain text `7cd975008d1b944452d1fca9e9a6099e5cd4c46d36fdc283c7691da9307fc29e` | OPERATOR DECIDES: the text allows it, but it is use-restricted (needs a signature), §4.2 requires content filtering, the upstream repo is gated, and the incorporated Acceptable Use Policy is unread | OPERATOR DECIDES (§2.2) | No credit line required for outputs. Copy of the Agreement + "Notice" file only if we distribute the model "or a product or service … that contains any of them" (§3.1) |
| | text encoder | `Comfy-Org/Krea-2`:`text_encoders/qwen3vl_4b_bf16.safetensors` | **UNRESOLVED**: neither origin (`krea/Krea-2-Turbo`, gated; `Qwen/Qwen3-VL-4B-Instruct`, `apache-2.0`) publishes these bytes (§2.6) | Krea text as above | UNRESOLVED | UNRESOLVED | — |
| | VAE | `Comfy-Org/Krea-2`:`vae/qwen_image_vae.safetensors` | **UNRESOLVED**: neither origin (`Qwen/Qwen-Image` `vae/`, `apache-2.0`; `krea/Krea-2-Turbo` `vae/`, gated) publishes these bytes; the match is between two Comfy re-hosts only (§2.6) | Qwen-Image card `c70f9851b364e5d6209305d6f07e065086126132ecc24805c652de45d3d92ca8` | UNRESOLVED | UNRESOLVED | — |
| RealESRGAN-x4plus | upscaler (one file) | `amd/realesrgan-x4plus`:`RealESRGAN_x4plus.pth` (re-host of the `xinntao/Real-ESRGAN` v0.1.0 release asset; origin bytes confirmed, §2.6) | BSD-3-Clause (origin repo's licence) | `110e4f4c8a8d52cda42839a978bc38f19a9260a648cbf6d41520f2d173b603ca` | allowed (origin asset sha256 `4fa0d389…`, 67,040,989 B, identical to the re-host; the host agent (doris-windows, the Tillandsias host session) downloaded and hashed it on the host on 2026-11-30, not in the forge) | allowed | Copyright notice + licence only if we redistribute the weights; credits line "Real-ESRGAN / Xintao Wang · BSD-3-Clause" |
| Flux-2-Klein-4B | main | `black-forest-labs/FLUX.2-klein-4B`:`flux-2-klein-4b.safetensors` (the origin itself; the Comfy copy has the same LFS sha256 `ec3d4e73…`) | Apache-2.0 | `ca02bc51900ab07789d1b70283329e7137f5af98f5161c23a1c81fc38a4af1fe` | allowed | allowed | No duty for outputs (Apache §4 binds redistribution only); credits line "FLUX.2 [klein] 4B / Black Forest Labs · Apache-2.0" |
| | text encoder | `Comfy-Org/Flux-2-Klein-4B`:`split_files/text_encoders/qwen_3_4b.safetensors` | **UNRESOLVED**: neither origin (`Qwen/Qwen3-4B`, `black-forest-labs/FLUX.2-klein-4B` `text_encoder/`, both `apache-2.0`) publishes these bytes (§2.6) | Qwen3-4B LICENSE `832dd9e00a68dd83b3c3fb9f5588dad7dcf337a0db50f7d9483f310cd292e92e` | UNRESOLVED | UNRESOLVED: the fix (loading BFL's own `text_encoder/` shards) is an upstream Lemonade recipe change; the host agent is drafting a lemonade-sdk issue for the operator to approve | credits line "Qwen3 / Qwen · Apache-2.0" |
| | VAE | `Comfy-Org/Flux-2-Klein-4B`:`split_files/vae/flux2-vae.safetensors` | **UNRESOLVED**: the origin bytes are `black-forest-labs/FLUX.2-dev`:`ae.safetensors` (oid match: yes), a **gated** repo tagged `flux-non-commercial-license`; BFL's GitHub README says that file is Apache 2.0 (§2.6) | BFL `flux2` README `435753749320bbb395c15983e63e3dc73936c03f0f1870c628e7bf922c55eef7` | UNRESOLVED | UNRESOLVED | — |
| Flux-2-Klein-9B (APPROVED for shipped art 2026-11-30, confirmed 2026-12-01; see Operator confirmation) | main | `unsloth/FLUX.2-klein-9B-GGUF`:`flux-2-klein-9b-Q8_0.gguf` (a GGUF conversion of origin `black-forest-labs/FLUX.2-klein-9B`, gated) | FLUX Non-Commercial License v2.1, `flux-non-commercial-license` (follows the origin's tag; text read from BFL's GitHub copy, §2.5) | `468d9f4332c0c895e9132c035982a40a12750092603a2e910913cb49aa887d3b` | OPERATOR DECIDES: testing is a Non-Commercial Purpose (§1.c (i)/(ii)), but the upstream is gated and on the round-2 OUT list | **OPERATOR DECIDES** (§3: the open question, verbatim clauses) | If used: §2.e(ii) AI disclosure "to the extent required under applicable law"; §2.e(i) filters or review; Attribution Notice (§3.b) only if we distribute the model |
| | text encoder | `unsloth/Qwen3-8B-GGUF`:`Qwen3-8B-Q8_0.gguf` (a GGUF conversion of `Qwen/Qwen3-8B`) | Apache-2.0: a conversion's licence follows the origin model's, `Qwen/Qwen3-8B` (`apache-2.0`, LICENSE read). Byte match is impossible by nature (§2.6) | Qwen3-8B LICENSE `832dd9e00a68dd83b3c3fb9f5588dad7dcf337a0db50f7d9483f310cd292e92e` | allowed | allowed (as a part) | credits line "Qwen3 / Qwen · Apache-2.0" |
| | VAE | `Comfy-Org/Flux-2-Klein-9B`:`split_files/vae/flux2-vae.safetensors` (the same bytes as the 4B row) | **UNRESOLVED**, as the 4B VAE (origin `FLUX.2-dev`:`ae.safetensors`, gated) | as the 4B VAE | UNRESOLVED | UNRESOLVED | — |

**In short.** Only the Flux-2-Klein-4B diffusion model is allowed outright: its origin repo publishes those exact
bytes under Apache-2.0. Real-ESRGAN is allowed too: the host agent hashed the origin's
release asset on the host and it matches the re-host (§2.6). The Klein-4B text encoder and VAE are **UNRESOLVED**
until the bytes Lemonade loads are confirmed at the rights holder (§2.6 says how each would resolve). Qwen-Image-2.1 is research/evaluation-only:
benchmarks at most, never shipped art. Krea-2 and Flux-2-Klein-9B are the operator's decisions, and neither is on the
allowlist; the 9B is already listed OUT in round 2 (row 11) and in the 2026-11-01 review (row 2b, "**Not
shippable.**", then unread because the text was gated). Both their VAEs, and Krea's text encoder, are UNRESOLVED as
well.

## 2. The texts and the per-part evidence

### 2.1 Qwen-Image-2.1 (Qwen Research License)

| Evidence | Pin | sha256 | Bytes |
|---|---|---|---:|
| LICENSE (pinned as `licences/texts/qwen-research-license-2026-09-20.md`) | https://huggingface.co/Qwen/Qwen-Image-2.1/raw/d26bb61231c349cf6b7896fa83353113880e1ba3/LICENSE | `8dc973f024ff95966bea25866efa443fd16776dcb1001e681e3d467ea572b28d` | 7,831 |
| Turbo LICENSE (byte-identical) | https://huggingface.co/Qwen/Qwen-Image-2.1-Turbo/raw/fc13ba1986fcb905854dc8de2f52eee395f49b5b/LICENSE | same | 7,831 |
| Comfy repack card (line 2–4: `license: other`, `license_name: qwen-research`, `license_link: …/Qwen/Qwen-Image-2.1/blob/main/LICENSE`) | https://huggingface.co/Comfy-Org/Qwen-Image-2.1/raw/aacf31a6d48e707f352ecba714cee0680da3479b/README.md | `b9b2c10d06dbe2555326b366b227fd86885be42db73f2f98c804fe95c6e6175c` | 7,547 |
| Qwen-Image-2.1 card, line 157: "This model is licensed under the [Qwen Research License Agreement](./LICENSE)." | https://huggingface.co/Qwen/Qwen-Image-2.1/raw/d26bb61231c349cf6b7896fa83353113880e1ba3/README.md | `d4aee8d372df2a890b6283e7d1885e3f68b57190c7d3f4b9466a61beffc16016` | 5,707 |

Clauses (line numbers of the pinned file):
- Line 16, §1.i: "\"Non-Commercial\" shall mean for research or evaluation purposes only."
- Line 19, §2.a: "You are granted a non-exclusive, worldwide, non-transferable and royalty-free limited license under
  our intellectual property or other rights owned by us embodied in the Materials to use, reproduce, distribute, copy,
  create derivative works of, and make modifications to the Materials FOR NON-COMMERCIAL PURPOSES ONLY."
- Line 20, §2.b: "You shall not use the Materials for any commercial purpose without obtaining a separate commercial
  license from us."
- Line 26, §3.c (only when we distribute the Materials): "\"Qwen is licensed under the Qwen RESEARCH LICENSE
  AGREEMENT, Copyright (c) 2026 Hangzhou Tongyi Laboratory Technology Co., Ltd. All Rights Reserved.\""
- Line 31, §4.b: "If you use the Materials or any outputs or results therefrom to create, train, fine-tune, or improve
  an AI model that is distributed or made available, you shall prominently display “Built with Qwen” or “Improved
  using Qwen” in the related product documentation."

**Verdict.** Research or evaluation only. A side-by-side benchmark on the host is "evaluation"; shipping the output as
game art is neither research nor evaluation, and round 2's rule ("research-only is OUT") blocks it in any case.

**Text encoder.** `qwen3vl_8b_*` is a Qwen3-VL 8B. The stock `Qwen/Qwen3-VL-8B-Instruct` is `apache-2.0` (card
`6d5d06e0c3f069097002445d30dce9ee107db3afaf15563f09e6df49b8dcb4d7`, rev `0c351dd0…`, line 2). But the upstream that
Comfy repackaged is `Qwen/Qwen-Image-2.1`'s own `text_encoder/` (`Qwen3VLForConditionalGeneration`, config at the same
revision), which sits in the `qwen-research` repo, and its shards' LFS hashes do not match the stock Instruct shards
(e.g. `9047facc…` vs `8be88fb5…`; different sharding or different weights, which the API cannot tell apart). So the
file as obtained is covered by `qwen-research`. It makes no difference here: the main model blocks shipping anyway.

**VAE.** `qwen_image_2.1_vae_bf16.safetensors` (LFS `bb21f747…`) is not the Qwen-Image (Apache) VAE (`a70580f0…`). It
exists only in the `qwen-research` repos, so it is `qwen-research`.

### 2.2 Krea-2-Turbo (Krea 2 Community License)

| Evidence | Pin | sha256 | Bytes |
|---|---|---|---:|
| LICENSE.pdf, Comfy re-host (pinned as `licences/texts/krea-2-community-license-v1.pdf`) | https://huggingface.co/Comfy-Org/Krea-2/resolve/588feaf955b08b9ac4723eeb751752ab045dba71/LICENSE.pdf | `b82a2805162bde714a4eb27b9063c4fc3345d08a30be055134a6160e5430ba74` | 137,711 |
| The same PDF at the publisher's GitHub (the `license_link` of `krea/Krea-2-Turbo`'s own card metadata) | https://cdn.jsdelivr.net/gh/krea-ai/krea-2@db3984fbc6e13b34c0064990fc2d95ac64d00058/assets/hf_samples/LICENSE.pdf | same | 137,711 |
| The publisher's plain text (pinned as `licences/texts/krea-2-community-license-v1.md`) | https://raw.githubusercontent.com/krea-ai/krea-2/db3984fbc6e13b34c0064990fc2d95ac64d00058/docs/KREA-2-COMMUNITY-LICENSE | `7cd975008d1b944452d1fca9e9a6099e5cd4c46d36fdc283c7691da9307fc29e` | 14,630 |
| `krea/Krea-2-Turbo` LICENSE.pdf | https://huggingface.co/krea/Krea-2-Turbo/resolve/98e0fe118d17c9e3547fbb2e25acdbae2cadf7c7/LICENSE.pdf | **401** (gated: `auto`); the API lists the file with the same LFS sha256 `b82a2805…` | — |
| Acceptable Use Policy (linked from the PDF: `/URI (https://krea.ai/krea-2-use-policy)`) and https://krea.ai/krea-2-licensing | — | **unreachable**: the forge proxy resets krea.ai (`curl: (56) Recv failure`). Not routed around (CLAUDE.md §8) | — |

`krea-ai/krea-2`'s own `LICENSE.md` (`50e67517…`) is Apache-2.0: it covers the inference **code**, not the weights. Its
README line 114: "Both model weights are under our [community license](https://www.krea.ai/krea-2-licensing) with
permissive use."

**Extraction of the PDF** (the forge has no `pdftotext`): `tools/pdftext` (Go, standard library only) inflates the
FlateDecode content streams, maps the Identity-H glyph codes through each font's ToUnicode CMap, and breaks lines on
baseline changes. `go build -o ~/.cache/tillandsias-project/bin/pdftext ./tools/pdftext` then
`pdftext licences/texts/krea-2-community-license-v1.pdf > licences/texts/krea-2-community-license-v1.pdf.txt`
(`f9a15d114f1962df11c89483a75ab450648d336ce4009cb6d4160a6e8761cda8`, 15,022 B, no unmapped glyphs). Compared word by
word with the publisher's plain text (curly quotes folded, case folded), the two differ only in the PDF's extra heading
"KREA 2 COMMUNITY LICENSE AGREEMENT", one space (`"you" ),` vs `"you"),`), and the PDF setting the "BY DOWNLOADING…"
paragraph in capitals. So the quotes below are taken from the plain text, and they say what the PDF says.

Clauses (line numbers of `krea-2-community-license-v1.md`):
- Line 9, "Commercial Use": "\"Commercial Use\" means any use of the Krea Model, Derivatives, or Outputs in connection
  with any business, trade, or commercial activity, including but not limited to the sale, licensing, or distribution
  of products or services, or the generation of revenue, whether directly or indirectly."
- Line 17, "Output": "\"Output\" means any content, data, images, or other materials generated by the Krea Model or any
  Derivative Model in response to an input or prompt. For the avoidance of doubt, Outputs do not include any components
  of the Krea Model, such as fine-tuned versions, weights, or parameters."
- Line 22, §2.1 grant: "Subject to this Agreement, Krea grants you a limited, non-exclusive, worldwide,
  non-transferable, non-sublicensable, revocable, royalty-free license to use, reproduce, distribute, copy, create
  Derivatives of, make modifications to, and generate Outputs from the Krea Model. Commercial Use of the Krea Model is
  permitted under this Agreement only if you satisfy the requirements of Section 2.3. Any Commercial Use that does not
  satisfy Section 2.3 requires an Enterprise License from Krea prior to such use."
- Line 26, §2.3: "Commercial Use under this Agreement of the Krea Model, Derivatives, or Outputs is permitted only if
  you (including all affiliated entities under common ownership or control) have total company-wide annual revenue of
  less than one million United States dollars ($1,000,000 USD), calculated on a trailing twelve-month basis and
  including all revenue from all sources."
- Line 29, §3.1 (distribution): "If you distribute or make available the Krea Model (or any Derivative thereof), or a
  product or service (including another AI model) that contains any of them, you shall (a) provide a copy of this
  Agreement and require each recipient to be bound by the Terms of this Agreement; … and (c) retain the following
  attribution notice within a \"Notice\" text file distributed as part of such copies: \"Krea 2 is licensed under the
  Krea 2 Community License Agreement. For more information, visit https://krea.ai/krea-2-licensing.\""
- Lines 36–39, §4.1(a): "You shall not, and shall not permit any third party to: … Use the Krea Model, any Derivative,
  or any Output in violation of applicable law, regulation, this Agreement, or the Acceptable Use Policy;"
- Line 50, §4.2: "You must implement reasonable and appropriate Content Filter measures to detect, prevent, and
  mitigate the generation or distribution of prohibited, harmful, or unlawful content through your deployment of the
  Krea Model or any Derivative. Such measures may include, but are not limited to: … (c) manual human review processes;"
- Line 54, §4.3: "Where required by applicable law, regulation, or platform policy, you must clearly disclose that
  Outputs were generated using artificial intelligence."
- Line 56, §4.4: "You must comply with the Acceptable Use Policy, which is incorporated herein by reference."
- Line 63, §5.3: "You own all Outputs you generate, subject to your compliance with this Agreement. Krea claims no
  ownership of Outputs."
- Line 85, §9.2: "Krea may terminate this Agreement or any rights granted to you under this Agreement for any reason upon thirty
  (30) days' prior written or electronic notice to you."

**What the operator would decide.** The text permits commercial use of Outputs below $1M revenue, and we own the
Outputs, so the licence is not non-commercial. Against admitting it: the id is not on the allowlist; the upstream repo
is gated (round 2 rule); the Acceptable Use Policy it incorporates is unread; §4.1 says we shall not "permit any third
party" to use an Output in violation of "this Agreement", and a GPL-3.0 game cannot pass terms on to whoever reuses its
art (§4 below); and §9.2 lets Krea end the licence at will.

**Text encoder.** `qwen3vl_4b_bf16.safetensors` (LFS `36f3ff44…`, 8,875,719,384 B) comes from the Krea repo, whose tag
is the Krea licence. The stock `Qwen/Qwen3-VL-4B-Instruct` is `apache-2.0` (card `a884e5e7…`, rev `ebb281ec…`) and
nearly the same size (8,875,719,344 B over two shards). Krea's own `text_encoder/model.safetensors` (8,875,715,136 B)
sits in the gated repo (its config returned 401). Origin check: §2.6 (UNRESOLVED).

**VAE.** `qwen_image_vae.safetensors` has LFS sha256 `a70580f0213e67967ee9c95f05bb400e8fb08307e017a924bf3441223e023d1f`,
the same as `Comfy-Org/Qwen-Image_ComfyUI`:`split_files/vae/qwen_image_vae.safetensors` (repo `apache-2.0`, rev
`1f12b17b…`, base `Qwen/Qwen-Image`), whose card (rev `75e0b4be…`, line 119) says "Qwen-Image is licensed under Apache
2.0." That match is between two Comfy re-hosts only; the origin check (§2.6) found neither Qwen nor Krea
publishing these bytes, so the row is UNRESOLVED.

### 2.3 RealESRGAN-x4plus (BSD-3-Clause)

| Evidence | Pin | sha256 | Bytes |
|---|---|---|---:|
| LICENSE, AMD mirror (pinned as `licences/texts/bsd-3-clause-real-esrgan.md`) | https://huggingface.co/amd/realesrgan-x4plus/raw/bda69abcaf525425b371622349e975245ae090c2/LICENSE | `110e4f4c8a8d52cda42839a978bc38f19a9260a648cbf6d41520f2d173b603ca` | 1,546 |
| LICENSE, upstream | https://raw.githubusercontent.com/xinntao/Real-ESRGAN/a4abfb2979a7bbff3f69f58f58ae324608821e27/LICENSE | `4a699ec4863d96a91fc265948a0c90033f7e8735d515524dcf3444736406e0c2` | 1,519 |
| AMD card, line 21: "The file is a 1:1 mirror of the asset originally released by Xintao Wang on **July 22, 2021** as part of [Real-ESRGAN v0.1.0]"; line 35: "BSD 3-Clause … Copyright (c) 2021 Xintao Wang" | https://huggingface.co/amd/realesrgan-x4plus/raw/bda69abcaf525425b371622349e975245ae090c2/README.md | `eeb353c7cc2fec555fbb9846643ee0ee23798d741634ae3eefc01818c0bcac01` | 6,036 |

The two LICENSE files hash differently only because the AMD copy has CRLF line ends and no final newline (`tr -d '\r'`
then `diff`: no other difference). Weight file LFS sha256 `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`.
BSD-3 binds redistribution of the software ("Redistributions in binary form must reproduce the above copyright
notice"); upscaled outputs carry no condition. The licence id is allowlisted (2026-11-01 review, row 11), and the
bytes are the origin's: the host agent hashed the v0.1.0 release asset on the host (§2.6).

### 2.4 Flux-2-Klein-4B (Apache-2.0)

| Evidence | Pin | sha256 | Bytes |
|---|---|---|---:|
| LICENSE.md (pinned as `licences/texts/apache-2.0-flux-2-klein-4b.md`) | https://huggingface.co/black-forest-labs/FLUX.2-klein-4B/raw/e7b7dc27f91deacad38e78976d1f2b499d76a294/LICENSE.md | `ca02bc51900ab07789d1b70283329e7137f5af98f5161c23a1c81fc38a4af1fe` | 9,584 |
| Card, line 31: "Open weights available for commercial use under the [Apache 2.0 license]" | …/FLUX.2-klein-4B/raw/e7b7dc27…/README.md | `bd447051cf2db4bf67b992e563d89c35ebf1123f009c063361a222ab14e1c4f7` | 9,991 |
| Comfy repack card (`license: apache-2.0`, base FLUX.2-klein-4B and -base-4B); `Comfy-Org/vae-text-encorder-for-flux-klein-4b` now redirects here (HTTP 200 at `Comfy-Org/Flux-2-Klein-4B`, same revision `5b3abca5…`) | https://huggingface.co/Comfy-Org/Flux-2-Klein-4B/raw/5b3abca5c0dc1ecd4eaf3340868d09063fc1c965/README.md | `b204b17a3cc09c40c6b600d200de6733fbf1081c741ff0f0ad22100e2e9561b5` | 1,763 |
| Qwen3-4B LICENSE (Apache-2.0) | https://huggingface.co/Qwen/Qwen3-4B/raw/1cfa9a7208912126459214e8b04321603b3df60c/LICENSE | `832dd9e00a68dd83b3c3fb9f5588dad7dcf337a0db50f7d9483f310cd292e92e` | 11,343 |
| FLUX.2-VAE card (`license: apache-2.0`; line 92 "This model is licensed under the https://www.apache.org/licenses/LICENSE-2.0.") | https://huggingface.co/black-forest-labs/FLUX.2-VAE/raw/a3efc24f613ef42d9428af62fdbd6f5fd8856c4a/README.md | `b8e19f407064ea4dbeaa2354d99a2bc0ccf0631fe427a4ad217663684c989b91` | 3,862 |
| BFL `flux2` README, line 111: "The autoencoder is released under [Apache 2.0] … and can be found [here](https://huggingface.co/black-forest-labs/FLUX.2-dev/blob/main/ae.safetensors)." | https://raw.githubusercontent.com/black-forest-labs/flux2/50fe5162777813d869182b139e83b10743caef15/README.md | `435753749320bbb395c15983e63e3dc73936c03f0f1870c628e7bf922c55eef7` | 8,466 |

- The diffusion file is the same in both repos: LFS `ec3d4e73…` in `black-forest-labs/FLUX.2-klein-4B` and in
  `Comfy-Org/Flux-2-Klein-4B`.
- Text encoder: BFL's own klein-4B repo ships its `text_encoder/` as `Qwen3ForCausalLM` under the repo's Apache-2.0;
  the Comfy single file `qwen_3_4b.safetensors` (8,044,982,048 B) matches in size within a header (BFL shards
  8,044,981,992 B; stock Qwen3-4B 8,044,982,000 B), but no origin publishes these bytes: UNRESOLVED (§2.6).
- VAE: the Comfy `flux2-vae.safetensors` (LFS `868fe7b3…`, 336,211,292 B) is byte-identical to
  `black-forest-labs/FLUX.2-dev`:`ae.safetensors`, which is gated and tagged `flux-non-commercial-license`; BFL's
  README says that file is Apache 2.0. UNRESOLVED (§2.6). The earlier reading ("tagged Apache-2.0 by the Comfy 4B repo")
  rested on a re-host's tag and is withdrawn.
- The card (line 113) "encourage[s] deployers to implement these mitigations [filters]" for 4B; it does not require
  them.

### 2.5 Flux-2-Klein-9B (FLUX Non-Commercial License v2.1; proposed only)

| Evidence | Pin | sha256 | Bytes |
|---|---|---|---:|
| LICENSE.md, unsloth GGUF (pinned as `licences/texts/flux-non-commercial-license-v2.1.md`) | https://huggingface.co/unsloth/FLUX.2-klein-9B-GGUF/raw/6db9b2d0479c98795589c94c9beef5cc818c6966/LICENSE.md | `468d9f4332c0c895e9132c035982a40a12750092603a2e910913cb49aa887d3b` | 18,158 |
| BFL's public copy, `model_licenses/LICENSE-FLUX-NON-COMMERICAL` (sic) | https://raw.githubusercontent.com/black-forest-labs/flux2/50fe5162777813d869182b139e83b10743caef15/model_licenses/LICENSE-FLUX-NON-COMMERICAL | `e98f298dae1bcc91aeb13e30948d8600418d8a161840e34078bbaf2b18abcecc` | 18,157 |
| Upstream `black-forest-labs/FLUX.2-klein-9B` LICENSE.md | https://huggingface.co/black-forest-labs/FLUX.2-klein-9B/raw/1498bcb8aaebb230bae82c34b02ecc4087beebac/LICENSE.md | **401** (gated: `auto`); not read | — |
| unsloth card front matter: `extra_gated_prompt`: "By clicking \"Agree\", you agree to the [FLUX Non-Commercial License Agreement](LICENSE.md) and acknowledge the [Acceptable Use Policy](https://bfl.ai/legal/usage-policy)." The repo itself is not gated (`gated: false`) | https://huggingface.co/unsloth/FLUX.2-klein-9B-GGUF/raw/6db9b2d0479c98795589c94c9beef5cc818c6966/README.md | `8498d3881e4ed8e1136ef42b181a55f77367e8f7bf75b90a93c8be33171cd361` | 11,557 |
| BFL Usage Policy (https://bfl.ai/legal/usage-policy) and https://bfl.ai/licensing | — | **unreachable**: the forge proxy resets bfl.ai. Not routed around | — |
| `unsloth/Qwen3-8B-GGUF` card (`license: apache-2.0`, base `Qwen/Qwen3-8B`) | https://huggingface.co/unsloth/Qwen3-8B-GGUF/raw/a6adef130ffb23ddaf1a62fec9dced968c9bc482/README.md | `47086fb5cbb8713da814a2de41b8268366a52e9562a03e514d236b8a974403c4` | 20,119 |
| Qwen3-8B LICENSE (Apache-2.0; byte-identical to Qwen3-4B's) | https://huggingface.co/Qwen/Qwen3-8B/raw/b968826d9c46dd6066d109eabc6255188de91218/LICENSE | `832dd9e00a68dd83b3c3fb9f5588dad7dcf337a0db50f7d9483f310cd292e92e` | 11,343 |
| Comfy 9B card (`license_name: flux-non-commercial-license`); `Comfy-Org/vae-text-encorder-for-flux-klein-9b` now redirects here (rev `1138ce88…`) | https://huggingface.co/Comfy-Org/Flux-2-Klein-9B/raw/1138ce884c8e977cdacacbe779784fec4426bb3f/README.md | `d998f772fc805ce108cc843f77fb6afb02d511d0675fea7f91d9f91dbf7f11dc` | 756 |

- The unsloth text and BFL's GitHub copy differ only by the final newline (`diff`), so "byte-identical to the
  upstream" holds for the GitHub copy up to that newline. The gated Hugging Face upstream itself could not be read, so
  its bytes are unverified today.
- **BFL's own README contradicts itself about which licence the 9B uses.** Its table (line 25) links
  "FLUX.2 [klein] 9B" to "[FLUX Non-Commercial License](model_licenses/LICENSE-FLUX-NON-COMMERICAL)" (v2.1, the text
  pinned here), but its prose (line 75) says "9B models use the [FLUX.2-dev Non-Commercial License](model_licenses/LICENSE-FLUX-DEV)",
  a different text ("FLUX [dev] Non-Commercial License v2.0", `49d6e28784b26ba85d2849a68c2d1144600f0bf52136878cd152f604c65580a8`,
  18,764 B, not pinned). The model repos' metadata (`flux-non-commercial-license`) and the unsloth copy agree with
  v2.1. The operator may want to know which one BFL means before deciding.
- GGUF weight LFS sha256 `68957129335ce59ddadcb771f9c375f0ceb587b9c03a104e427fe303d3aab4c6` (10,245,691,680 B); text
  encoder `0cfbf745760f07a76ddeb358dd025a27f2e11d1ca9c9a4169a373d52990fe86e`.

### 2.6 Origin check: who publishes these exact bytes (coordinator correction, 2026-11-30)

Rule (coordinator, via the lead): the grant comes from the rights holder. For each part whose verdict rested on a
re-host, the origin repo was checked for the same bytes with the Hugging Face API, without downloading weights:
`/api/models/<repo>/tree/main/<dir>` (field `lfs.oid`) and, where a gated repo masks that field,
`/api/models/<repo>?blobs=true` (field `lfs.sha256`, which the API still returns for gated repos). Queried 2026-11-30,
19:23:25–19:24:11 UTC. A conversion (GGUF, int8, a re-packed single file) can never match its origin's bytes; its
licence follows the origin model's licence, named below. Rows with no confirmed origin bytes, or only gated ones, are
UNRESOLVED.

| Part (file, LFS sha256) | Origin repo(s) checked | Origin publishes these exact bytes? | Origin's licence for them | Verdict |
|---|---|---|---|---|
| Flux-2-Klein-4B main, `flux-2-klein-4b.safetensors` `ec3d4e73…` | `black-forest-labs/FLUX.2-klein-4B` | **yes** (oid `ec3d4e73…`) | `apache-2.0` (LICENSE.md `ca02bc51…`) | allowed |
| FLUX.2 VAE (4B and 9B Comfy repos), `flux2-vae.safetensors` `868fe7b343cc8f3a19dbcfcafbc3d5f888802be3f89bd81b65b3621a066ce8f3`, 336,211,292 B | `black-forest-labs/FLUX.2-klein-4B` `vae/` (`ca70d220…`, 168,120,878 B, diffusers bf16); `FLUX.2-klein-base-4B` `vae/` (same `ca70d220…`); `FLUX.2-klein-9B`, `-base-9B`, `-9b-kv` `vae/` (gated, masked, 168,120,878 B); `FLUX.2-VAE` (now `FLUX.2-small-decoder`, a small-decoder VAE: `d8d52ba0…`, `ea4273f0…`, `ad783347…`); `FLUX.2-dev` (`ae.safetensors`, `vae/` `d64f3a68…`) | **yes, but gated**: `black-forest-labs/FLUX.2-dev`:`ae.safetensors` has sha256 `868fe7b3…`, 336,211,292 B (rev `e8af80c9…`, `gated: auto`) | The repo is tagged `flux-non-commercial-license`; its card is gated (401). BFL's GitHub README (line 111, read) says this very file is "released under [Apache 2.0]". No ungated BFL repo publishes these bytes | **UNRESOLVED** (gated origin; the repo tag and BFL's README disagree) |
| Krea VAE, `qwen_image_vae.safetensors` `a70580f0213e67967ee9c95f05bb400e8fb08307e017a924bf3441223e023d1f`, 253,806,246 B | `Qwen/Qwen-Image` `vae/` (`0c8bc8b758c649abef9ea407b95408389a3b2f610d0d10fcb054fe171d0a8344`, 253,806,966 B; the same file in `Qwen-Image-2512`, `-Edit`, `-Edit-2509`, `-Edit-2511`); `krea/Krea-2-Turbo` and `krea/Krea-2-Raw` `vae/` (`ab1b6110…`, 507,591,892 B, gated) | **no** (Qwen's file is a diffusers-format file 720 B larger; Krea's is a different, larger file). The only match is `Comfy-Org/Qwen-Image_ComfyUI`, another re-host | Qwen: `apache-2.0`; Krea: `krea-2-community-license` | **UNRESOLVED** |
| Krea text encoder, `qwen3vl_4b_bf16.safetensors` `36f3ff447ef59201722e8f9ce6020c9819fdcfba6aa2608c4e09b1c0ce114e34` | `krea/Krea-2-Turbo` `text_encoder/model.safetensors` (`8434db05…`, gated; same in `Krea-2-Raw`); `Qwen/Qwen3-VL-4B-Instruct` (two shards, `30a01a05…`, `046296a2…`) | **no** | Krea: `krea-2-community-license`; Qwen: `apache-2.0` | **UNRESOLVED** |
| Flux-2-Klein-4B text encoder, `qwen_3_4b.safetensors` `6c671498573ac2f7a5501502ccce8d2b08ea6ca2f661c458e708f36b36edfc5a` | `Qwen/Qwen3-4B` (three shards, `328a91d3…`, `6cd087b3…`, `e4bf4369…`); `black-forest-labs/FLUX.2-klein-4B` `text_encoder/` (`8c0506e7…`, `82f2bd83…`) | **no** (a re-packed single file) | both `apache-2.0` | **UNRESOLVED**; resolves when Lemonade loads BFL's own `text_encoder/` shards, an upstream Lemonade recipe change (the host agent is drafting a lemonade-sdk issue for the operator to approve) |
| Flux-2-Klein-9B text encoder, `Qwen3-8B-Q8_0.gguf` `0cfbf745…` | `Qwen/Qwen3-8B` (rev `b968826d…`) | not applicable: a GGUF conversion | follows the origin: `Qwen/Qwen3-8B`, `apache-2.0` (LICENSE `832dd9e0…`, read) | allowed (licence of the origin model) |
| Flux-2-Klein-9B main, `flux-2-klein-9b-Q8_0.gguf` `68957129…` | `black-forest-labs/FLUX.2-klein-9B` (gated; `flux-2-klein-9b.safetensors` masked) | not applicable: a GGUF conversion | follows the origin: `flux-non-commercial-license` (v2.1 per the repo tag; see the README contradiction in §2.5) | OPERATOR DECIDES (unchanged) |
| Krea-2-Turbo main, `krea2_turbo_bf16.safetensors` `78bbf8f4…` | `krea/Krea-2-Turbo` `turbo.safetensors` | **yes** (`78bbf8f4…`, via `?blobs=true`; repo gated) | `krea-2-community-license`; the text itself was read from Krea's own GitHub (§2.2) | OPERATOR DECIDES (unchanged) |
| Qwen-Image-2.1 main, text encoder, VAE (`8144a018…`, `8bfd0f6e…`, `bb21f747…`) | `Qwen/Qwen-Image-2.1-Turbo` (transformer `6cccd922…`/`69f53ebb…`, text encoder `a1eee823…`, VAE `71879ffd…`, 675,508,656 B); `Qwen/Qwen-Image-2.1` | **no**: Comfy's int8/bf16 single files are conversions | follows the origin: `qwen-research` for every candidate | blocked (unchanged; no reading makes it shippable) |
| Real-ESRGAN, `RealESRGAN_x4plus.pth` `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`, 67,040,989 B | `xinntao/Real-ESRGAN` release v0.1.0 asset, https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth (GitHub API: size 67,040,989 B, no `digest` published) | **yes**: sha256 `4fa0d389…`, 67,040,989 B, identical to the AMD re-host. Hash taken on the host by the host agent (doris-windows, the Tillandsias host session) on 2026-11-30, relayed by the lead; the forge did not download the file | BSD-3-Clause (the origin repo's LICENSE, read) | **allowed** |

What changed from the first version of this file: the Flux-2-Klein-4B text encoder and VAE, the Krea VAE, the 9B VAE
and Real-ESRGAN went from "allowed" to **UNRESOLVED**; the Krea text encoder from "as main" to **UNRESOLVED**. The
first version's claim that the FLUX.2 VAE bytes could not be compared with `FLUX.2-dev/ae.safetensors` was wrong:
the blobs API shows they are the same bytes. Update (lead, 2026-11-30): Real-ESRGAN is back to allowed, by
origin, after the host agent hashed the release asset on the host.

## 3. The 9B: the operator's open question

**Question:** may Flux-2-Klein-9B outputs ship in demon_attack, a free, open-source (GPL-3.0) game whose art third
parties could reuse commercially?

The clauses, verbatim from `licences/texts/flux-non-commercial-license-v2.1.md` (sha256 `468d9f43…`), unsummarised:

> Line 10, §1.c: "“Non-Commercial Purpose” means any of the following uses, but only so far as you do not receive any
> direct or indirect payment arising from the use of the FLUX Model, Derivatives, or Content Filters (as defined
> below): (i) personal use for research, experimentation, and testing for the benefit of public knowledge, personal
> study, private entertainment, hobby projects, or otherwise not directly or indirectly connected to any commercial
> activities, business operations, or employment responsibilities; (ii) use by commercial or for-profit entities for
> testing, evaluation, or non-commercial research and development in a non-production environment; and (iii) use by
> any charitable organization for charitable purposes, or for testing or evaluation. For clarity, use (a) for
> revenue-generating activity, (b) in direct interactions with or that has impact on end users, or (c) to train, fine
> tune, or distill other models for commercial use, in each case, is not a Non-Commercial Purpose."

> Line 16, §2.b: "Non-Commercial Use Only.  You may only access, use, Distribute, or create Derivatives of the FLUX
> Model or Derivatives for Non-Commercial Purposes.  If you want to use a FLUX Model or a Derivative for any purpose
> that is not expressly authorized under this License, such as for a commercial activity, you must request a license
> from Company, which Company may grant to you in Company’s sole discretion and which additional use may be subject to
> a fee, royalty or other revenue share. Please see https://bfl.ai/licensing if you would like a commercial license."

> Line 18, §2.d: "Outputs. We claim no ownership rights in and to the Outputs. You are solely responsible for the
> Outputs you generate and their subsequent uses in accordance with this License. You may use Output for any purpose
> (including for commercial purposes), except as expressly prohibited herein. You may not use the Output to train,
> fine-tune, or distill a model that is competitive with a FLUX Model."

> Line 19, §2.e: "You may access, use, Distribute, or create Output of the FLUX Model or Derivatives if you: (i) (A)
> implement and maintain content filtering measures (“Content Filters”) for your use of the FLUX Model or Derivatives to
> prevent the creation, display, transmission, generation, or dissemination of unlawful or infringing content, which
> may include Content Filters that we may make available for use with the FLUX Model (“Provided Content Filters”), or
> (B) ensure Output undergoes review for unlawful or infringing content before public or non-public distribution,
> display, transmission or dissemination; and (ii) ensure Output includes disclosure (or other indication) that the
> Output was generated or modified using artificial intelligence technologies to the extent required under applicable
> law."

> Line 29–30, §4.a: "Restrictions.  You will not, and will not permit, assist or cause any third party to … use, modify,
> copy, reproduce, create Derivatives of, or Distribute the FLUX Model (or any Derivative thereof, or any data produced
> by the FLUX Model), in whole or in part, (i) for any commercial or production purposes, (ii) military purposes, (iii)
> purposes of surveillance, including any research or development relating to surveillance, (iv) biometric processing,
> (v) in any manner that infringes, misappropriates, or otherwise violates (or is likely to infringe, misappropriate, or
> otherwise violate) any third party’s legal rights, including rights of publicity or “digital replica” rights, (vi) in
> any unlawful, fraudulent, defamatory, or abusive activity, (vii) to generate unlawful content, including child sexual
> abuse material, or non-consensual intimate images; or (viii) in any manner that violates any applicable law and any
> privacy or security laws, …"

**The tension, stated plainly and not resolved.** §2.d appears to allow commercial use of Outputs ("You may use Output
for any purpose (including for commercial purposes)"), but only "except as expressly prohibited herein". §4.a forbids
using or distributing "any data produced by the FLUX Model" "for any commercial or production purposes", and says we
"will not permit, assist or cause any third party" to do so. Whether a generated image is "data produced by the FLUX
Model" and whether a shipped game is a "production purpose" are not defined. Separately, §2.b allows using the model
only for Non-Commercial Purposes, and §1.c excludes use "in direct interactions with or that has impact on end users";
art made for a public game reaches end users. Read one way, §2.d frees the Outputs and §4.a/§1.c govern only the
model's use; read the other way, making art for a shipped game is itself a production use that reaches end users, and
§4.a's "any data produced" reaches the art. The text does not settle which reading holds. The operator decides; this
file accepts nothing.

**Points the operator may weigh** (records, not advice):
- Precedent: the operator accepted non-commercial licences for the voice stack ("Non-commercial with a credit line is
  acceptable", `plan/voice-stack-research.md` §10.4). Those texts (Fish) defined non-commercial by intent ("not
  primarily intended for commercial advantage"); FLUX v2.1 instead lists end-user impact and production use as
  exclusions, whatever the intent.
- Earlier records already call the 9B out: `plan/licences-round-2.md` row 11 and §2.3 ("Non-commercial, gated");
  `plan/asset-pipeline/licence-review.md` row 2b ("**Not shippable.**", when the text was still unread).
- §2.e applies whichever reading wins: filters or a pre-release review of every output, and AI disclosure where the
  law requires it.
- §8.b: "We may terminate this License, in whole or in part, at any time upon notice (including electronic) to you."
- The BFL README's licence contradiction (§2.5) and the unread Usage Policy.
- The 4B diffusion model (Apache-2.0) has none of these questions; its VAE is the same file as the 9B's, and both
  are UNRESOLVED (§2.6).

## 4. The game's own licence, and downstream reuse of shipped art

The repo's `LICENSE` is GPL-3.0 (sha256 `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986`), the
same text the voice-stack research quoted [source: SPDX, "GPL-3.0-only.txt",
https://raw.githubusercontent.com/spdx/license-list-data/main/text/GPL-3.0-only.txt, read 2026-11-16]. Shipped art in
the repo goes out under it. Its clauses, by line of `LICENSE`:
- Line 205: "You may charge any price or no price for each copy that you convey" — anyone may sell the game, art
  included, or reuse the art in a commercial product, as long as they keep the GPL.
- Line 463: "You may not impose any further restrictions on the exercise of the rights granted or affirmed under this
  License." So the game cannot carry a model licence's "non-commercial" or "no production" condition on to the people
  who receive the art.

What follows: shipped art must come from a model whose licence puts no condition on what recipients do with the
outputs. Apache-2.0 and BSD-3 put none, once the bytes are confirmed at the rights holder (§2.6). Qwen research does
(research only). For Krea and FLUX v2.1 the question is the one in §2.2 and §3: whether their "shall not permit any
third party" clauses (Krea §4.1, FLUX §4.a) reach downstream commercial reuse that the GPL must allow. Round 1 reached
the same conclusion for audio: "None of the three restricts what third parties may do with the audio, so the clips can
sit in the GPL-3.0 repo" (`plan/licences-to-sign.md`, lines 91–92).

## 5. What would follow a decision (nothing here is done)

- **Allowed now** (allowlisted, no signature, per §10.4 item 4): the Flux-2-Klein-4B diffusion model and Real-ESRGAN.
  Credits lines when an output ships: "FLUX.2 [klein] 4B / Black Forest Labs · Apache-2.0", "Real-ESRGAN / Xintao
  Wang · BSD-3-Clause".
- **UNRESOLVED, how each resolves** (§2.6): the 4B text encoder by loading the origin's own files
  (`black-forest-labs/FLUX.2-klein-4B` `text_encoder/`), which is an upstream Lemonade recipe change: the host agent
  is drafting a lemonade-sdk issue for the operator to approve; the FLUX.2 VAE by the operator ruling on
  BFL's README statement against the gated `FLUX.2-dev` tag, or BFL publishing it ungated. Then the credits
  line "Qwen3 / Qwen · Apache-2.0".
- **Qwen-Image-2.1:** benchmark only, after the operator accepts the text; its outputs never enter `assets/`,
  `art/sprites/sources/` or a pick.
- **Krea-2 or Flux-2-Klein-9B:** if the operator admits either, the round-2 PR shape applies (round 2 §4): the text
  above, a `openspec/specs/third-party-licence-<id>/spec.md`, and an acknowledgement the operator signs on the host
  (`krea-2-community-license--krea-krea-2-turbo.yaml`, `flux-non-commercial-license-v2.1--black-forest-labs-flux-2-klein-9b.yaml`).
  No yaml is prepared here.

Pinned in this round: `licences/texts/qwen-research-license-2026-09-20.md`, `krea-2-community-license-v1.pdf`,
`krea-2-community-license-v1.md`, `krea-2-community-license-v1.pdf.txt` (derived, see §2.2),
`flux-non-commercial-license-v2.1.md`, `bsd-3-clause-real-esrgan.md`, `apache-2.0-flux-2-klein-4b.md`.

## Hold lifted (operator, 2026-12-02)
The 9B boss art is replaced by Apache-2.0 Qwen-Image-Edit-2511 picks for carrier1-thorn and carrier5-thorn (A5000 run 1,
`plan/render-runs/boss-rig-v2.md`; `recipe-qwen.json` per hull). The 9B picks and their recipes were removed from `game`
(they stay in git history and on `work/boss-heroes-9b` / `work/boss-live-1-cands`), and the operator asked for the
release: "merge everything else to main and push to remote". No FLUX file is in `game`, so the no-release rule above
no longer applies. Credits keep no FLUX rows (1b31ad8a).
