# Interview answers (unattended run, 2026-12-08)

The owner was not available. Every interview question was answered from the vetted pitch, the
vetting brief, the scope and the owner profile. Decisions that are the owner's to review are
also listed in `idea.md` under "Decided autonomously (owner to review)".

## Round 1 — The pitch
- **What is it?** A workbench game: sculpt the mass and shape of a die so it favours certain
  faces, then submit it to an inspector who rolls it N times and runs physical checks.
- **What should it feel like?** The nervous calculation of a forger: push the edge as far as the
  detector allows, then watch the tally climb against the band.
- **Closest games?** Rig the Dice (real-time steering; we avoid it), face-swapping dice
  roguelikes (we never touch faces), workbench puzzles like Opus Magnum (shared build-test-submit
  rhythm).
- **Settled, not to relitigate:** no rigid-body physics deciding outcomes; never show p-values or
  formulas; live odds chart, band, catch %, CoM dot and gauges; one tool per contract taught by
  doing; caught restarts the inspector's set; minimal economy.

## Round 2 — Frame
- **Target:** complete, ship-shaped game with Linux and Web exports; no Steam work.
- **Platform and input:** PC, mouse + keyboard. No gamepad (picking pips and edges is a pointer
  task; Hump Yard made the same call).
- **Engine and dimension:** Godot 4.7.2, typed GDScript, 3D die and bench with a 2D ledger UI.
  The probe in this session confirmed windowed Forward+ 3D captures with transparency work.
- **Size:** 12 contracts, 4 inspectors, 18 min first playthrough target (play-time budget in
  `contracts.md`).

## Round 3 — The loop
- **Moment:** hold a tool on a target and watch the bars, the CoM dot and gauges move.
- **Contract:** card → sculpt → optional practice roll → submit → inspection → paid / unpaid /
  caught. Success: passes every check and meets the paid lines. Failure: caught (set restarts)
  or unpaid (retry the same contract with the die returned).
- **Run:** 4 sets of 3 contracts; no game-over.
- **Meta:** none. Money is score.
- **Controls:** table in `game-design.md`.
- **Fail states:** caught and unpaid, both with an on-screen cause.

## Round 4 — Edges and tone
- **NOT:** roll-time skill, face swapping/combos, physics toy, economy/shop, story game.
- **Tone:** dry, back-room craft; one-line client cards; inspectors named only by role.
- **Art:** code-made simple 3D die on felt, ledger-styled 2D UI. Not swappable by design, but
  view nodes only read the model.
- **Audio:** feedback only, placeholder WAVs from a stdlib generator; a few lines in
  `art-direction.md`.
- **Story:** none beyond cards and an ending ledger.

## Round 5 — Content
- Canonical IDs: faces, pip sites, edges, tools, fill materials, checks, inspectors, contracts,
  verdicts and causes, calibration cases, bots, sounds, fonts (`content-catalog.md`).
- 12 contracts as scoped, with an 8-contract depth reserve.
- **Change from the scope's tool order** (decided autonomously): the scope put edge shaving and
  corner rounding at inspector 2 and counterweights at inspector 3. Here inspector 2 adds face
  shaving (paired with the caliper that limits it), inspector 3 adds edge rounding (the one shape
  change no check sees, which is what the float era needs), and inspector 4 adds the centre
  counterweight (which restores weight for the scale without moving the centre of mass, so it
  only has a job once the scale exists). Corners do not enter the probability model, so "corner
  rounding" became edge rounding.

## Round 6 — Risk and ownership
- **Riskiest unknown:** whether a deterministic analytic model gives believable bias in which
  every tool matters, and whether every contract has a passing design. Phase 1 spike: the model,
  the inspection math and a design-search solver against calibration targets K0–K6.
- **Pre-approved fallback:** replace the barrier model with a linear-feature softmax
  (`p ∝ exp(w_mass·offset_toward_opposite + w_flat·flat + w_round·rounding)`) tuned to the same
  targets. Record the switch in `architecture.md`.
- **Owner-reserved:** final title [Loaded], licence [none chosen; all rights reserved], store
  copy and pricing (not needed for this build).
- **Manual playtests:** none required to finish; the owner playtests the finished game and
  decides difficulty.

## Closing
- Open questions with defaults are in `game-design.md`.
- Difficulty: designed from intent (paid lines from the solver's best minus 1.5 pts at ≤ 8%
  risk), never tuned toward the novice bot.
