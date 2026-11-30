# Arcade presentation

## ADDED Requirements

### Requirement: Boss ascent climb
With the boss ascent on, each carrier chapter and form SHALL be an ascent stage with its own altitude. As the stage rises, the world below SHALL shrink uniformly and recede, a cloud deck below SHALL thicken with gaps the ground war shows through, and the sky SHALL grade toward a high-altitude indigo. The ascent SHALL be presentation only: it never changes arena coordinates, hitboxes, the simulation or its event log.

#### Scenario: Climbing through the transformation
- **WHEN** the carrier's transformation runs with the ascent on
- **THEN** the camera climbs from stage 0 to stage 1, the ground war shrinks on both axes toward the nadir and keeps fighting, and the cloud deck below rises from clear to partial cover

#### Scenario: The same fight with and without the ascent
- **WHEN** one seeded Boss Fight is played with the ascent on and then off
- **THEN** the model's state and event log are identical

#### Scenario: Boss and ship keep their size
- **WHEN** the stage rises
- **THEN** the gameplay layer's zoom is not changed by the climb, and the boss, the creatures and the ship keep their drawn size

### Requirement: Boss growth transformation
With the boss ascent on, a carrier transformation SHALL turn the carrier into the next larger hull of its own art set, under the shed burst, a flash and a crossfade of at most 1 s, without changing any hit geometry. A carrier already at its set's largest hull SHALL keep it.

#### Scenario: A thorn carrier grows
- **WHEN** a tour-1 thorn carrier's transformation runs with the ascent on
- **THEN** it becomes the tour-2 thorn hull, and the core door it exposes is at the same hull-local point as before

### Requirement: Boss ascent under reduced effects
Under reduced effects the ascent SHALL keep its stages and its swap, but with no camera motion beyond a 1 s altitude ramp, no cloud scroll and no flash. On the lowest performance tier the cloud deck SHALL be a single layer without gaps.

#### Scenario: Reduced effects on
- **WHEN** reduced effects are on and the transformation runs
- **THEN** the altitude ramps in about 1 s, the deck does not scroll, and the hull crossfades without a flash
