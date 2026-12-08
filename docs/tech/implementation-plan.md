# Implementation Plan — Loaded

Phased build order for autonomous implementation, from bootstrap through Linux and Web release
exports. The end point is a complete game: 12 contracts, 4 inspectors, an ending, both exports.

Each phase has acceptance criteria. A phase is done when they pass. Don't start a phase until
the previous one is done; later phases assume the earlier systems can be trusted. Every
criterion is checkable by Claude alone: headless tests with numbers, bot runs, and capture PNGs
viewed with Read. No owner playtest gates any phase.

Read first: `CLAUDE.md` → `idea.md` → `docs/design/game-design.md` →
`docs/design/content-catalog.md` → `docs/design/contracts.md` → `docs/design/art-direction.md`
→ `docs/tech/architecture.md` → `docs/tech/environment.md` → this file.

---

## Phase 0 — Bootstrap, harness and the 3D graybox
- Verify the toolchain per `environment.md`.
- Keep the `.gitignore` written with the docs (`.godot/`, `idea.md`, `.orch/`, `export/`,
  `shots/`); commit `*.import` files. `git init` is already done (branch `master`, no commits):
  make the initial commit.
- Hand-written `project.godot`: name "Loaded", 1280×720, stretch `canvas_items` / `expand`,
  Forward+ with `renderer/rendering_method.web="gl_compatibility"`, every input action from the
  GDD controls table (names as listed there), autoloads `GameFlow`, `Sfx`, `DebugCapture`.
- Folder layout per `architecture.md`; `data/balance.tres` with every field from the
  `BalanceDef` sketch; `data/strings.gd` skeleton.
- `tests/run_all.gd` + `tests/test_case.gd` with one trivial test and `test_project.gd`
  (every GDD input action exists; every balance field loads); `./check.sh` per `architecture.md`.
- `DebugCapture` with `--capture`, `--frames`, `--screen`.
- Graybox `bench.tscn`: felt, lamp light, camera at the default framing, a translucent 1.6-unit
  box die with one cylinder cavity and a red CoM dot drawn on top, plus a placeholder ledger
  panel on the right with six static bars and a shaded band. Tune shadow bias so the felt has no
  banding.
- Vendor fonts with licences (URLs in `environment.md`) and use them in the graybox panel.
- `export_presets.cfg` with "Linux" and "Web" presets per `environment.md`; export the graybox to
  Web and run the web check once to retire the 3D-in-Compatibility risk early.
- `tools/contact_sheet.sh`.

**Accept:**
- `./check.sh` exits 0; a deliberately failing test makes it exit non-zero (try it, then remove
  it); a script with a parse error makes it exit non-zero (try it, then remove it).
- `test_project.gd` passes: all 22 input actions from the controls table exist.
- `.orch/shots/p0_graybox.png` viewed with Read: die translucent on green felt, cavity and red
  dot visible through it, no shadow banding, ledger panel with bars and band in the vendored
  fonts.
- Web graybox: `node .../web-check.mjs export/web .orch/shots/p0_web.png` exits 0; the screenshot
  shows the die and panel (Compatibility renderer). If it renders blank or broken, record the
  fix in `environment.md` before moving on.
- Initial commit exists; `idea.md` is not tracked.

## Phase 1 — Spike: the die model, the inspection math and the solver (riskiest unknown)
- `scripts/model/`: `DieGeometry`, `DieDesign`, `MassProps`, `FaceModel`, `Inspection`,
  `BenchCommand`, `BenchSession` (rules, collisions, undo, clock, preview), `Verdict`,
  `ContractDef` + loader. Pure and typed.
- `scripts/bots/design_search.gd`, `solver_bot.gd`, `scripted_bots.gd`, `bot_runner.gd`
  (bench-level only; the campaign comes in Phase 3).
- `scripts/tools/calibrate.gd`, `scripts/tools/bot_report.gd`.
- Fixture contracts `c00_test_rolls`, `c00_test_caliper`, `c00_test_float`, `c00_test_scale`
  (`content-catalog.md`, "Test fixtures"; not in `contract_order.json`).
- `DieMeshBuilder` + a capture of three designs (blank, drilled/filled x-ray, shaved + rounded),
  so the visual side of the model is proven too.
