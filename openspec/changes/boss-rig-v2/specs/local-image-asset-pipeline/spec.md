# local-image-asset-pipeline

## ADDED Requirements

### Requirement: Boss breakaway part layers
The boss pipeline SHALL render every breakaway part of a carrier hull (each module's body, its armour and its thin spikes, or an authored fracture group) as its own layer per stored view, and SHALL describe each in one parts manifest with its source image, density, offset, pivot, root, draw order and the damage stage that releases it, and each debris component inside a thin layer with its own root, axis, length, size class and release.

#### Scenario: Debris consumer reads a part
- **WHEN** the boss fight releases armour step 2 on a carrier whose parts manifest lists the hero view
- **THEN** every part and component with release `armour:2` can be located by its id, drawn from its own sprite at its offset, and thrown from its root along its axis, and the layers drawn behind it are complete where it was

#### Scenario: Every prim belongs to one part
- **WHEN** `rig.py --check` runs on a family with a `breakaway` block
- **THEN** every prim of every hull outside the runtime slots belongs to exactly one fracture group, and every release is one of the family's stages, or the check fails

### Requirement: Boss tilt view grid within budget
The boss pipeline SHALL render a grid of views in pitch, heading and bank that spans the runtime bend, store only the mirror-unique views, store the thin protrusions in every stored view and the whole hull only in the hero view, and SHALL measure the resident RGBA of the stored layers per hull against the 16 MB bound before a grid is adopted.

#### Scenario: Grid adopted for the largest hull
- **WHEN** the tour-5 carrier is rendered on the adopted grid and its manifest is measured
- **THEN** its stored layers stay within 16 MB of RGBA (measured 13.51 MB on G15 with tilt layers at half density), and the thin protrusions shift between views while the functional windows stay clear of thin layers

### Requirement: Rule-generated boss hulls beyond the last tour
The boss family SHALL generate hulls past its last authored tour by rule from a base hull: ordered slot fills and set swaps, an extent step with a cap and an instance cap, with the envelope and texel classes of the base, and `rig.py --check` SHALL validate every generated hull like an authored one.

#### Scenario: Growth hull breaks a window
- **WHEN** a growth fill or extent covers a functional window or breaks the mirror symmetry
- **THEN** `rig.py --check` fails for that hull and names the window or the symmetry fault

### Requirement: Backend-neutral boss finish stage
The boss finish stage SHALL take the same inputs for every backend (control passes, prompt, negative, seed, palette) and produce one RGBA per view and layer; the deterministic CPU backend SHALL always run; generative output SHALL be cut by the pipeline's own id mask as a hard matte and SHALL pass a silhouette IoU of at least 0.95 and the window anchors within 3 px, or be discarded.

#### Scenario: No inference host
- **WHEN** neither the local inference endpoint nor the studio answers
- **THEN** the finish stage selects the rig-only backend and still produces every layer the manifest lists

#### Scenario: A candidate drifts off the rig
- **WHEN** a generative candidate's silhouette IoU against the id mask is below 0.95
- **THEN** it is rejected before review and never reaches a layer, and the rig-only layers stay

#### Scenario: The rig owns the functional windows
- **WHEN** a generative candidate paints the core maw or a bay mouth a few frame px off the rig (benchmark 1: 1.6 to 9.6 px at 512 x 512)
- **THEN** after the hard matte the pipeline composites the rig's own window pixels back, out to a 4 px rim with an 8 px feather, colour-matched to the candidate's surface on the ring around them
- **AND** the anchor gate reads the restored image, while the IoU gate still reads the candidate's own silhouette
