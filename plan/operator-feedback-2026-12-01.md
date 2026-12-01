# Operator feedback, 2026-12-01

## F1. Portrait radio toasts cover the sentinels' dives
"In portrait mode the Radio Chatter toasts do cover the top of the gameplay area including the Sentinel's dive
attacks, since the toasts are only temporary in portrait mode, please move them to the absolute top, over the score
and live's board, so they don't obstruct gameplay, it's instead ok to obstruct the game score and lives left for a
moment."

- Change: `openspec/changes/portrait-comms-top/` (the compact dock and heart notice drawn over the HUD band; the
  briefing card keeps its dock in the arena). Status: implemented, tests green; phone playtest open (task 1.4).

## F2. The `?bank=1` score lacks studio production
"The raw sounds from high res assets ... sound like the real instruments, but they do lack the production of a studio
and postprocessing. We need a Studio Producer agent ... to investigate the postprocessing studio effects needed to
make the high res assets sound properly like a real rock band playing live music ... How do we steer this studio
post-processing of our assets for their mixing?"

- Operator decisions (same day): DragonForce plus Sabaton, Sonata Arctica, Within Temptation and Disturbed as inspiration; rung 5 "album" as the default, lighter on phones; no A/B tuning rounds (known presets gated by measurement); downloads approved. Implemented: `studio-production` (album default, 58/58 meter figures pass). Credits: one "Inspired by" card per band with its sources (`credits-inspirations`).
- Research: a Studio Producer research agent (Fable) on `work/studio-production-research`: diagnosis per role
  against `web/audio/demon-score.js`, reference production signatures from `plan/soundtrack-research.md`, a steering
  protocol (A/B vocabulary, measurable targets through `tools/mix_meter`), and an OpenSpec change
  `studio-production` planning the implementation. Builds on `plan/bass-tone-research.md` (bass chain) and
  `plan/render-runs/sample-bank.md` (fidelity audit). Status: research and plan landed on `game`; operator questions open.
