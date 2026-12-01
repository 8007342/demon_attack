# Third-party licence: flux-non-commercial-license-v2.1

@trace spec:third-party-licence-flux-non-commercial-license-v2.1

## Purpose

This project uses Output of black-forest-labs/FLUX.2-klein-9B (run as the GGUF conversion
unsloth/FLUX.2-klein-9B-GGUF) for the boss carrier hero art, under its licence `flux-non-commercial-license-v2.1`
(`licences/texts/flux-non-commercial-license-v2.1.md`, sha256 `468d9f4332c0c895e9132c035982a40a12750092603a2e910913cb49aa887d3b`).
The operator approved it for shipped art on 2026-11-30 and confirmed it on 2026-12-01 (`plan/licences-round-3.md`,
"Operator decisions"). The acknowledgement the operator signs on the host goes under `licences/acknowledgements/`
when that gate exists. This spec records the obligations the project honours.

## Requirements

### Requirement: Review every FLUX output before it ships

Every FLUX output SHALL pass a review for unlawful or infringing content before it is committed as a pick, per
§2.e(i)(B). In this project the review is the rig gate, the local VLM judge and a human-readable pick reason in the
render ledger.

#### Scenario: A FLUX candidate becomes a pick
- **WHEN** a FLUX.2 [klein] 9B candidate is chosen for `art/sprites/sources/`
- **THEN** its ledger row in `plan/render-runs/` names the `rigsheet v2gate` result, the `tools/vlm_judge` verdict and
  the reason for the pick, and a candidate the judge rejects never becomes a pick

### Requirement: Disclose AI-generated art

While a build contains FLUX-made art, the game SHALL disclose on its credits page that the boss carrier art was
generated with AI, per §2.e(ii). A build without FLUX art SHALL carry no FLUX rows (operator, 2026-12-01: the rows are
dropped while the 9B art is on hold).

#### Scenario: A build with FLUX art
- **WHEN** a build contains FLUX-made art and a player opens the credits
- **THEN** a row reads "The boss carrier art was generated with AI (FLUX.2 [klein] 9B, Black Forest Labs) and then
  reviewed and post-processed for this game.", with the licence name "FLUX Non-Commercial License v2.1"

#### Scenario: A build without FLUX art
- **WHEN** no FLUX-made art is in the build (the 9B picks sit only in `art/sprites/sources/` and `art/contact/`)
- **THEN** the credits show no FLUX.2 [klein] 9B, FLUX.2 VAE or Qwen3 row

### Requirement: FLUX art stays provisional and never reaches production

FLUX output SHALL NOT reach `main` or production: §1.c excludes use "that has impact on end users" and §4.a bars
production use of "any data produced by the FLUX Model", revenue or not. Operator ruling 2026-12-01: hold, replace.

#### Scenario: A release of game is proposed
- **WHEN** `game` is to be merged into `main` while FLUX-made picks are in it
- **THEN** the release waits until those picks are replaced by a cleanly licensed render (for example the Apache-2.0
  Qwen-Image-Edit route, `plan/render-runs/boss-live-a5000.md`)

#### Scenario: Monetisation is proposed
- **WHEN** any change would sell the game or earn revenue from it
- **THEN** no FLUX-made art is in the build

### Requirement: Never distribute the model

The project SHALL NOT distribute the FLUX model, its GGUF conversion or any derivative; only Output ships.

#### Scenario: Weights near the repository
- **WHEN** a commit would add `.gguf` or `.safetensors` FLUX weights
- **THEN** it is refused, and weights stay in the host's model cache

### Requirement: Act on termination notice

If Black Forest Labs terminates the licence on notice (§8.b), the project SHALL stop using FLUX and replace its art.

#### Scenario: Notice arrives
- **WHEN** the operator receives a termination notice
- **THEN** the FLUX-made picks are re-rendered on another admitted model and the FLUX rows leave the credits
