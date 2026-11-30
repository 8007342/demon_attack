# Arcade progression

## ADDED Requirements

### Requirement: Console Boss Fight
The console SHALL offer a Boss Fight: the chosen run's live carrier (and set, when the run has several) at the chosen difficulty, starting with the carrier's own wave and its Close (no launch waves, no approach), with 20 lives, never ranked and with no bonus plan or run modifier. A fast-decay option SHALL remain available.

#### Scenario: Fight first
- **WHEN** the console starts a Boss Fight of run 2 on Hard
- **THEN** the run is at sector 5, route 2, Hard, with 20 lives, unranked, no creature on the field, and the carrier closing with `boss` and `bossRise` queued

#### Scenario: Set picked
- **WHEN** the console starts a Boss Fight of run 1 with the LATTICE set
- **THEN** the carrier drawn is `carrier1-lattice`

### Requirement: Boss Fight returns to the console
A Boss Fight SHALL end at the carrier's destruction, after its collapse and victory scene (or a skip of it), and at the loss of the last ship, after the defeat. Either end SHALL return to the console, which shows the outcome; it SHALL NOT travel, start the next route, open the ending or enter a score.

#### Scenario: Carrier destroyed
- **WHEN** a Boss Fight's carrier is destroyed and the victory scene ends
- **THEN** `bossCollapseEnd` is queued, no `travel` or `completed` event is raised, and the console shows `WON`

#### Scenario: Last ship lost
- **WHEN** the last ship of a Boss Fight is lost
- **THEN** the defeat plays and the console shows `LOST`
