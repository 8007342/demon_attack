# Arcade presentation

## ADDED Requirements

### Requirement: Carrier damage readability
During a carrier fight the scene SHALL mark what takes damage now: the vulnerable hatches (field or hull), the core door with its opening against the damage threshold, and the transformation as immune. A shot on an immune part SHALL show a distinct spark and play the `bossImmune` ping. With Reduced effects the marks SHALL be steady.

#### Scenario: Hatch chapter
- **WHEN** the carrier is fight-ready in its hatch chapter
- **THEN** each standing hatch of the vulnerable tier carries a pulsing bracket, cyan while its field stands and amber after, and a shot on the armour band sparks with a violet ring and pings

#### Scenario: Core window
- **WHEN** the core door is below 0.4 open in the core chapter
- **THEN** its brackets are grey and open-cornered, and they turn gold once it opens past 0.4

#### Scenario: Calm look
- **WHEN** Reduced effects is on
- **THEN** the brackets and the immune rim do not pulse and the immune ring does not grow

### Requirement: Carrier debris
As a carrier wears down, matching pieces of the drawn hull SHALL break off and fall, released by the model's decay events: a destroyed hatch, the shield down, each armour step, each lost module and the collapse, each piece once. It SHALL be presentation only, and a part SHALL be described by an id, its art (a crop or a layer), a pivot and its release stage.

#### Scenario: Release order
- **WHEN** a fast-decay fight runs to its end
- **THEN** every hatch piece falls before the shield plates, those before any armour or module piece, and those before the collapse pieces, and every part has fallen once

#### Scenario: Calm debris
- **WHEN** Reduced effects is on
- **THEN** only the large pieces fall, they spin less and their edges do not glow
