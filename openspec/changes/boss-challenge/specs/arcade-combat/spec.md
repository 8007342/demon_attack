# Arcade combat

## ADDED Requirements

### Requirement: Carrier core force field
When the carrier's transformation ends, a force field SHALL rise over its core with 0.3 × the tour's old shield HP on every difficulty. While it stands the core SHALL take no damage; a player shot or blast meeting the field's lip, anywhere within its 110-unit half-width, SHALL damage the field whether the core door is open or shut. Its break SHALL queue `bossHatchFieldDown` for the core door, never a second `bossShieldDown`.

#### Scenario: The core exposed
- **WHEN** the transformation ends on tour 1, Normal
- **THEN** the field stands at 14 HP, the core is untouched by any hit, and each shot on the field's lip lowers it by its damage

#### Scenario: The field breaks
- **WHEN** the core field's last hit point is lost
- **THEN** the queue carries one `bossHatchFieldDown` with `hatch` `core`, no `bossShieldDown` or `bossShieldFailing`, and from then on the core door is the target

#### Scenario: Drawn again
- **WHEN** the core field stands
- **THEN** the carrier's membrane (or, without its map, the field's pixel arc) is drawn on the field's surface, receding as it wears

### Requirement: Core door hit only when clearly open
After the core field breaks, the core door SHALL take hits only while it is at least 0.6 open, within a half-width of 14 × its openness. Any other hit on the hull SHALL spark off as immune.

#### Scenario: A door not open enough
- **WHEN** a shot meets the core door's centre at 0.59 open
- **THEN** the core takes no damage and the shot sparks

#### Scenario: The window
- **WHEN** the door is fully open
- **THEN** a shot 13 units from its centre damages the core and one 15 units away does not

### Requirement: Smaller hatch targets
An upper hatch SHALL be hit within 18 units of its centre while its field stands and within 12 units once only its hull is left.

#### Scenario: A near miss
- **WHEN** a shot crosses the vulnerable tier's row 22 units from a hatch's centre, inside the armour band
- **THEN** it sparks off the armour and does no damage, and a shot 14 units from the centre damages the hatch's field

### Requirement: Readable carrier flocks with a relax beat
The fight's flock interval SHALL be 1.35 × carrier-v3's, and after an upper hatch is destroyed or the core field breaks no new fight flock SHALL be chosen for 3 s. Flock sizes, kinds, caps, arrival invariance and fan attacks SHALL be unchanged.

#### Scenario: The interval
- **WHEN** a fight flock leaves on tour 1 in the carrier's first form
- **THEN** the next is due 7.56 s later in hostile-rate time (5.6 × 1.35), and never sooner than 3.24 s on any tour

#### Scenario: After a peak
- **WHEN** a hatch is destroyed while no flock is telegraphing
- **THEN** no hatch starts a telegraph for the next 3 s

### Requirement: Harder carrier by calibrated targets
The carrier fight SHALL be about as hard as before carrier-hatches and clearly harder than the carrier-hatches fight, measured by `test/boss_fairness_test.dart` and `test/boss_endurance_test.dart`, with Easy < Normal ≤ Hard in every pool on every tour.

#### Scenario: Fairness harness
- **WHEN** the fairness harness runs
- **THEN** the expert's time-to-kill and lives lie within −10 … +15 % of the pre-hatches values (476.7 / 689.3 / 666.0 s; 72.67 / 111.83 / 109.83 lives) and at least 1.15 × the carrier-hatches values (367.0 / 538.6 / 572.2 s; 53.83 / 86.17 / 93.17), and the naive pilot kills at least 95 / 65 / 55 % of carriers

#### Scenario: Endurance
- **WHEN** the endurance test runs
- **THEN** every difficulty is at least 1.15 × the carrier-hatches seconds (184.90 / 265.15 / 289.62) and no longer than pre-hatches, and later changes stay within 5 % pooled and 10 % per difficulty of the new baseline
