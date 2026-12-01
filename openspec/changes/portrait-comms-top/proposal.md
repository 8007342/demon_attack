# Portrait comms on top: the radio toasts sit over the score, not the arena

## Why
Operator, 2026-12-01: "In portrait mode the Radio Chatter toasts do cover the top of the gameplay area including the
Sentinel's dive attacks, since the toasts are only temporary in portrait mode, please move them to the absolute top,
over the score and live's board, so they don't obstruct gameplay, it's instead ok to obstruct the game score and lives
left for a moment."

Since mobile-top-trim and portrait-comms-lanes the compact dock (`CommsHudStack`, 84 px toasts plus an 18 px
`+n` row) is placed at the top of the arena, just below the HUD band, so every radio line hides the first ~100 px of
the play field, where sentinels start their dives.

## What Changes
- On the compact layout (phones in portrait, and every window too narrow for the side call tiles), the radio dock is
  drawn at the very top of the cabinet, over the HUD band (score, lives, hearts, audio and pause buttons). It reaches
  into the arena only by what the band cannot hold (84 + 2 + 18 px against a ~48 px band).
- The heart-piece notice, which stacks above the dock, moves with it.
- The toasts still take no taps: the HUD buttons under them keep working.
- Unchanged: the wide layout's call tiles; the bonus briefing's urgent-mission card, which takes taps and is sized to
  the arena, keeps its dock in the arena while it is up; the interlude card still replaces the dock.

## Capabilities
### Modified Capabilities
- `squad-comms`: a requirement on where the compact dock sits.

## Impact
- `lib/main.dart` `_cabinet` (now a stack over the HUD band, arena and controller), with `_cabinetColumn`,
  `_commsDock` and `_heartNoticeBox` split out.
- `test/comms_layout_test.dart`: the compact dock test now checks the dock sits over the HUD band, reaches into the
  arena no further than the band's shortfall, stays off the ship row, and leaves the pause button tappable.
