## ADDED Requirements

### Requirement: Compact dock over the HUD band
On the compact layout the radio dock SHALL sit at the very top of the cabinet, over the HUD band (score, lives, hearts
and buttons), and SHALL reach into the arena only by what the band cannot hold. Toasts SHALL take no taps, so the HUD
buttons under them keep working. While the bonus briefing card heads the dock, the dock SHALL stay in the arena.

#### Scenario: A line plays during combat on a phone
- **WHEN** a squad line and a brood line are up at 390×844
- **THEN** the toasts start at the cabinet's top over the score and lives, end no lower than about 60 px into the arena, and never reach the player's ship row

#### Scenario: Pause through a toast
- **WHEN** a toast covers the HUD's pause button and the player taps it
- **THEN** the game pauses

#### Scenario: The briefing card
- **WHEN** a bonus level's urgent-mission card is up
- **THEN** the card and the dock under it sit at the arena's top, as before
