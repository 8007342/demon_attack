# Design: portrait comms on top

## 1. Placement
`_cabinet` was a `Column` (HUD band, arena `Expanded`, controller) with the compact dock as a `Positioned` child of
the arena's `Stack`. It is now a `Stack(fit: expand)` holding that column plus, on the compact layout, two overlays at
the cabinet's top: the heart notice (`top: 2`) and the dock (`top: 2`, or under the notice). They are later children,
so they paint over the HUD band. The arena keeps its own size: nothing moves under the toasts.

Covered for the life of a toast: score, lives, hearts and the audio/pause buttons. The operator accepted this ("ok to
obstruct the game score and lives left for a moment"). Toasts dim to 30 % while the player is hit (unchanged), so the
HUD shows through then.

## 2. Input
`CommsHudStack` wraps its toasts in `IgnorePointer`, and the heart notice too, so a tap on a covered HUD button still
reaches it. The test taps "Pause game" through a toast.

## 3. What stays in the arena
- The bonus briefing card heads the dock, takes taps (dismiss) and is sized to end above the ship row
  (`shipRowTop(area)`), which needs the arena's box. While it is up, the dock stays in the arena as before.
- Transition chatter (`TransitionChatterView`, `chatterTop = CommsHudStack.maxHeight + 4` below the arena top) is
  unchanged: it is laid out over the clouds, where no combat runs.
- The wide layout (call tiles in the margins) is untouched.

## 4. Scope note
"Portrait mode" in the request is the compact layout (`!CommsLayout.side`): phones in portrait, narrow windows, and
short landscape phones (740×360), which share one dock. All of them get the move.
