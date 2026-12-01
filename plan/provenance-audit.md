# Provenance audit (2026-11-16)

The rule (operator, 2026-11-16; `CLAUDE.md` §8; spec `development-workflow`, "Research provenance"): every research
conclusion in a spec or plan doc keeps its sources beside it (author or organisation, title, URL or citation, date
read). This audit lists every conclusion that lacked one. Each was re-sourced from a page actually opened, or marked
`UNSOURCED`. No citation was taken from memory or from a search snippet.

**Scope.** `plan/*research*.md` (including `plan/round2-research.md` and `plan/research-source-ledger.md`), every
`openspec/changes/*/design.md` (including the 15 archived on 2026-11-16) and `docs/styleguide/*.md`. Only claims
about the outside world count: facts about other games, perception, film and animation, browsers, tools, models,
licences and statistics. The project's own design decisions don't count, and neither do measurements that name the
repo test or tool that produced them.

**Totals.**

| Part | Files | Found | Re-sourced | Still unsourced | Contradicted by the source found |
|---|---|---:|---:|---:|---|
| R: research docs | `plan/*research*.md`, ledger | 19 | 3 | 16 | none |
| C: design docs (unshared) | 28 `design.md` | 12 | 7 | 5 | C-09 (in part) |
| D: style guides and designs under concurrent work | 2 style guides, 7 `design.md` | 23 | 9 | 14 | D-13, D-15 |
| **All** | | **54** | **19** | **35** | 3 |

**Where the marks are.** R and C citations and `[UNSOURCED: plan/provenance-audit.md#ID]` marks are written inline in
the source docs. The D files (`docs/styleguide/*`, and `bonus-levels`, `boss-grandeur`, `boss-hero-assets`,
`terrain-shadows`, `transition-ascent`, `alien-insignia`, `pwa-install` design) belong to workstreams that were open
when this audit ran, so their citations and marks are listed here only. Applying them inline is task 6.2 of
`guidelines-hardening`.

**Why so many are still unsourced.** On 2026-11-16 most hosts reset connections from the forge: Wikipedia, arXiv,
publishers, GDC Vault, Google's developer sites and PubMed. A row's "candidate" names a likely source that was not
opened. A candidate seen only as a search-result snippet is labelled `unread: snippet only`; it is not a read
source and does not count as re-sourced. Check it from another network before you cite it (task 6.3).

**Contradictions to act on.**
- C-09: `battle-metal-radio-rework` design says every current browser plays Opus. MDN's codec guide says Safari plays
  Opus in `<audio>` only inside CAF, so keep the AAC fallback (`plan/audio-backend.md`).
  **Decided 2026-11-17:** no fallback format (operator). The AAC twins were deleted; the game decodes Opus with
  `decodeAudioData`, not `<audio>`, and a browser that cannot (Safari before 18.4) plays the MIDI score through the
  synthesizer.
- D-13, D-15: `pwa-install` design. The Web Install origin trial's end and the other engines' positions are out of
  date (WebKit is opposed; Gecko has no signal).


## Part R

Conclusions checked are approximate counts of the outside-world claims reviewed. Project decisions and repo measurements were skipped.

- plan/atmosphere-research.md: about 38 checked, 6 unsourced
- plan/battle-metal-radio-research.md: 3 checked, 1 unsourced
- plan/endless-design-research.md: 4 checked, 0 unsourced
- plan/gargoyle-army-research.md: about 20 checked, 0 unsourced (all table rows carry URLs; the "Principles extracted" are design inferences from those rows)
- plan/research-original.md: 8 checked, 0 unsourced
- plan/research-source-ledger.md: about 24 checked, 8 unsourced
- plan/swarm-research.md: about 34 checked, 3 unsourced
- plan/transition-research.md: 3 checked, 0 unsourced
- plan/round2-research.md: about 9 checked, 1 unsourced

Access note: on 2026-11-16 WebFetch and curl got connection resets from almost every host (Wikipedia, arXiv, Nature, Springer, PNAS, GDC Vault, gamedeveloper.com, MathWorld, Britannica, archive.org). Only github.com, raw.githubusercontent.com, pypi.org, developer.mozilla.org, learn.microsoft.com, docs.flutter.dev and w3.org answered. Search snippets were not accepted as sources. Rows marked "candidate" name a likely source that was **not opened**. Check it before citing it.

