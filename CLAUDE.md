# CLAUDE.md — Loaded (working title)

You are building a complete, playable dice-forging workbench game in Godot 4.7.2 (3D die, 2D
ledger UI), from the documentation in this repository. It ends in Linux and Web release exports.
Work autonomously; the owner expects few questions.

## What this game is
You make crooked dice for a casino. Each contract asks for a die that favours certain faces. On
a workbench you drill and fill cavities under the pips, shave faces, round edges and seat
counterweights, while a live chart shows the die's true face odds, the inspector's tolerance
band, the chance of getting caught and gauges for his physical checks. Then the inspector rolls
it N times and runs caliper, float and scale checks. Payout grows with the edge you deliver;
getting caught restarts that inspector's set. 12 contracts across 4 inspectors, about 18–22
minutes of first play.

## Read order (do this before writing any code)
1. `idea.md`: current state and what was done last session (local only, not in git)
2. `docs/design/game-design.md`: pillars, structure, controls, the die model, inspector,
   onboarding, economy, risks, open questions, balance notes
3. `docs/design/content-catalog.md`: canonical IDs (faces, pip sites, edges, tools, fills,
   checks, inspectors, contracts, verdicts, calibration cases, bots, sounds, fonts)
4. `docs/design/contracts.md`: the 12 contracts, hints, authoring rules, play-time budget,
   depth reserve
5. `docs/design/art-direction.md`: framing, the die, the ledger chart, inspection, palette,
   readability, fonts, audio
6. `docs/tech/architecture.md`: the model/scene split, layout, data formats, model, bots,
   tooling, the `playtime.sh` contract
7. `docs/tech/environment.md`: verified toolchain, CLI gotchas, export and web-check commands
   (read before running any `godot` command)
8. `docs/tech/implementation-plan.md`: phases with acceptance criteria; follow in order

`docs/design/interview-answers.md` records how design questions were answered without the owner.
Read it only if a decision's rationale is unclear.

## Decided, tunable and open
- **Decided** (binding; don't redesign):
  - Face probabilities come from the deterministic barrier model in `game-design.md`; rolls are
    drawn with a seeded RNG; Godot physics never decides a roll.
  - The inspector's roll check is the per-face band test that the chart draws; catch risk is
    computed exactly; physical checks are caliper, float, scale with live gauges.
  - Never show p-values, chi-square or formulas. Show bars, band, lines, gauges and a percent.
  - Tools by inspector: drill + fill (1), face shave (2), edge round (3), centre counterweight
    (4). Pips never change.
  - Caught restarts the current inspector's set and forfeits its take; unpaid returns the die;
    money is score only; no game-over; no replays.
  - 12 contracts in the order of `contracts.md`; mouse + keyboard only; Forward+ on desktop,
    Compatibility on the Web.
- **Tunable** (change freely when tests or bot data justify it): every number. Numbers live in
  `data/balance.tres` and the contract JSON files. Record each change in the balance notes in
  `game-design.md`.
- **Open** (listed at the end of `game-design.md`): build the bracketed default. If the build
  forces a choice, take the default and note it in `idea.md`.

## Non-negotiables
- **The model decides, the scene shows.** `scripts/model/` is pure, node-free and
  deterministic; its only randomness is `Inspection.roll()` with an explicit seed. Every die
  change goes through `BenchSession.apply(BenchCommand)`, which charges game time. Views and
  animations only read; tumbles land on the drawn face. The novice bot reads only
  `BenchObservation`.
- **Legibility:** every quantity the player judges is drawn against its limit; every failure
  shows its cause where it happened.
- **Phase order:** a phase is done only when its acceptance criteria pass.
- **Verify visually:** after any visible change, capture screenshots (windowed,
  `--audio-driver Dummy --display-driver wayland`) and view the PNGs with Read. Never assume a
  screen looks right.
- **Silence:** pass `--audio-driver Dummy` to every Godot run, including the exported binary.
  Never play audio files or run any playback command. Audio is checked by file analysis only.
- **Run `./check.sh` before every commit** (`./check.sh --slow` when a phase closes). From
  Phase 5 on, `./playtime.sh` must keep passing its gate. `./check.sh` stays headless and
  self-contained (Godot, bash, Python stdlib; no paths outside the repo): CI runs it on a stock
  Ubuntu runner.
- **Scope:** nothing outside `content-catalog.md` and `contracts.md` gets built. Content
  additions default to "no", except the depth reserve in `contracts.md`, which is pre-approved
  if the play-time gate fails. Cuts follow the pre-approved fallbacks; anything else goes in
  `idea.md` under Open Ideas.

## Working rules
- Godot 4.7.2, typed GDScript, conventions per `architecture.md`. No addons.
- Professional, clean code. No commented-out code, no TODO litter. Comments only for
  constraints the code can't express. Never reference docs, phases or milestones in code.
- All assets are authored as code or text: the die mesh from `DieMeshBuilder`, primitives and
  `StandardMaterial3D` for the bench, `_draw()` and Controls for the ledger, WAVs from
  `tools/gen_audio.py` (stdlib only). Fonts: Libre Baskerville and Courier Prime from Google
  Fonts, with OFL licences vendored.
- Player-facing strings live in `data/strings.gd`. Hide quit buttons on the Web build.
- Git: commit at meaningful milestones (at least once per completed phase) with a single short
  subject line. No body, no Co-Authored-By trailer. Never commit `idea.md` or planning notes.
  Never add a remote and never push: the pipeline publishes the finished game, and sessions push
  only when the owner explicitly asks.
- Put captures, contact sheets and scratch notes in `.orch/` (gitignored, kept between
  sessions).
- Keep `idea.md` ("Current State", "Next Steps", "Known Issues") updated as work lands, with the
  `Last updated` date. A future session must be able to pick up from it cold.
- If a doc is wrong or out of date with what you built, fix the doc in the same change.

## When to ask the owner
Nobody answers during pipeline runs. Take the default, log it in `idea.md` under "Decided
autonomously (owner to review)", and keep building. Reserved for the owner (use the bracketed
default meanwhile):
- Final title [Loaded].
- Licence [none chosen; all rights reserved].
- Store copy and pricing [not needed for this build].
- Difficulty tuning after their playtest; never tune toward the novice bot.
