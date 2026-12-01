# Credits: the bands that inspired the score, with what they shaped and the articles behind it

## Why
Operator, 2026-12-01: "If you reference those music artist in the credits, please cross reference as well the
articles used for those references. It would be super-awesome and ultra-cool if for each Band-inspired feature we show
a little block in our credits page that show how it influenced our music definitions and pipelines."

The same day the operator named the score's inspirations for its studio production (`studio-production`): DragonForce
first, then Sabaton, Sonata Arctica, Within Temptation and Disturbed. Until now the project named no band
(`plan/style-guide.md`: original music only, no prompt names one). That rule stands for the music itself; the credits
now say openly where the inspiration came from.

## What Changes
- `art/music/inspirations.json` (new, hand-written): per band its site, a one-line influence, the features it shaped
  (title, how, and where in our pipeline: a file or an OpenSpec change), and the articles those features rest on,
  each with its provenance state (`read` or `snippet`, CLAUDE.md §8).
- `tools/generate_credits.lua` packs it into `assets/credits.json` as a section of degree `inspirations` ("Inspired
  by"), after the sample libraries.
- The credits page (`lib/ending/credits_view.dart`) shows one card per band: its name (a link), the influence, each
  feature with its pipeline location in small monospace, and a SOURCES list of linked articles; `*` marks an article
  read from a search excerpt only. A note above the cards says no recording, sample, melody or lyric of theirs is
  used and the game is not affiliated with or endorsed by them.

## Capabilities
### Modified Capabilities
- `credits`: the inspirations section.

## Impact
`art/music/inspirations.json`, `tools/generate_credits.lua`, `assets/credits.json` (regenerated),
`lib/ending/credits_view.dart`, `test/ending_page_test.dart`.