- Tune β, γ and tool limits until every calibration target holds. If the barrier model can't
  meet K1–K4 together after tuning, switch to the pre-approved fallback (linear-feature softmax,
  `interview-answers.md`) and record the switch and why in `architecture.md`.

**Accept:**
- `test_model.gd`: K0–K6 all pass (K5 over all 24 rotations of 5 random designs; K6 over every
  `face_6` pip in 0.5 mm steps); hand-computed cases: blank mass 5.325 g ± 0.001; one empty
  7 mm bore under `pip_1_1` moves the CoM to −0.0479 mm ± 0.0005 on Y; widths after shaving `face_2` 0.2 mm = (15.80, 16.00, 16.00).
- `test_inspection.gd`: band(30, 3.0) = (0, 11), band(300, 3.0) = (31, 69); fair-die catch risk
  at N = 30 is 1.2% ± 0.1 and at N = 300 is 1.5% ± 0.1; DP pass probability matches a 20 000-
  inspection Monte Carlo within 1 pt for 5 designs; `roll` with the same seed gives identical
  tallies, different seeds differ.
- `test_bench_session.gd`: limits clip (drill 7.0, shave 0.40, round 1.0, beads 8); a collision
  clips depth and names the blocking site; undo restores the exact previous design; durations
  match the balance rates; locked tools are rejected.
- `test_verdict.gd`: each cause in priority order; payout = rate × edge rounded; fair die → $0.
- Solver on each fixture: finds a design meeting the lines at risk ≤ 8% within 20 s;
  `bot_overload` caught rate over 2000 inspections within 3 pts of its displayed risk.
- Performance measured and recorded in `architecture.md`: model ≤ 0.5 ms, risk at N = 300
  ≤ 10 ms, mesh build ≤ 2 ms.
- `.orch/shots/p1_meshes.png` (contact sheet) viewed: blank cube with pips; x-ray with coloured
  cavities and the dot off the cross; flats and rounded edges visible.
- Calibration values and solver results recorded in the GDD balance notes.

## Phase 2 — The playable bench
- `bench.tscn` + `bench_scene.gd` driving a `BenchSession` for any contract (`--contract`).
- `DieView` (normal and x-ray, hover glow, blocked glow), `Picker` (pips, faces, edges, Tab
  cycling), `BenchCamera` (orbit, zoom, framing per contract), `ToolFx` (bit, file, bead, dust).
