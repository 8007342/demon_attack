## ADDED Requirements

### Requirement: Inspirations with sources
The credits page SHALL show a section naming the bands that inspired the score, one block per band: the band (linked
to its site), what it inspired, each feature it shaped in our music definitions and pipelines with where that lives,
and the articles those features rest on, linked, with search-excerpt-only sources marked. A note SHALL say that none
of their material is used and that the game is not affiliated with them.

#### Scenario: A band's block
- **WHEN** the reader scrolls to "Inspired by"
- **THEN** DragonForce, Sabaton, Sonata Arctica, Within Temptation and Disturbed each show a card with at least one feature and one linked source

#### Scenario: Provenance mark
- **WHEN** a source was read from a search excerpt only
- **THEN** its link ends with `*`, which the note explains