| ID | File:line | Conclusion | Status | Source or note |
|---|---|---|---|---|
| <a id="R-01"></a>R-01 | plan/atmosphere-research.md:11-14 | Koschmieder law, visual range `−ln ε/β`, per-channel extinction makes distance blue, sun-aware fog warms | UNSOURCED | The source list has only "Tarel & Hautière (Koschmieder)", with no title or year. Quilez, "Better fog" (unread: snippet only). Candidate: Narasimhan & Nayar IJCV 2002 (already in the list). Not opened. |
| <a id="R-02"></a>R-02 | plan/atmosphere-research.md:26 | Ori blends fog colour and value over depth and uses non-linear depth of field | UNSOURCED | "Ori developer posts (Polycount)" names no author, title or URL. |
| <a id="R-03"></a>R-03 | plan/atmosphere-research.md:54 | Screen scroll and scale both ≈ 1/distance under perspective | UNSOURCED | Microsoft Learn "Projection Transform (Direct3D 9)" was opened, but its text does not state the 1/z relation outright, so it was not used. |
| <a id="R-04"></a>R-04 | plan/atmosphere-research.md:74 | Near-stillness (low parallax) reads as large size and distance | UNSOURCED | Tagged [inference] in the doc. This is the motion-parallax depth cue, but no perception source was reachable. |
| <a id="R-05"></a>R-05 | plan/atmosphere-research.md:107 | Saber's Swarm Engine: group motion when far, per-agent flocking when near | UNSOURCED | "Saber Swarm Engine coverage" is not a citation. |
| <a id="R-06"></a>R-06 | plan/atmosphere-research.md:130-131 | Lemniscate of Bernoulli parametric form | UNSOURCED | Only Gerono has a listed source. Candidate: Wikipedia "Lemniscate of Bernoulli". Not reachable. |
| <a id="R-07"></a>R-07 | plan/battle-metal-radio-research.md:15 | Browser audio can be resumed by a user gesture | RE-SOURCED | Mozilla/MDN, "Autoplay guide for media and Web Audio APIs", https://developer.mozilla.org/en-US/docs/Web/Media/Guides/Autoplay. It says Web Audio started outside a user-input handler is subject to autoplay rules, and that user interaction can change the policy. |
| <a id="R-08"></a>R-08 | plan/research-source-ledger.md:13 | Half-Life 2 and Portal teach mechanics in zero-threat rooms before mastery | UNSOURCED | The row's only source is the Portal postmortem. Nothing supports the Half-Life 2 half. The GDC Vault/steamstatic PDF was unreachable. |
| <a id="R-09"></a>R-09 | plan/research-source-ledger.md:19 | Atari Star Wars (1983): flight yoke, wireframe display, first-person vector crosshair | UNSOURCED | Partly supported only. MAMEdev `src/mame/atari/starwars.cpp` (https://github.com/mamedev/mame/blob/master/src/mame/atari/starwars.cpp, opened) shows vector-display hardware and a 2-axis analog stick. It does not name a yoke or a crosshair. |
| <a id="R-10"></a>R-10 | plan/research-source-ledger.md:19 | Ikari Warriors: 12-way rotary aim independent of the 8-way movement stick | RE-SOURCED | MAMEdev, `snk.cpp`, https://github.com/mamedev/mame/blob/master/src/mame/snk/snk.cpp: ikari input ports are 8-way joystick plus `IPT_POSITIONAL PORT_POSITIONS(12)`, and the comment says "The rotary joystick is a mechanical 12-way positional switch". This is emulator source, not a manual. |
| <a id="R-11"></a>R-11 | plan/research-source-ledger.md:20 | Phoenix and Gradius bosses use multi-core/layered shielding | UNSOURCED | No reachable source. |
| <a id="R-12"></a>R-12 | plan/research-source-ledger.md:20 | Ikaruga uses polarity toggling; Radiant Silvergun bosses carry dozens of part-score bonuses | UNSOURCED | Wikipedia was unreachable. The Radiant Silvergun "dozens of limb score bonuses" detail looks shaky and needs a check. |
| <a id="R-13"></a>R-13 | plan/research-source-ledger.md:21 | Galaga boss captures a fighter by tractor beam; rescuing it gives a dual fighter | UNSOURCED | Candidates: Wikipedia "Galaga" and the Namco/Nintendo NES Classic manual PDF (ohp.nintendo.co.jp). Both unreachable. |
| <a id="R-14"></a>R-14 | plan/research-source-ledger.md:29 | Background motion of 2–6 px/s stays below conscious saccadic distraction | UNSOURCED | The only source is the sibling `ranitas` doc. No primary psychophysics source is given for the numbers. |
| <a id="R-15"></a>R-15 | plan/research-source-ledger.md:29 | Perlin quintic fade `6t⁵−15t⁴+10t³` with zero first and second derivatives at the ends | UNSOURCED | The only attribution is via ranitas. Candidate: Perlin, "Improving Noise", SIGGRAPH 2002. Not reachable. (The derivative property holds mathematically.) |
| <a id="R-16"></a>R-16 | plan/swarm-research.md:72 | Phones run a Dart MLP about 3–5× slower than desktop | UNSOURCED | The doc's own estimate, and atrapa notes that phones were not measured. Measure it or cite a benchmark. |
| <a id="R-17"></a>R-17 | plan/swarm-research.md:185 | Later studies dispute how general Lévy-flight foraging is | UNSOURCED | Candidate: Edwards et al., Nature 449 (2007), "Revisiting Lévy flight search patterns…". Not opened. |
| <a id="R-18"></a>R-18 | plan/swarm-research.md:197-198 | Fish-school "fountain effect" (split around the predator, rejoin behind it) | UNSOURCED | Pitcher & Parrish are named with no title. The doc itself says "not checked here". |
| <a id="R-19"></a>R-19 | plan/round2-research.md:25 | bpy 5.3 needs Python 3.13; about a 430 MB download | RE-SOURCED | Blender Foundation via PyPI, "bpy 5.3.0" JSON metadata, https://pypi.org/project/bpy/5.3.0/: `requires_python ==3.13.*`, manylinux x86_64 wheel 427,524,100 bytes. |

Totals: 19 found, 3 re-sourced, 16 still unsourced. No contradictions were confirmed. Possible issue not counted: research-source-ledger.md:18 titles Cianciolo's talk "Seamless Transitions from Cutscenes to Gameplay in Mortal Kombat" (gdcvault 1014652). swarm-research.md:114 cites the same speaker as "The Cinematics of…", GDC Europe 2011, with a slides URL. GDC Vault was unreachable, so neither title could be checked.


## Part C

Scope: 13 archived `openspec/changes/archive/2026-11-16-*/design.md` files (`comms-radio-v3` and `sprite-64-grid-overhaul` have no design.md) plus 15 active change design files. Claims sourced through a referenced plan file that carries the source (for example `plan/swarm-research.md`, `plan/gargoyle-army-research.md`, `plan/atmosphere-research.md`, `plan/transition-research.md`, `plan/hint-usability.md`) are not listed.

- archive/2026-11-16-add-ground-forces-homing/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-add-terrain-relief/design.md: 1 checked, 1 unsourced (C-01, re-sourced)
- archive/2026-11-16-balance-five-tour-campaign/design.md: 2 checked (hint research is in plan/hint-usability.md), 1 unsourced (C-02, re-sourced)
- archive/2026-11-16-build-demon-attack-game/design.md: 1 checked, 1 unsourced (C-03, re-sourced)
- archive/2026-11-16-combine-powerups/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-console-runs-final-ending/design.md: 1 checked, 1 unsourced (C-04)
- archive/2026-11-16-deepen-sector-campaign/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-gameplay-round-3/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-ground-forces-rework/design.md: 3 checked (StarCraft and swarm-faction claim is sourced through the gargoyle-ground-army research), 2 unsourced (C-05 re-sourced, C-06)
- archive/2026-11-16-ground-war-v4/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-local-image-ship-asset-pipeline/design.md: 0 checked, 0 unsourced
- archive/2026-11-16-smooth-level-progression/design.md: 1 checked (plan/transition-research.md), 0 unsourced
- archive/2026-11-16-tune-ground-war-front/design.md: 0 checked, 0 unsourced
- demon-intelligence/design.md: 4 checked (Karamouzas, Zanac ALC and Battle Garegga are sourced in plan/swarm-research.md), 1 unsourced (C-07)
- continuous-swarm/design.md: 7 checked (Lévy, Couzin, Hemelrijk, Procaccini, k = 7 topological, Booth and ALC are all sourced in plan/swarm-research.md), 0 unsourced
- cinematic-flow/design.md: 6 checked (Cianciolo, Swink, Storms, Lendino/NES attract, macron.dev and juice are sourced in plan/swarm-research.md), 0 unsourced
- ground-terrain-interaction/design.md: 0 checked, 0 unsourced
- gargoyle-ground-army/design.md: 2 checked (waterspout and swarm factions are sourced in plan/gargoyle-army-research.md), 0 unsourced
- ground-blocks-runtime/design.md: 0 checked, 0 unsourced
- ground-presentation-tuning/design.md: 0 checked, 0 unsourced
- fog-restoration/design.md: 0 checked, 0 unsourced
- ground-easter-eggs/design.md: 0 checked, 0 unsourced
- atmosphere-and-swarms/design.md: 1 checked (grounded in plan/atmosphere-research.md, which has a Sources section), 0 unsourced
- ux-declutter/design.md: 0 checked, 0 unsourced
- battle-metal-radio-rework/design.md: 4 checked (the kumbia-kombat inspection names a commit), 3 unsourced (C-08; C-09 and C-10 re-sourced)
- comms-middle-ground/design.md: 0 checked, 0 unsourced
- add-asset-review-studio/design.md: 1 checked, 1 unsourced (C-11)
- asset-review-progression/design.md: 1 checked, 1 unsourced (C-12, re-sourced)

| ID | File:line | Conclusion | Status | Source or note |
| --- | --- | --- | --- | --- |
| <a id="C-01"></a>C-01 | openspec/changes/archive/2026-11-16-add-terrain-relief/design.md:6 | Park–Miller hashing kept below 2^53 so the Dart VM and the web (JS doubles) agree | RE-SOURCED | MDN, "Number.MAX_SAFE_INTEGER", https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Number/MAX_SAFE_INTEGER, read 2026-11-16 |
| <a id="C-02"></a>C-02 | openspec/changes/archive/2026-11-16-balance-five-tour-campaign/design.md:19 | localStorage holds JSON without sending it with HTTP requests as cookies do | RE-SOURCED | MDN, "Using HTTP cookies" ("Cookies are sent with every request…"; Web Storage recommended), https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/Cookies, read 2026-11-16 |
| <a id="C-03"></a>C-03 | openspec/changes/archive/2026-11-16-build-demon-attack-game/design.md:15 (also :21) | Browser autoplay rules need a user action (Start) before Web Audio sounds | RE-SOURCED | MDN, "Autoplay guide for media and Web Audio APIs", https://developer.mozilla.org/en-US/docs/Web/Media/Guides/Autoplay, read 2026-11-16 |
| <a id="C-04"></a>C-04 | openspec/changes/archive/2026-11-16-console-runs-final-ending/design.md:28 | kumbia-kombat's /console names every option, labels items and separates review links | UNSOURCED | Sibling repo described by file paths only, with no commit or URL. Not fetched, so the project's identity was not sent to an outside service. Fix: add the commit hash, as battle-metal-radio-rework does |
| <a id="C-05"></a>C-05 | openspec/changes/archive/2026-11-16-ground-forces-rework/design.md:53 | Qwen-Image-Edit-2511 can redraw from several reference images (multi-reference) | RE-SOURCED | Qwen, "Qwen/Qwen-Image-Edit-2511" model card (`"image": [image1, image2]`), https://huggingface.co/Qwen/Qwen-Image-Edit-2511, read 2026-11-16 |
| <a id="C-06"></a>C-06 | openspec/changes/archive/2026-11-16-ground-forces-rework/design.md:53 | Wan2.2 VACE draws in-betweens from a reference image plus a control clip | UNSOURCED | Only Wan-AI's "Wan2.1-VACE-14B" card was verified (reference images, pose/depth conditioning: https://huggingface.co/Wan-AI/Wan2.1-VACE-14B). No Wan2.2 VACE page was opened |
| <a id="C-07"></a>C-07 | openspec/changes/demon-intelligence/design.md:11 | 40 × 18k MACs per frame costs 1–4 ms on a phone | UNSOURCED | plan/swarm-research.md:72 calls it an estimate ("3–5× slower than desktop") with no source or measurement. Fix: measure on the operator's phone or cite a benchmark |
| <a id="C-08"></a>C-08 | openspec/changes/battle-metal-radio-rework/design.md:4 | DragonForce's music is defined by pacing, instrumental virtuosity and long crescendos | UNSOURCED | No source in the repo. Wikipedia and music-press pages reset the connection on every try, so nothing could be verified |
| <a id="C-09"></a>C-09 | openspec/changes/battle-metal-radio-rework/design.md:27 | Current browsers can play Opus, so no AAC fallback is required | RE-SOURCED (contradicts in part) | MDN, "Web audio codec guide", https://developer.mozilla.org/en-US/docs/Web/Media/Guides/Formats/Audio_codecs, read 2026-11-16: Safari plays Opus in `<audio>` only in a CAF file. Search results claim Safari 18.4 added Ogg Opus (unread: snippet only); no primary page could be opened. plan/audio-backend.md:11 still ships AAC "for browsers that cannot decode Ogg Opus" |
| <a id="C-10"></a>C-10 | openspec/changes/battle-metal-radio-rework/design.md:29 | Browser-decoded audio is much larger than the Opus files | RE-SOURCED | MDN, "AudioBuffer" (non-interleaved 32-bit float linear PCM), https://developer.mozilla.org/en-US/docs/Web/API/AudioBuffer, read 2026-11-16 |
| <a id="C-11"></a>C-11 | openspec/changes/add-asset-review-studio/design.md:7 | kumbia-kombat's console notes key each note by a stable reference and name the source file | UNSOURCED | Sibling repo with no commit, path or URL. Not fetched, for privacy (see C-04) |
| <a id="C-12"></a>C-12 | openspec/changes/asset-review-progression/design.md:8 | FLUX-schnell runs without CFG and largely ignores negative prompts | RE-SOURCED | Hugging Face, "Flux" (Diffusers docs): schnell "`guidance_scale` needs to be 0"; `negative_prompt` is "ignored if `true_cfg_scale` is not greater than 1", https://huggingface.co/docs/diffusers/main/en/api/pipelines/flux, read 2026-11-16 |

**Totals:** found 12, re-sourced 7, still unsourced 5 (C-04, C-06, C-07, C-08, C-11). One claim contradicted in part: C-09.


## Part D

- docs/styleguide/alien-capital-ships.md: 4 conclusions checked, 4 unsourced
- docs/styleguide/alien-troops.md: 2 conclusions checked, 2 unsourced
- openspec/changes/boss-grandeur/design.md: 0 conclusions needing a source (its research basis is `plan/round2-research.md` §3–4; the rest is the project's own design, geometry, or in-repo measurements that name their tests), 0 unsourced
- openspec/changes/boss-hero-assets/design.md: 3 checked (the macron.dev rules, the "three eyes" fix, bpy 5.3 on Python 3.13), all sourced through `plan/round2-research.md` §1.2 and §2.2 and the in-repo `tools/boss_rig/bpy_smoke.py`, 0 unsourced
- openspec/changes/bonus-levels/design.md: 2 checked, 2 unsourced
- openspec/changes/terrain-shadows/design.md: 0 conclusions needing a source (all own design or measured with named tests), 0 unsourced
- openspec/changes/transition-ascent/design.md: 1 checked, 1 unsourced
- openspec/changes/alien-insignia/design.md: 1 checked, 1 unsourced found (since re-sourced)
- openspec/changes/pwa-install/design.md: 14 checked (13 claims, plus the §1 browser matrix, which is already sourced at :25–26 by MDN BCD and Chrome's "Revisiting Chrome's installability criteria"); 13 unsourced found, 8 of them since re-sourced

Network note: from this forge, Google-hosted pages (developer.chrome.com, web.dev, chromestatus.com, the Chrome docs), PubMed, Crossref, Wikipedia and most publisher sites returned connection resets. groups.google.com, MDN and api.flutter.dev/docs.flutter.dev could be opened. A claim whose only candidate source sat on an unreachable host stays UNSOURCED. Where a search found a likely candidate I could not open, the note names it so it can be checked from another network.

| ID | File:line | Conclusion (short paraphrase, ≤ 20 words) | Status | Source or note |
|---|---|---|---|---|
| <a id="D-01"></a>D-01 | docs/styleguide/alien-capital-ships.md:18–22 | StarCraft, Star Wars and Star Trek capital ships show mass through layered decks, detail dense at the prow, oversized silhouettes | UNSOURCED | No specific ships, images or art books named. Cite the concrete reference images or art books, or present it as the project's own reading |
| <a id="D-02"></a>D-02 | docs/styleguide/alien-capital-ships.md:40–41 | Grown surfaces (scale, sinew, bone, no metal or panel lines) are the fastest read of "alien" at phone size | UNSOURCED | Perception claim with no study or test behind it. Either cite one or reword it as a design choice |
| <a id="D-03"></a>D-03 | docs/styleguide/alien-capital-ships.md:70–71 | Stacked terraces as silhouette edges let the eye read height and distance even in flat light | UNSOURCED | Rests on occlusion as a depth cue. No perception source found that I could open |
| <a id="D-04"></a>D-04 | docs/styleguide/alien-capital-ships.md:74–75 | Swept-back spikes read as danger and speed; spikes aimed at the viewer read as threat | UNSOURCED | Candidate (unread: snippet only; PubMed and MGH hosts reset): Bar & Neta, "Humans prefer curved visual objects", Psychological Science 17(8) 645–648, 2006 (sharp contours convey threat). That paper covers threat only, not "speed" |
| <a id="D-05"></a>D-05 | docs/styleguide/alien-troops.md:46 | At small sizes, status reads by silhouette and colour first, fine detail last | UNSOURCED | Rests on preattentive-feature research. No source found that I could open. The in-repo 40 px downscale check is a measurement, not a source for the general principle |
| <a id="D-06"></a>D-06 | docs/styleguide/alien-troops.md:58 | Human militaries mark rank with chevrons, bars and stars | UNSOURCED | Common knowledge, but the reference page I tried (defense.gov insignia) would not open |
| <a id="D-07"></a>D-07 | openspec/changes/bonus-levels/design.md:48 | Most runs end in the first or second tour | UNSOURCED | A statistic about this game's players with no tool, test or data named. Cite the measurement (calibration or telemetry) or mark it as an assumption |
| <a id="D-08"></a>D-08 | openspec/changes/bonus-levels/design.md:355 | Reading time 0.5 s + 0.27 s per word (≈ 222 wpm) is enough to read a silent card line | UNSOURCED | Candidate (unread: snippet only; every host reset): Brysbaert, "How many words do we read per minute? A review and meta-analysis of reading rate", Journal of Memory and Language 109, 104047, 2019 (≈ 238 wpm silent non-fiction). Verify, then cite |
| <a id="D-09"></a>D-09 | openspec/changes/transition-ascent/design.md:27–28 | Rotating the ground plane about the horizon (near rows faster) reads as the ship climbing, not the picture moving | UNSOURCED | Self-motion from optic flow and motion parallax. No source opened. The doc's own check is the operator's phone playtest (:110) |
| <a id="D-10"></a>D-10 | openspec/changes/alien-insignia/design.md:113 | A colour matrix cannot threshold on luma | RE-SOURCED | [source: Flutter (Google), "ColorFilter.matrix constructor" (dart:ui API docs), https://api.flutter.dev/flutter/dart-ui/ColorFilter/ColorFilter.matrix.html, read 2026-11-16] (one fixed linear transform per pixel, so no conditionals) |
| <a id="D-11"></a>D-11 | openspec/changes/pwa-install/design.md:23 | Android WebView and in-app browser hosts rarely install PWAs | UNSOURCED | "Listed as supported" is covered by BCD (:25). "Hosts rarely install" has no source |
| <a id="D-12"></a>D-12 | openspec/changes/pwa-install/design.md:28–31 | Web Install API: DevTrial from 139, desktop origin trial 143–148, Intent to Ship Sept 2026 for desktop M156, Android later, no WebView | RE-SOURCED | [source: Lia Hiscock (Microsoft) on blink-dev, "Intent to Ship: Web Install API", https://groups.google.com/a/chromium.org/d/msgid/blink-dev/dc40448e-61c3-468f-929c-b17bfa21771fn%40chromium.org, read 2026-11-16] (posted 2026-09-21; LGTM from Rick Byers 2026-09-30) |
| <a id="D-13"></a>D-13 | openspec/changes/pwa-install/design.md:29–30 | Web Install API origin trial "extended through 153" | RE-SOURCED | **Partly contradicted.** The April request asked for 153: [source: Lia Hiscock (Microsoft) on blink-dev, "Intent to Extend Experiment: Web Install API", https://groups.google.com/a/chromium.org/g/blink-dev/c/jsXI0W8R3Dc, read 2026-11-16] (2026-04-03; no approval visible). The later Intent to Ship (D-12) lists both extensions as ending in 150. Reword to "extension to 153 requested; the Intent to Ship lists 150" |
| <a id="D-14"></a>D-14 | openspec/changes/pwa-install/design.md:30 | The `<install>` element has its own origin trial, Chrome 148–153 | RE-SOURCED | [source: Lia Hiscock on blink-dev, "Intent to Ship: HTML install element", https://groups.google.com/a/chromium.org/g/blink-dev/c/nrQTNUDm3QI/m/4OA9Cl2eAgAJ, read 2026-11-16] (desktop origin trial 148–153, ship planned for 156) |
| <a id="D-15"></a>D-15 | openspec/changes/pwa-install/design.md:31–32 | Safari and Firefox have not announced the Web Install API | RE-SOURCED | **Contradicted.** The Intent to Ship (D-12) records WebKit (Safari) as *Opposed* (installation should start in browser UI) and Gecko (Firefox) as *No signal*. Reword to match |
| <a id="D-16"></a>D-16 | openspec/changes/pwa-install/design.md:42–45 | Chromium installability needs HTTPS or localhost, a manifest with name or short_name, 192 and 512 px icons, start_url, display, and prefer_related_applications not true | RE-SOURCED | [source: MDN, "Making PWAs installable", https://developer.mozilla.org/en-US/docs/Web/Progressive_web_apps/Guides/Making_PWAs_installable, read 2026-11-16] (MDN does not list the allowed `display` values; Chrome's own criteria page was unreachable) |
| <a id="D-17"></a>D-17 | openspec/changes/pwa-install/design.md:46–47 | Since Chrome 108 (Android) and 112 (desktop) menu install needs no service worker; the prompt still wants a fetch handler | UNSOURCED | Probably from the Chrome article cited at :26, but developer.chrome.com reset every request, so I could not open it. Once verified, repeat that citation here |
| <a id="D-18"></a>D-18 | openspec/changes/pwa-install/design.md:47–49 | Flutter's default `flutter_service_worker.js` is a deprecated cleanup worker that unregisters itself | RE-SOURCED | [source: David Iglesias Teixeira (Flutter team), "Web: Default Service Worker implementation getting removed.", https://groups.google.com/g/flutter-announce/c/0Vv-j_TyrdI, read 2026-11-16] and [source: Flutter, "Web FAQ" (service worker section), https://docs.flutter.dev/platform-integration/web/faq, read 2026-11-16]. The version "3.47" is not confirmed by either source |
| <a id="D-19"></a>D-19 | openspec/changes/pwa-install/design.md:50–51 | Chromium fires `beforeinstallprompt` only after the user has interacted with the page | UNSOURCED | Chrome's engagement-heuristic page was unreachable. MDN does not support the claim: it says the event "usually happens on page load" and names no engagement condition ([source: MDN, "Window: beforeinstallprompt event", https://developer.mozilla.org/en-US/docs/Web/API/Window/beforeinstallprompt_event, read 2026-11-16]) |
| <a id="D-20"></a>D-20 | openspec/changes/pwa-install/design.md:60–61 | Calling `preventDefault()` on the event stops the browser's own install UI (mini-infobar) | RE-SOURCED | [source: MDN, "Window: beforeinstallprompt event", https://developer.mozilla.org/en-US/docs/Web/API/Window/beforeinstallprompt_event, read 2026-11-16] ("prevents the browser displaying its own install UI on some platforms". MDN does not use the word mini-infobar) |
| <a id="D-21"></a>D-21 | openspec/changes/pwa-install/design.md:68 | A cache-first service worker makes deploys stale | UNSOURCED | Service-worker caching behaviour with no source cited. None opened |
| <a id="D-22"></a>D-22 | openspec/changes/pwa-install/design.md:72–73 | Registering Flutter's worker at the same root scope would replace `/sw.js` | RE-SOURCED | [source: MDN, "ServiceWorkerContainer: register() method", https://developer.mozilla.org/en-US/docs/Web/API/ServiceWorkerContainer/register, read 2026-11-16] (one registration per scope; a second `register()` updates it with the new script URL) |
| <a id="D-23"></a>D-23 | openspec/changes/pwa-install/design.md:105–106 | In an incognito profile Chromium never installs or fires `beforeinstallprompt` | UNSOURCED | CDP's `in-incognito` installability error is an in-repo measurement. "Never fires the event" goes beyond that measurement and has no source |

### Totals
- Conclusions found that need a source: 23
- Re-sourced: 9 (D-10, D-12, D-13, D-14, D-15, D-16, D-18, D-20, D-22; D-13 and D-15 with corrections)
- Still unsourced: 14 (D-01, D-02, D-03, D-04, D-05, D-06, D-07, D-08, D-09, D-11, D-17, D-19, D-21, D-23)
- Contradicted by their source: D-15 (WebKit is Opposed, not silent) and D-13 (the Intent to Ship lists the origin-trial extensions ending in 150, not 153)


## Part CRE: the carrier rendering engine (`carrier-render-engine`, 2026-11-16)
Our own engineering choices in `plan/carrier-render-engine-research.md` and
`openspec/changes/carrier-render-engine/design.md`. No source states them; each is checked by a repo test or sheet
where one is named.

| ID | Where | Claim | Status | Check |
|---|---|---|---|---|
| <a id="CRE-1"></a>CRE-1 | research D4; design §2.1 | One indexed mesh over one composite cannot open a seam, because adjacent triangles share vertices; per-layer warps drift because each layer has its own copy of shared edges | UNSOURCED | `test/carrier_render_engine_test.dart` ("one surface", "rigid") |
| <a id="CRE-2"></a>CRE-2 | research D14 | Grid density for the hull (the research guessed 12 × 10 cells; the runtime keeps carrier-v3's 20-unit grid) | UNSOURCED | vertex counts in `test/carrier_bend_test.dart` |
| <a id="CRE-3"></a>CRE-3 | research D18, D20 | Bend amplitude and timing for a rigid read (small, slow, eased, no wobble) | UNSOURCED | the carrier-v3 limits; `art/contact/carrier-render-engine-bend*.{png,gif}` |
| <a id="CRE-4"></a>CRE-4 | research X11; design §3.5 | Off-screen policy: every piece stays bound to its body and is cut from one composite of the whole hull | UNSOURCED | "Off-screen parts" scenario; `art/contact/carrier-render-engine-collapse*.{png,gif}` |
| <a id="CRE-5"></a>CRE-5 | research X12; design §3.1–§3.4 | Collapse tiers and numbers (sections, then chunks; the timeline, kicks, spins, gravity, depth scale) | UNSOURCED | `test/carrier_render_engine_test.dart` (hierarchy, continuity, cohesion) |
| <a id="CRE-6"></a>CRE-6 | research F5; design §4 | Shield wear mapping: fixed footprint, width and alpha by the shield, growing gaps, local crackle | UNSOURCED | `test/carrier_render_engine_test.dart` (wear, dropout, offset); `art/contact/carrier-render-engine-field.png` |
| <a id="CRE-7"></a>CRE-7 | research P3; design §2.2 | Texture memory arithmetic (RGBA8 at 4 bytes per pixel) and the 2 px/unit, ≤ 2,048 px cap | UNSOURCED | `compositeBytes` printed by the review test |

## Part W: dynamic-weather (added 2026-11-16)

| ID | File:line | Conclusion | Status | Source or note |
|---|---|---|---|---|
| <a id="W-01"></a>W-01 | plan/dynamic-weather-research.md, conclusion 3 | Rain drawn under the play (and its dimming) keeps bullets and creatures readable | UNSOURCED | No read source measures rain density against gameplay readability. PC Gamer, 80.lv and Tatarchuk 2006 were unreachable (unread: snippet only). Checked instead on `art/contact/dynamic-weather-tiers.png` |

## Part V: voice-stack (added 2026-11-16)

| ID | File:line | Conclusion | Status | Source or note |
|---|---|---|---|---|
| <a id="V-01"></a>V-01 | plan/voice-stack-research.md §4, finding 2 | Rendering a short non-verbal inside a carrier phrase or a multi-cue reel, then cutting it, avoids Dia's unnatural short clips | UNSOURCED | A working assumption from Dia's own note that clips under about 5 s sound unnatural; to be tested in the voice-stack pilot (task 6.1) |
| <a id="V-02"></a>V-02 | plan/voice-stack-research.md §5; openspec/changes/voice-stack/design.md §5 | Integrated loudness is gated over 400 ms blocks, so a very short stinger has few or no complete blocks | UNSOURCED | ITU-R BS.1770 (itu.int) and EBU Tech 3341 (tech.ebu.ch) reset the connection. The 400 ms momentary meter is sourced from libebur128 |
| <a id="V-03"></a>V-03 | plan/voice-stack-research.md §5 | Game loudness targets of about −18 LUFS / −1 dBTP for mobile and −24 LUFS for console | UNSOURCED | Audiokinetic and GANG IESD pages seen as search snippets only (audiokinetic.com, audiogang.org, aes.org blocked) |
| <a id="V-04"></a>V-04 | plan/audio-voices-research.md §2.2 | The host's RTX A5000 is an Ampere card, so Fish S2-Pro's FP8 path (Ada or Blackwell only) cannot run on it | UNSOURCED | The card model is from the tillandsias host notes (`studio.status`, `plan/battle-metal-radio-production.md`); its architecture was not read from a fetched page. Check with `gpu.status` at admission |
| <a id="V-05"></a>V-05 | plan/audio-voices-research.md §3, finding 1 | Rendering each beat of a line as its own VoxCPM2 call from the same identity clip and splicing at a pause keeps the voice continuous | UNSOURCED | A design assumption; VoxCPM2's docs describe one style per call. Tested in the voice-direction pilot (design §7) |
| <a id="V-06"></a>V-06 | plan/audio-voices-research.md §4 | Short overlaps between turns are part of radio banter | UNSOURCED | A craft assumption; no source read. The pilot's listening criteria judge overlaps directly |
| <a id="V-07"></a>V-07 | plan/audio-voices-research.md §5.3 | A human effort sound processed by the brood FX chain can pass as the dog's growl, the cat's hiss or the gull's squawk in the ending | UNSOURCED | A design bet. No engine read documents animal sounds; tested in the pilot (brood vocalisations B8–B10) |

## Part CH: the carrier hatch cascade and component break-up (`carrier-hatches`, 2026-11-16)
Our own engineering choices in `plan/carrier-hatches-research.md` and `openspec/changes/carrier-hatches/design.md`.
No source states them; each is checked by the test or sheet named once the change is implemented.

| ID | Where | Claim | Status | Check |
|---|---|---|---|---|
| <a id="CH-1"></a>CH-1 | design §A2–§A3 | The three-chapter structure (hatches, transformation, core); tier counts 2/2/3/3/4 and positions; field radius 18 and hull radius 12; the HP pool k = 0.85 split 60/40 | UNSOURCED | `test/carrier_hatches_test.dart`; calibration (§A11); `art/contact/carrier-hatches-cascade.png` |
| <a id="CH-2"></a>CH-2 | design §A4 | The transformation as a 3.5 s breather (no hitbox, no fire, timers held); the slow zoom-in at 0.04/s; the halved bend in the core chapter | UNSOURCED | `art/contact/carrier-hatches-transform.{png,gif}` |
| <a id="CH-3"></a>CH-3 | design §A5, §A7, §A11 | The core window 24·door from 0.4 open, the glide factors 0.25/0.4, the 24/16 hatch radii, the per-difficulty pools, core shares and fan shares, the lead pip on Easy and Normal; the hint trigger rules and cooldowns | UNSOURCED | `test/boss_fairness_test.dart`; hint tests |
| <a id="CH-4"></a>CH-4 | design §A6, §A11 | Arrival invariance (lead `transit − 0.55`, transit line y + 40, core-door hold ≤ one period); the easing targets per difficulty, the naive pilot, and the order of the levers | UNSOURCED | `test/boss_endurance_test.dart`, `test/boss_fairness_test.dart`; `plan/calibration-current.md` |
| <a id="CH-5"></a>CH-5 | design §B3 | Transition composites: the before-texture stays resident for +4–7 MB during a transition; at most 15 composes per fight | UNSOURCED | `compositeBytes` and the `composites` counter in the review test |
| <a id="CH-6"></a>CH-6 | design §B4 | The release schedule: at most a quarter of a transition's components (≥ 2) per 0.25 s, ≥ 1.2 s per transition, outer first, 35 % at the armour shed, shield thresholds for the shed, impact-triggered early releases | UNSOURCED | `test/carrier_breakup_test.dart` (rate rule); `art/contact/carrier-hatches-breakup.{png,gif}` |
| <a id="CH-7"></a>CH-7 | design §B9 | The component-id page and manifest add ≤ 1.5 MB per hull | UNSOURCED | `rigsheet budget` after the component pass |
| <a id="CH-8"></a>CH-8 | design §B5 | Body constants per size class (kick, spin, gravity, life, shrink 0.45, the root tear of 8–20° over 0.15–0.35 s, fragments at 0.25–0.7 s) | UNSOURCED | `test/carrier_breakup_test.dart` (continuity, bounds); the break-up sheet |
| <a id="CH-9"></a>CH-9 | design §A12 | The monospace glyph advance of about 0.6 em, the 245-px phone text column and the 28-character one-line limit at 14.5 px | UNSOURCED | `test/comms_line_length_test.dart` and its widget layout check |

## Part E: the end-game cinematic (`endgame-cinematic`, added 2026-11-16)

`plan/endgame-cinematic-research.md` marks these 33 claims `[UNSOURCED: plan/provenance-audit.md#<id>]`. Ids
`endgame-coats` to `endgame-flutterweb` are Part A (craft); the rest are Part B (pipeline). Most hosts that would
source Part A were blocked by the forge proxy on 2026-11-16 (Wikipedia, ted.com, npr.org, pixar.com, khanacademy.org,
the animation trade sites), as were blender.org, gnu.org, webkit.org and copyright.gov for Part B. Nothing was routed
around the proxy. Five Stack Exchange answers were read through the site's public API, not as pages; claims resting
only on them are counted here as unsourced. The rules the change draws from these claims are its own design
decisions and do not depend on the attributions.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="endgame-coats"></a>endgame-coats | The 22 rules are Emma Coats's personal 2011 tweets, not an official Pixar document | snippets only |
| <a id="endgame-spine"></a>endgame-spine | Kenn Adams created the story spine in 1991 for improv; Pixar adopted it later | snippet only |
| <a id="endgame-stanton"></a>endgame-stanton | Stanton's "2+2": give the audience the parts, not the sum | from memory; snippet did not show it |
| <a id="endgame-illusion"></a>endgame-illusion | The twelve principles originate in Thomas and Johnston, "The Illusion of Life" (1981) | snippet only; definitions themselves are read |
| <a id="endgame-dream"></a>endgame-dream | Why "all a dream" feels cheap, and when it works | api-read and snippet only |
| <a id="endgame-twist"></a>endgame-twist | A twist must improve the story and its truth must be present from the start | api-read only |
| <a id="endgame-plants"></a>endgame-plants | Rewatch bonus; techniques for hiding a plant in plain sight | api-read only |
| <a id="endgame-precedents"></a>endgame-precedents | The LEGO Movie, Toy Story 3 opening, Costume Quest, Stick of Truth as described | memory and snippets |
| <a id="endgame-spoiler"></a>endgame-spoiler | Leavitt and Christenfeld (2011): knowing the ending did not reduce enjoyment | snippet only |
| <a id="endgame-density"></a>endgame-density | Any number for plant density (R-A4.3 is a design choice) | no source found |
| <a id="endgame-asl"></a>endgame-asl | Average shot length figures; the 3.5 s average in R-A5.1 is a design choice | snippet only |
| <a id="endgame-eyetrace"></a>endgame-eyetrace | Murch's rule of six and eye-trace (R-A5.6's one-sixth figure is a design choice) | snippet only |
| <a id="endgame-table"></a>endgame-table | Blocking a table scene with seated children and passing adults (R-A5.4, 5.5, 5.8) | inference, no source |
| <a id="endgame-tiltshift"></a>endgame-tiltshift | Shallow focus front and back reads as miniature | api-read only |
| <a id="endgame-transitions"></a>endgame-transitions | Rack focus, dolly-out and crane-up reveals, whip pan, pull-back-to-reveal gag | no source read |
| <a id="endgame-worldizing"></a>endgame-worldizing | Murch's worldizing; the sound-bridge practice in R-A9.1 to R-A9.3 beyond the J/L definitions | snippet only |
| <a id="endgame-flutterweb"></a>endgame-flutterweb | How Flutter web maps the browser's `prefers-reduced-motion` to `disableAnimations` | not stated on the page read |
| <a id="endgame-quality-judgement"></a>endgame-quality-judgement | No local route reaches feature-film character animation; the list of consistency problems of generated video | our judgement, backed in part by repo evidence cited in place |
| <a id="endgame-mpfb-features"></a>endgame-mpfb-features | MPFB2 offers rigs, face shapes, clothes and child phenotypes | its documentation site is blocked; the README does not list features |
| <a id="endgame-hbm-cc0"></a>endgame-hbm-cc0 | Human Base Meshes is CC0, 49 MB, v1.4.1, with stylised meshes | search snippet only; blender.org blocked |
| <a id="endgame-rigify"></a>endgame-rigify | Rigify is bundled with Blender and generates a control rig from a meta-rig | docs.blender.org blocked |
| <a id="endgame-blender-output"></a>endgame-blender-output | Blender's licence does not cover renders made with it | blender.org blocked |
| <a id="endgame-gpl-output"></a>endgame-gpl-output | A GPL tool's licence (Blender, x264, ffmpeg) does not reach its output | gnu.org blocked |
| <a id="endgame-ai-copyright"></a>endgame-ai-copyright | How far generated images are protected by copyright | copyright.gov blocked; a legal question |
| <a id="endgame-ltx-terms"></a>endgame-ltx-terms | The commercial terms of the LTX-Video and LTX-2 licences | only the cards were read |
| <a id="endgame-svd-terms"></a>endgame-svd-terms | The commercial terms of the Stability community licence | stability.ai not fetched (blocked in `plan/voice-stack-research.md`) |
| <a id="endgame-layered-comfy"></a>endgame-layered-comfy | Qwen-Image-Layered runs with core ComfyUI nodes | inferred from the Comfy-Org repack; docs.comfy.org blocked |
| <a id="endgame-ios-gesture"></a>endgame-ios-gesture | iOS needs `playsinline` and a user gesture for video with sound | webkit.org blocked |
| <a id="endgame-lipsync"></a>endgame-lipsync | Envelope-timed mouth poses are good enough at this shot size | untested |
| <a id="endgame-vace-720"></a>endgame-vace-720 | Time and VRAM of a full-frame 81-frame or 720p Fun VACE clip on the A5000 | never run here |
| <a id="endgame-cycles-cpu"></a>endgame-cycles-cpu | The layout's CPU cost is minutes | extrapolated from one 384² measurement |
| <a id="endgame-webp-size"></a>endgame-webp-size | WebP sizes per plate and the 7 MB total | estimates until the first pack |
| <a id="endgame-video-bitrate"></a>endgame-video-bitrate | 2.5 and 5 Mbit/s as adequate bitrates for 720p and 1080p | assumption |

## Part S: the adaptive soundtrack (`adaptive-soundtrack`, added 2026-11-17)

`plan/soundtrack-research.md` marks these claims. On 2026-11-17 fmod.com, audiokinetic.com, web.dev, arxiv.org,
rfc-editor.org and ffmpeg.org reset the connection from the forge; nothing was routed around the proxy. The
design's decisions do not rest on them: the transition model is sourced from Godot's class references, and the
gapless and scheduling claims are checked by measurement (pilot, task 1.8) or by the repo's own code.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="soundtrack-wwise"></a>soundtrack-wwise | Wwise music switch containers: exit at cue, bar or beat; destination sync; transition segments; stingers | audiokinetic.com reset; community Q&A seen as snippets only |
| <a id="soundtrack-vcsl-ukulele"></a>soundtrack-vcsl-ukulele | Whether a CC0 library in #1103 (VCSL, Karoryfer) includes a ukulele | not checked; #1103's library list not read |
| <a id="soundtrack-webm-opus-ios"></a>soundtrack-webm-opus-ios | WebM Opus decodes through `decodeAudioData` on iOS from Safari 17.4 | WebKit Bugzilla seen as a snippet only |
| <a id="soundtrack-opus-gapless"></a>soundtrack-opus-gapless | Ogg Opus pre-skip and end trimming make decoding sample-exact (RFC 7845) | rfc-editor.org reset; measured with ffmpeg instead |
| <a id="soundtrack-two-clocks"></a>soundtrack-two-clocks | The "two clocks" lookahead scheduling pattern (web.dev) | web.dev reset; the repo's scheduler already uses it |

## Part M: the MIDI-first revision of the soundtrack (`adaptive-soundtrack` design §11, added 2026-11-17)

`plan/midi-first-research.md` marks these claims. On 2026-11-17 arxiv.org, mdpi.com, merl.com, the QMUL page,
karoryfer.com, caniuse.com, schristiancollins.com and the ISMIR program pages reset the connection or returned
404 from the forge. Nothing was routed around the proxy. The design's decisions do not rest on these claims: the
transcription plan avoids the weak classes by rule, and the phone numbers are to be measured (task 8.4).

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="midi-sep-artifacts"></a>midi-sep-artifacts | Drum-stem separation before ADT is about equal or slightly better; separation artifacts limit transcription | QMUL and MERL papers seen as snippets only |
| <a id="midi-metal-transcription"></a>midi-metal-transcription | How well transcription works on distorted metal guitar, blast beats and cymbal wash | no benchmark found; extrapolated from general benchmarks |
| <a id="midi-lakh-licence"></a>midi-lakh-licence | Lakh MIDI files were scraped and their authors cannot be traced, so the collection licence does not clear each song | the Lakh page reset twice; snippet only |
| <a id="midi-qwen-composer"></a>midi-qwen-composer | How reliably qwen2.5 3b–14b writes bar-correct note lists | no source measures Qwen; to be measured (task 8.9) |
| <a id="midi-phone-polyphony"></a>midi-phone-polyphony | Voice counts, CPU and latency of WebAudio samplers on phones | no measured numbers found; to be measured (task 8.4) |
| <a id="midi-cab-ir"></a>midi-cab-ir | No CC0 guitar-cabinet impulse response pack exists | one CC-BY-SA pack seen as a snippet; absence is not provable |
| <a id="midi-meatbass-licence"></a>midi-meatbass-licence | Karoryfer Meatbass is a GPL-3 double bass, not CC0 | KVR news seen as a snippet; karoryfer.com reset |

## Part PP: phone performance (`phone-performance`, added 2026-11-17)

`plan/phone-performance-research.md` marks these claims. On 2026-11-17 developer.chrome.com, developer.apple.com,
developer.android.com, web.dev, en.wikipedia.org, gafferongames.com, blurbusters.com, docs.unity3d.com,
dev.epicgames.com, docs.flame-engine.org, caniuse.com and bugs.webkit.org reset the connection from the forge. Nothing
was routed around the proxy. The design rests on the read WebKit source and Flutter docs and on the repo's own
measurements (`plan/phone-performance-ledger.md`); these claims only motivate it.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="pp-chrome-panel"></a>pp-chrome-panel | How the Chrome DevTools Performance panel shows frames and CPU throttling | developer.chrome.com reset |
| <a id="pp-thermal"></a>pp-thermal | Sustained GPU and CPU load raises the phone's thermal state and the OS then throttles clocks | Apple and Android docs reset |
| <a id="pp-pacing"></a>pp-pacing | An even frame cadence looks smoother than a higher, uneven one; adaptive quality in engines (Swappy, Unity Adaptive Performance, Unreal dynamic resolution) | the four hosts reset |
| <a id="pp-wagon-wheel"></a>pp-wagon-wheel | The wagon-wheel effect: a row of identical objects seems to stall or reverse when the per-frame move nears their spacing; motion trails and smears hide it | Wikipedia and Blur Busters reset; Fiedler's "Fix Your Timestep!" reset |
| <a id="pp-flame"></a>pp-flame | Flame's own guidance on component counts and rendering cost | docs.flame-engine.org reset |
| <a id="pp-wasm-size"></a>pp-wasm-size | How a `--wasm` build's size compares with the JS build | no read page gives numbers; to be measured (task 8.3) |
| <a id="pp-safari-timestamps"></a>pp-safari-timestamps | Safari's rAF timestamps are rounded or jittered enough to step a fixed 1/60 s loop 0 then 2 times | no read source; to be checked on an iPhone (task 9.2) |
| <a id="pp-maskfilter"></a>pp-maskfilter | What a `MaskFilter.blur` paint costs per draw | its API page was not read |
| <a id="pp-ios-formats"></a>pp-ios-formats | The iOS Safari versions that decode WebP and AVIF | caniuse.com and Apple release notes reset; MDN gives desktop Safari only |
| <a id="pp-font-subset"></a>pp-font-subset | Subsetting text fonts (beyond icon tree shaking) in a Flutter web build | no read page covers it |

## Part HE: hatch emergence (`hatch-emergence`, added 2026-11-17)
Our own engineering choices in `openspec/changes/hatch-emergence/design.md`. The animation principles they apply are
sourced there (Microsoft Learn and UCBUGG, read 2026-11-17); the numbers are ours.

| ID | Where | Claim | Status | Check |
|---|---|---|---|---|
| <a id="HE-1"></a>HE-1 | design §1–§5 | The beat lengths (grip 0.5 s inside the telegraph, peek 0.34 s, crouch 0.16 s, leap 0.12 s, unfurl and flare 0.16 s), the hop heights 9/12/6, the blend 0.24–0.56 s; the field ring 1.2–7 units; the vent and burst timings; the tier budgets (3/1/0 lurkers), the atlas and draw-call ceilings; the tone grade 1.35/0.03/1.15 | UNSOURCED | `test/hatch_emergence_test.dart`; `art/contact/hatch-emergence-*.png`, `-fight.gif` |

## Part FR: the player's fire rate and anti-strobe tuning (`fire-rate-tune`, added 2026-11-17)

`openspec/changes/fire-rate-tune/design.md` marks these claims. On 2026-11-17 en.wikipedia.org, michaelbach.de,
people.csail.mit.edu, medium.com, gafferongames.com, blurbusters.com, pmc.ncbi.nlm.nih.gov and frontiersin.org reset
the connection from the forge. Nothing was routed around the proxy. MDN, docs.flutter.dev and the Flame source on
GitHub were read and are cited in the design. The design's numbers rest on its own maths (`tools/strobe/strobe.lua`),
not on these claims.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="fr-temporal-sensitivity"></a>fr-temporal-sensitivity | A periodic hitch between about 2 and 15 Hz is the most visible; at 30 Hz it fuses | Frontiers 2023 and van den Berg 2011 seen as snippets only (peak 5–20 Hz by luminance) |
| <a id="fr-phantom-array"></a>fr-phantom-array | A small bright object that jumps more than its own length per frame is seen as separate copies | no page opened; Blur Busters and Wikipedia reset |
| <a id="fr-nearest-neighbour"></a>fr-nearest-neighbour | Apparent motion matches each element to its nearest neighbour in the next frame (the wagon-wheel mechanism) | M. Bach's demonstration and Wikipedia, "Stroboscopic effect", seen as snippets only |
| <a id="fr-dt-snap"></a>fr-dt-snap | Snapping the measured frame time to vsync multiples removes 0-then-2 update stutter | T. Glaiel's article seen as a snippet only |

## Part MB: mix balance (`mix-balance`, added 2026-11-17)

`openspec/changes/mix-balance/design.md` marks these claims. On 2026-11-17 audiokinetic.com, gamedeveloper.com,
courses.ecuad.ca and wiki.eecs.yorku.ca reset the connection from the forge (WebFetch and curl). Nothing was routed
around the proxy. The levels themselves rest on the repo's own measurement (`tools/mix_meter`); these claims only set
the target. Search snippets seen, not read: Audiokinetic, "Loudness Processing Best Practice, Chapter 3",
https://audiokinetic.com/zh/loudness-processing-best-practice-chapter-3-scalable-loudness-processing-for-games,
unread: snippet only (console RMS references, dialogue -12 dB, music -16 dB); Emily Carr University, "Audio asset file
guidelines", https://courses.ecuad.ca/mod/page/view.php?id=358042, unread: snippet only (music 3–9 dB under dialogue).

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="mb-dialogue-gap"></a>mb-dialogue-gap | A game's music bed commonly sits about 8–10 LU under dialogue (no longer used: mix-balance design §5 sets 2–4 LU by operator ruling) | the task's figure; the pages that discuss it reset, snippets disagree (3–12 dB) |
| <a id="mb-duck-depth"></a>mb-duck-depth | A few dB of music duck under a line, with tens of ms attack and a few hundred ms release, is usual | Godot gives only the 250 ms default release; Wwise and FMOD docs reset |

## Part DC: demon choir (`demon-choir`, added 2026-11-18)

`plan/demon-choir-research.md` §7 marks these claims. On 2026-11-18 Wikipedia, arXiv, zenodo.org and the ISMIR archives
reset the connection from the forge; only GitHub and Hugging Face answered. The synth's numbers are our judgement and
are measured on its output (`plan/render-runs/demon-choir.md`); these claims only motivate them.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="dc-rosenberg-pulse"></a>dc-rosenberg-pulse | The Rosenberg glottal pulse (raised-cosine opening, cosine closing) is a usable voice source | Rosenberg (1971) and Fant, Liljencrants & Lin (1985) not reachable; only an unlicensed LF implementation's README was read |
| <a id="dc-growl-period-doubling"></a>dc-growl-period-doubling | Metal growl and kargyraa add energy at f0/2 (period doubling of the false folds), which alternating glottal periods imitate | no phonation study reachable; the scream-detection paper read describes the classes, not the mechanism |
| <a id="dc-choir-scatter"></a>dc-choir-scatter | A choir's sound comes from small pitch scatter, independent vibrato and onset spread among its singers (Ternström) | Ternström's papers not reachable; the SATB F0 dataset that could measure it was found but not fetched |

## Part BT: the sampled bass's metal chain (`adaptive-soundtrack` design §12.12, added 2026-11-18)

`plan/bass-tone-research.md` §2 and §3 mark these claims. On 2026-11-18 soundonsound.com, nailthemix.com, urm.academy,
darkglass.com, tech21nyc.com, wikipedia.org, rane.com, talkbass.com, gearspace.com, coda-effects.com and the manual
hosts reset the connection from the forge. Only the W3C, MDN and GitHub pages answered, and they are cited as read.
Nothing was routed around the proxy. The chain's numbers are our judgement, measured on its output
(`tools/mix_meter/bass_tone.mjs`, `plan/render-runs/sample-bank.md` §9). These claims only motivate them. The
snippets seen are cited inline in the research doc as unread.

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="bt-split-chain"></a>bt-split-chain | Metal producers split a DI bass into a clean low path and a distorted mid/high path, the latter high-passed near the split | Sound On Sound and Nail The Mix pages reset; snippets only |
| <a id="bt-crossover"></a>bt-crossover | The split sits between about 80 and 300 Hz, set by the part (about 200 Hz for the distorted copy's high-pass) | TalkBass, Gearspace, URM reset; snippets disagree (80-500 Hz) |
| <a id="bt-blend"></a>bt-blend | Distortion is blended with the clean DI (a send, or a pedal's Blend control) | Sound On Sound and Tech 21 pages reset |
| <a id="bt-b7k-bands"></a>bt-b7k-bands | The Darkglass B7K voices its bands at 100 Hz, 1 kHz, 3 kHz and 5 kHz | darkglass.com and the manual host reset |
| <a id="bt-muff-scoop"></a>bt-muff-scoop | A Big Muff's tone stack scoops about 1 kHz; bass versions add a dry blend so the lows survive | Coda Effects and guitar.com reset |
| <a id="bt-comp"></a>bt-comp | Bass compression starts near 4:1, with an attack that keeps the pick and a 100-300 ms release | Nail The Mix and iZotope reset |
| <a id="bt-guitar-slot"></a>bt-guitar-slot | Against distorted guitars the bass carries below about 100 Hz, its grit at 0.7-2 kHz backs them, guitar definition sits at 1.5-2.5 kHz, and a distorted bass is low-passed at 5-8 kHz | Nail The Mix and Violet Recording reset |
| <a id="bt-lr4-sum"></a>bt-lr4-sum | A Linkwitz-Riley 4th-order crossover (two Butterworth sections per side) sums to an all-pass with a flat magnitude | Wikipedia and Rane reset; measured flat in our renderer (`test-worker/bass-tone.test.mjs`) |

## Part BA: the boss ascent (`boss-ascent`, added 2026-11-30)
Our own engineering choices in `plan/boss-ascent-research.md` and `openspec/changes/boss-ascent/design.md`. The forge
proxy reset every reference site tried for multi-form bosses and rising cameras (Wikipedia, StrategyWiki, the Cuphead
wikis, TV Tropes, Game Developer, parallelrealities.co.uk); nothing was routed around it. Each claim is checked by the
test or sheet named once the change is implemented.

| ID | Where | Claim | Status | Check |
|---|---|---|---|---|
| <a id="BA-1"></a>BA-1 | research §6.1, design §2 | The ascent ladder: stage altitudes 2.4 / 3.4 / 4.6 / 6.0, ground scale `s = (A₀/A)^0.8` about the nadir (180, 340), deck coverage 0.45–0.9, sky grade 0.3–0.9 | UNSOURCED | `test/boss_ascent_test.dart`; `art/contact/boss-ascent-*.png` |
| <a id="BA-2"></a>BA-2 | research §5.2, design §3 | The growth swap (the next larger hull of the same set, covered by the shed burst, a flash and a 0.6 s crossfade) reads as a transformation | UNSOURCED | operator review of the prototype clip |
| <a id="BA-3"></a>BA-3 | research §5.4, §8, design §5 | Per-form breathers of about 2.5 s; two hulls resident (≈ 30 MB) during a swap is acceptable on phones with preloading | UNSOURCED | `test/boss_endurance_test.dart` re-baseline; the phone-performance governor's tier log |

## Part SP: studio production of the sampled score (`studio-production`, added 2026-12-01)

`plan/studio-production-research.md` marks these claims. On 2026-12-01 the forge proxy reset every audio-production,
press and reference site tried with `curl` (soundonsound.com, nailthemix.com, wikipedia.org, izotope.com,
audiokinetic.com, itu.int, tech.ebu.ch, aes.org, openair.hosted.york.ac.uk, freesound.org, library.oapen.org,
kerrang.com, loudersound.com, mcdermottlab.mit.edu and others). Nothing was routed around the proxy. The claims set the
direction of each change only; the amounts come from the repo's own measurements. (Operator, 2026-12-01: no listening
rounds; the preset is gated by `tools/mix_meter/production.mjs check` against `art/music/bank/production-targets.json`.)
The snippets seen are cited, as unread, beside each claim in the research doc and the targets file. Numbers relayed
from a host search by the doris-windows session on 2026-12-01 are cited as
`unread: snippet only (host search via doris-windows, 2026-12-01)`; the one page that session read in full is the
Sound On Sound Black Symphony article (below).

| Id | Claim | Why unsourced |
|---|---|---|
| <a id="sp-double-track"></a>sp-double-track | Rhythm guitars are recorded twice and panned to opposite sides; a copied take adds no width; guitars are high-passed at about 80-120 Hz and their top fizz rolled off | Joey Sturgis Tones, Nail The Mix and Sound On Sound reset; snippets only. One Stack Exchange answer was read and says only that pan width is taste |
| <a id="sp-drum-bus"></a>sp-drum-bus | A produced kit is equalised and panned per piece, compressed in parallel under the dry kit, and given compressed room microphones | Nail The Mix, Reverb and MusicRadar reset; snippets only. The definition of parallel compression was read on Stack Exchange |
| <a id="sp-two-spaces"></a>sp-two-spaces | A band heard as "live" shares one short room, with the orchestra and choir in a longer hall behind it; pre-delay keeps the dry sound in front | the researcher's judgement; no page read or seen |
| <a id="sp-bus-glue"></a>sp-bus-glue | A mix bus compressor a few dB deep with a slow attack makes tracks move together | the researcher's knowledge; no page read or seen |
| <a id="sp-game-loudness"></a>sp-game-loudness | Game loudness guidance is about -24 LUFS for consoles and -18 LUFS for portable devices, each ±2 LU | audiokinetic.com and itu.int reset; snippets only. Not used to set any level here |
| <a id="sp-clarity"></a>sp-clarity | Mynett: clarity is a condition of heaviness in metal production | routledge.com and the open-access host reset; snippet only |
| <a id="sp-machine-gun"></a>sp-machine-gun | Identical samples at even spacing are heard as a drum machine; round robins and timing variation remove it | the researcher's knowledge; no page read or seen |
| <a id="sp-signatures"></a>sp-signatures | The production signatures of research §4.2 (the 1980s band-in-a-room sound, the modern tight sound, doom, symphonic and blackened) and the choice of reference records in §4.1 | kerrang.com, ultimatemetal.com, nailthemix.com and wikipedia.org reset; snippets on Birch, Bogren and Sneap only; the records are the researcher's proposal for the operator to confirm |
| <a id="sp-targets"></a>sp-targets | The target ranges of research §5.3 (crest, correlation, band shares, role balance) | the researcher's judgement from the measured gaps; to be replaced by measurements of the confirmed references (task 0.2) |
| <a id="sp-openair"></a>sp-openair | OpenAIR's impulse responses carry per-item Creative Commons licences | openair.hosted.york.ac.uk reset; not read. doris-windows reports per-entry CC BY 4.0 and no CC0 (snippet, 2026-12-01); none is used: the room and hall are generated |
| <a id="sp-album-preset"></a>sp-album-preset | The album preset's starting numbers: rhythm guitar HPF 80-150 Hz and LPF 8-12 kHz, boxiness near 400 Hz; kick click 4-12 kHz; snare body 150-250 Hz and highs 4-8 kHz; parallel drum compression 8:1 to ∞:1 with fast attack (Reverb.com: 2-4 ms, 150 ms release, 10:1) and 10-20 dB of reduction; bus glue 2:1, 30 ms attack, 2-4 dB (SSL) or 4:1, 10 ms, 300 ms (Andrew Wade); little compression on high-gain rhythm guitars and SSL-style drum bus compression (Bogren) | Nail The Mix (guitar-mixing-faqs, eq-cheat-sheet, parallel-compression, andrew-wade-master-bus-compression, jens-bogren), Sound On Sound and Reverb.com: snippets only via doris-windows' host search. They set the starting point; `production.json`'s values are the ones the gate passed |
| <a id="sp-dr-scores"></a>sp-dr-scores | Modern power-metal CD masters sit around DR4-6 (Sabaton, Primo Victoria Re-Armed DR4, The Art of War DR6) | dr.loudness-war.info, snippet only via doris-windows. Used only as the dense end of the crest range (8-13 dB); the score's loudness stays mix-balance's |
| <a id="sp-reverb-numbers"></a>sp-reverb-numbers | Concert-hall pre-delay about 20 ms and decay about 2 s; generic halls 25-45 ms and 1.4-2.0 s | Lynda.com and nailthemix.com/reverb-meaning, snippets only via doris-windows. The hall keeps its 1.7 s; its pre-delay is 22 ms. Within Temptation's Black Symphony (Sound On Sound, "Within Temptation: Producing Black Symphony", https://www.soundonsound.com/people/within-temptation-producing-black-symphony, read via the doris-windows host, 2026-12-01; not fetched by this forge) used time-aligned ambient microphones and a master with "long attack times, low ratios" |
| <a id="sp-inspirations"></a>sp-inspirations | The per-song variants' mapping of the inspiration bands (operator, 2026-12-01: DragonForce, Sabaton, Sonata Arctica, Within Temptation, Disturbed) onto the score's songs, and what each band's sound implies (Disturbed's punchy kick and snare for Krybor; Sabaton's choir and keyboard wall for Ember Moon and the carrier; Within Temptation's orchestra and choir in a big hall for the carrier, the overture and the coda) | the researcher's judgement from the style guide's genres per sector; band credits and chains came as snippets via doris-windows; no band's settings were read |
