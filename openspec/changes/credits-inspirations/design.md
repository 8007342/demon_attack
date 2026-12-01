# Design: credits inspirations

## 1. Data
`art/music/inspirations.json` is the record; the credits generator copies it, unchanged, into the `inspirations`
section of `assets/credits.json` (`entries` = bands; `note`, `title` from the file). The `where` field names a file or
an OpenSpec change, so a reader can follow a feature from the credits into the repo.

## 2. Sources
The band research was done host-side by doris-windows on 2026-12-01 (the forge proxy blocks the sites). Only the Sound
On Sound article on Within Temptation's Black Symphony was read in full; the rest are search excerpts, marked `*` on
the page and `snippet` in the data. When a page is read (an allowlist or a host fetch), flip its status to `read`.
The `plan/studio-production-research.md` citations follow the same split.

## 3. Keeping it true
Features describe what the pipelines do. When `studio-production` lands, its final stage names and numbers replace
the planned wording here (task 1.4).