- `ToolTray` (only the contract's tools, keys 1–5, material swatches, bead +/−), hold-to-apply
  with live updates, undo/reset (reset confirms).
- `LedgerPanel`: `OddsChart` (bars, fair line, band, paid lines, hold floors, hover ghosts with
  arrows), catch risk (≤ 0.1 s refresh during holds), payout line, take, `Gauges` for the
  inspector's checks; Submit button with warning line.
- `BenchObservation` builder (rounded as drawn); the chart and gauges draw from it.
- Practice roll: N scripted tumbles + chart tally mode, then back to live odds.
- Game clock running on the bench.

**Accept:**
- `test_observation.gd`: observation numbers equal the model rounded as displayed; no field
  exposes unrounded probabilities, the design or seeds.
- `test_input_map.gd`: every bench action reachable by keyboard (tool keys, Tab targets, Space
  apply, Z undo, R reset, X x-ray, T practice, Enter submit).
- `test_bench_flow.gd` (headless, no rendering): a scripted input sequence on `c00_test_scale`
  drills, fills, shaves, rounds, adds beads, undoes, resets; the design and clock match the
  expected values.
- Captures viewed with Read (`.orch/shots/p2_*.png`, contact sheet): bench at start; hovering a
  pip with the drill (ghost bars + arrows); mid-hold drilling with the dot moving; x-ray off;
  a red gauge with 100% risk; a collision block; a practice roll mid-tally; shaved face and
  rounded edges with the caliper gauge.
- Judge each capture against `art-direction.md` readability rules 1–6 and note the result.

## Phase 3 — Inspector, contract flow, campaign and bots (proving case `c01_sixes`)
- Contract card panel, `InspectionSequence` + `InspectionStage` (hands, tray, tumbles, caliper,
  float glass, scale), verdict panel with stamps and causes, set-restart notice.
- `Campaign` with paid / unpaid / caught rules and persistence; `GameFlow` title (Continue / New
  game / Settings / Quit hidden on Web), settings menu, pause menu (Resume, Restart contract,
  Settings, Title).
- `data/contracts/c01_sixes.json` end to end, including bench start and its hints
  (`HintLayer`), as the proving case. `data/contract_order.json` lists all 12 IDs; contracts
  whose file is missing show as locked.
- `NoviceBot` and the campaign-level `BotRunner`; `--bot` autoplay flag.

**Accept:**
- `test_campaign.gd`: paid advances; unpaid keeps the design and contract; caught forfeits the
  set's take and returns to the set start; attempts and seeds increment; save round-trip equal.
- `test_flow_softlock.gd`: from every flow state (card, bench, practice, inspection parts,
  each verdict, pause, settings) a scripted input path returns to the bench or title within
  20 simulated seconds; Esc never dead-ends.
- `test_slow_c01.gd`: solver pays `c01_sixes`; `bot_fair` unpaid ($0); `bot_overload` caught
  rate within 3 pts of displayed risk over 2000 seeds; a scripted design over the band is
  caught with `cause_rolls`; novice result printed.
- Inspection timing: the sequence for N = 30 lasts 6.5 s of game time + 3.0 s verdict.
- Captures viewed (`.orch/shots/p3_*.png`): title; c01 card; c01 bench start with the pulsing
  pips and hint 1; hint 2 at the dot; mid-inspection tally inside the band; PAID verdict;
  CAUGHT verdict with the red out-of-band bar; UNPAID verdict with the missed paid line.
- First-two-minutes check: a windowed `--bot novice --contract c01_sixes` run captured every
  10 s for 120 s (`.orch/shots/p3_first2min_*.png`), viewed and judged against the onboarding
  rules (goal visible on the card and chart, one hint at a time anchored to its target, the
  effect visible on bars and dot). Record the judgement in `idea.md`.

## Phase 4 — Contracts 1–6 and onboarding
- Author `c02_ones` … `c06_hold` per `contracts.md` (cards, bench starts, hints, strings).
- Apply authoring rules 1–8 with the solver; set paid lines by rule 5; log changes in the GDD
  balance notes and update `contracts.md` tables.
- `test_contracts_static.gd` (all files load, IDs and order match the catalog, hints ≤ 60 chars,
  anchors valid); `test_slow_contracts.gd` (rules 1–7 for every authored contract, prints the
  bot table).

**Accept:**
- Both tests pass for c01–c06.
- `bot_report.gd` table for c01–c06 recorded in the GDD balance notes: solver edge, risk, payout,
  seconds; novice attempts; fair $0; overload rate vs displayed.
- Mechanic-introduction captures viewed (`.orch/shots/p4_*.png`): c02 fill hint + swatches;
  c03 band hint; c04 caliper gauge hint; c05 shave hint on a face and the caliper moving; c06
  hold floor hint. Each judged against the onboarding rules: the new thing is highlighted, the
  hint sits at it, and its effect is visible on screen without reading the card.
- Solver campaign c01–c06 runs headless with no errors.

## Phase 5 — Contracts 7–12, ending, `playtime.sh` and full-campaign bots
- Author `c07_float` … `c12_final`; apply the authoring rules; tune paid lines by rule 5.
- Ending screen (ledger page: per-contract edge and payout, total take, times caught; Title).
- `./playtime.sh` + `scripts/tools/playtime.gd` per the contract below.
- `test_slow_playthrough.gd`: a full solver win through the ending; a loss path (a scripted
  overload design caught on `c04_caliper` returns to the set start with the set's take
  forfeited); a fuzz pass (random command sequences, 3 seeds per contract) never errors.

**Accept:**
- Static and slow contract tests pass for all 12.
- `./playtime.sh` (git-tracked, executable) runs headless with `--audio-driver Dummy`
  and prints one JSON object as the last line of stdout:
  `{"bot_seconds": <in-game seconds from first input to the win>, "cleared": <true if the
  solver bot reached the ending>, "novice": {"units": <content units played>, "cleared":
  <units the novice bot cleared>, "attempts": [<attempts per unit, in game order>]}}`.
  - The solver bot plays the whole game once, like an efficient player who already knows the
    solution: no idle waits, detours or deliberate failures that the game does not force.
  - The novice bot plays every content unit (level, floor, encounter) on its own, from that
    unit's start, retrying a failed unit up to 5 attempts in total. It sees only
    what the screen shows a player: no solver routes, no sim lookahead or hidden state beyond
    what the game draws. It acts with human reaction delay and imprecision, and it chooses
    moves with a simple heuristic a first-time player could follow from the tutorial text.
    A unit it fails every attempt counts 5 attempts and is not cleared.
  - Game time is counted by the sim, not the wall clock. The novice result measures
    difficulty for the owner; nothing is tuned toward it.
- `cleared` is true, `novice.units` is 12, and `bot_seconds × 1.5 ≥ 810` (0.75 × 18 min). If it
  falls short, build the depth reserve in `contracts.md` in order until it passes with a 10%
  margin. Never lower forced durations or tool rates to change the result.
- Measured per-contract solver seconds replace the estimates in `contracts.md`.
- Captures viewed: c07 float gauge hint and the float glass in inspection; c08 round hint on an
  edge; c10 scale hint; c11 bead button hint; c12 bench mid-design; the ending ledger.

## Phase 6 — Audio, juice, legibility pass, exports and final verification
- `tools/gen_audio.py` → the ten `sfx_*` WAVs; `Sfx` autoload (bus, pool, loops for drill and
  rasp, stop-all before quit); hooks for every catalog sound.
- Juice within the art direction: stamp shake, payout count-up, dust, tumble polish, hover
  easing. No new mechanics.
- Legibility pass: re-capture the first two minutes and every mechanic introduction; fix any
  rule 1–6 violation from `art-direction.md`.
- Linux and Web exports per `environment.md`; hide Quit on Web.

**Accept:**
- `test_audio_files.gd` (reads WAV bytes, never plays): format, peak ≤ −1 dBFS, RMS within 4 dB
  of the table, loop seams ≤ 2% step, `Sfx` sound IDs == catalog.
- `./check.sh --slow` passes; `./playtime.sh` still passes its gate.
- Linux: `export/linux/loaded.x86_64 --audio-driver Dummy --display-driver wayland
  --quit-after 600` exits 0 with no `SCRIPT ERROR` / `ERROR:` lines (use the wrapper form from
  `environment.md` if it stalls on shutdown).
- Web: `node /home/daniel/projects/orchestration/tools/web-check.mjs export/web
  .orch/shots/p6_web.png` exits 0; the screenshot is viewed and shows the title without Quit.
- Final contact sheet viewed: title, c01 bench start, hover preview, inspection tally, float
  test, PAID, CAUGHT, ending.
- `idea.md` updated: status complete, owner items open.

---

## Risk register
1. **Model doesn't make each tool matter** (Phase 1). Levers in order: tool limits, β/γ, check
   tolerances, the pre-approved linear-feature fallback.
2. **A contract has no passing design, or the new tool isn't needed** (Phases 4–5). Levers:
   paid line by rule 5, favoured face, rule-3 relaxation logged in `idea.md`.
3. **Play time short of the gate** (Phase 5). Lever: the depth reserve in order. Never shorten
   forced durations to pass.
4. **3D on the Web (Compatibility) looks wrong** (Phase 0 web smoke). Levers: simpler materials
   on Web (no shadows, alpha scissor for x-ray), record in `environment.md`.
5. **Edge picking is fiddly** (Phase 2). Levers: larger pick radius, Tab cycling, highlight the
   nearest valid target.
6. **Catch-risk recompute stutters** (Phase 2). Lever: compute at most every 0.1 s and on hold
   release; cache by design hash.
7. **Solver too slow** (Phase 1). Levers: coarser steps, fewer restarts, cache model results.

## Decisions reserved for the owner
- Final title [Loaded].
- Licence [none chosen; all rights reserved until decided].
- Store copy and pricing [not needed for this build].
