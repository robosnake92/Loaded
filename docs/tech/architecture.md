# Technical Architecture — Loaded

## Stack
- **Godot 4.7.2** (4.7.2.stable verified on the dev machine; see `environment.md`), **3D bench
  with a 2D ledger UI**.
- Renderer: Forward+ on desktop; `renderer/rendering_method.web="gl_compatibility"` for the Web
  export. If Forward+ captures fail, use Compatibility on desktop too and record it here.
- **GDScript, statically typed** throughout. No addons, no GDExtension, no C#.
- Godot physics is not used for gameplay. No `RigidBody3D` anywhere.
- Target: 60 fps at 1280×720 on the dev machine; Linux x86_64 and Web (no threads) exports.

## Project layout
```
project.godot               # hand-written: 1280x720, canvas_items stretch, input actions, autoloads
check.sh                    # import + headless tests; non-zero on any failure or engine error
playtime.sh                 # solver + novice campaign, prints the JSON line (from Phase 5)
export_presets.cfg          # "Linux" and "Web" presets
assets/
  fonts/                    # Libre Baskerville, Courier Prime, OFL texts
  audio/                    # sfx_*.wav from tools/gen_audio.py
data/
  balance.tres              # every tunable number (BalanceDef)
  contract_order.json       # contract ids in play order
  contracts/<id>.json       # one file per contract
  strings.gd                # all player-facing text (class_name Strings)
scenes/
  title.tscn  bench.tscn  ending.tscn
scripts/
  model/                    # PURE: node-free, deterministic, no RNG except Inspection.roll()
    balance_def.gd          # BalanceDef Resource class for data/balance.tres
    die_geometry.gd         # faces, axes, pip sites, edges (tables from content-catalog.md)
    die_design.gd           # DieDesign: shave[6], round[12], cavities{site: {depth, fill}}, beads
    mass_props.gd           # mass, centre of mass, outer centroid, widths
    face_model.gd           # barrier model -> six probabilities
    inspection.gd           # band, catch risk (DP), physical readings and passes, seeded roll
    contract_def.gd         # ContractDef + loader with validation (errors as values)
    verdict.gd              # pure: (design, contract, rolls) -> VerdictResult
    bench_command.gd        # BenchCommand (kind, target, amount)
    bench_session.gd        # design + undo stack + rules + clock; apply(cmd) -> ApplyResult
    campaign.gd             # progress: contract index, take, attempts, set restart, seed
    bench_observation.gd    # what the screen shows (for the novice bot and tests)
  bots/
    design_search.gd        # finds a design for a contract (solver brain)
    solver_bot.gd           # design -> ordered BenchCommands
    novice_bot.gd           # observation-only heuristic
    solver_player.gd        # step-driven solver: clicks through a FlowMachine like a player
    scripted_bots.gd        # bot_fair, bot_overload
    bot_runner.gd           # bench-level run of a command list (timings, verdict, caught rate)
    campaign_runner.gd      # drives a FlowMachine headless with the solver or the novice
  view/
    die_mesh_builder.gd     # DieDesign -> ArrayMesh (SurfaceTool)
    die_view.gd             # die, pips, x-ray cavities, CoM dot, centre cross, hover glow
    picker.gd               # pointer ray -> pip site / face / edge target
    bench_camera.gd         # orbit, zoom, framing per contract
    tool_fx.gd              # drill bit, file, bead primitives and dust
    tumble.gd               # scripted tumble paths that land on a given face
    inspection_stage.gd     # hands, tray, caliper, float glass, scale animations
  ui/
    ui_style.gd             # fonts, palette constants, button factory
    odds_chart.gd           # bars, band, paid lines, floors, ghosts, tally mode
    gauges.gd               # caliper / float / scale dials
    bench_hud.gd            # take, clock, x-ray caption over the bench view
    ledger_panel.gd         # chart + risk + payout + gauges + buttons
    tool_tray.gd            # tools, material swatches, bead +/-
    paper_panel.gd          # base of the paper-card panels (buttons, wrapped text)
    contract_card.gd
    hint_layer.gd           # one anchored hint at a time: box, leader line, ring on the target
    verdict_panel.gd        # stamp, cause lines, continue button; also the set-restart notice
    ending_panel.gd         # the closing ledger page: edge and payout per contract, take, catches, Title
    title_screen.gd  settings_menu.gd  pause_menu.gd
  flow/
    bench_controller.gd     # node-free bench logic: tool, target, hold, practice roll, reset confirm
    capture_setup.gd        # bench-state flags of a capture run (--do, --hover, --hold, ...)
    cli_args.gd             # parses the user args after `--`
    bench_scene.gd          # owns BenchController; phases: card -> bench -> inspection -> verdict
    inspection_sequence.gd  # timeline of the forced sequence (durations from balance)
    flow_machine.gd         # node-free screen flow: title, card, bench, inspection, verdict, pause
    flow_host.gd            # FlowMachine + settings/save + CLI start states + bot stepping
    hint_tracker.gd         # which contract hint is showing, from triggers and dismissals
    game_settings.gd        # volume, fullscreen, x-ray default
    title_scene.gd          # title screen scene script
  autoload/
    game_flow.gd            # scene switching, Campaign + settings persistence, CLI flags
    sfx.gd                  # SFX bus, voice pool, loops
    debug_capture.gd        # --capture: screenshots of any screen/state
  tools/
    playtime.gd             # SceneTree script behind playtime.sh
    bot_report.gd           # per-contract solver/novice/fair/overload table
    calibrate.gd            # prints K0-K6 and timings
    calibration.gd          # K1-K4 designs and report, shared with tests
    solve_fixtures.gd       # best reachable edge per fixture (sets paid lines)
    mesh_sheet.gd           # dev capture scene: blank, x-ray and shaped dice values
tests/
  run_all.gd  test_case.gd  test_*.gd   # test_slow_*.gd run only with --slow
tools/
  gen_audio.py  contact_sheet.sh
```

## Core idea: the model decides, the scene shows
```
 player input / bot ──► BenchCommand ──► BenchSession.apply() ──► DieDesign (+ undo, + clock)
                                              │
                         ┌────────────────────┴───────────────────┐
                         ▼                                        ▼
                MassProps.compute(design)              FaceModel.probabilities(design, mass)
                         │                                        │
                         └──────────► Inspection ◄────────────────┘
                                     band(N,z), catch_risk(p,N,z,readings),
                                     roll(p, N, seed)  ◄── the only RNG
                                              │
                                      Verdict.result()  (pure)
                                              │
       BenchObservation (rounded, as drawn) ◄─┴─► views: DieView, OddsChart, Gauges,
                │                                  InspectionStage, Tumble (cosmetic only)
                ▼
          NoviceBot (reads only this)
```
- `scripts/model/` is pure: `RefCounted` classes, no nodes, no signals, no `randi()`. The only
  randomness is `Inspection.roll(probs, n, seed)` using a local `RandomNumberGenerator` seeded
  from the argument. Same inputs, same outputs.
- Every change to the die goes through `BenchSession.apply(cmd)`. It validates the command
  (limits, collisions, unlocked tools), updates the design, pushes undo, and adds the command's
  duration to the clock. The UI and every bot use this one entry point.
- Views read the model and never write it. Tumble animations receive the drawn face and land on
  it; they never decide anything.
- `NoviceBot` sees only `BenchObservation`: numbers rounded exactly as the screen draws them.

This split is the most important rule in the codebase.

## Data definitions

### `BalanceDef` (`scripts/model/balance_def.gd`, data in `data/balance.tres`)
```
# die
die_side_mm = 16.0;  pip_offset_mm = 4.0;  bore_diameter_mm = 2.8
body_density = 1.30;  fill_density = {fill_empty: 0.0, fill_lead: 11.34, fill_tungsten: 19.25}
# model
beta_per_mm = 1.2;  gamma_per_mm = 4.0
# tools
drill_rate_mm_s = 1.0;  drill_max_mm = 7.0;  drill_wall_mm = 0.6
pour_s = 1.5
shave_rate_mm_s = 0.02;  shave_max_mm = 0.40
round_rate_mm_s = 0.15;  round_max_mm = 1.0
bead_mass_g = 0.05;  bead_s = 2.0;  bead_max = 8
preview_step = {tool_drill: 3.0, tool_shave: 0.05, tool_round: 0.25, tool_counterweight: 1}
# checks
band_z = 3.0
caliper_min_mm = 15.70;  float_max_mm = 0.15;  scale_g = 5.325;  scale_tol_g = 0.05
# inspectors: id -> {name_key, checks[], rate_per_pt, band_z}
# timings (forced)
arrival_s = 1.5;  roll_base_s = 5.0;  roll_per_roll_s = 0.05
caliper_s = 4.0;  float_s = 5.0;  scale_s = 4.0;  verdict_s = 3.0;  set_restart_s = 3.0
# bot pacing
action_s = 0.6                       # one deliberate click/selection by the solver
novice_delay_s = [0.5, 1.0];  novice_hover_s = 0.8;  novice_hold_jitter = 0.25
novice_max_actions = 25;  novice_hover_max = 6;  novice_submit_risk = 0.12;  novice_undo_risk = 0.15
# solver
solver_max_risk = 0.08;  solver_time_budget_s = 20.0
# display
risk_amber = 0.10;  risk_red = 0.30;  shave_visual_gain = 5.0;  float_visual_deg_per_mm = 60.0
```
Gameplay code never uses literals for these.

### Contract JSON (`data/contracts/<id>.json`)
```json
{
  "id": "c06_hold",
  "inspector": "insp_machinist",
  "rolls": 100,
  "favour": [{"face": 6, "paid_line": 19.0}],
  "hold": [{"face": 1, "floor": 16.0}],
  "tools": ["tool_drill", "tool_fill", "tool_shave"],
  "new": "hold",
  "client_key": "c06_client",
  "bench_start": {"tool": "tool_drill", "face_toward_camera": 6, "pulse": []},
  "hints": [{"key": "c06_hint_1", "anchor": "hold_floor:1", "trigger": "start", "dismiss": "design_changed"}]
}
```
`ContractDef.load()` validates: known inspector, faces 1–6, favour 1–2 entries, paid line in
(16.67, 40), hold floor in (0, 40), tools from the catalog, hint anchors from the anchor list
(`pip:<site>`, `face:<n>`, `edge:<id>`, `tool:<id>`, `gauge:<check>`, `bar:<n>`,
`paid_line:<n>`, `hold_floor:<n>`, `com_dot`, `band`, `bead_button`), triggers (`start`,
`after_first:<tool>`, `crossed_paid_line`) and dismiss conditions (`hold_ended`,
`design_changed`, `dot_moved`, `timeout`). Errors are returned as values and fail tests.

## Model details

### `DieDesign`
- `shave: PackedFloat64Array[6]` (index = face − 1), `rounds: Dictionary edge_id -> radius`,
  `cavities: Dictionary site_id -> {depth: float, fill: StringName}`, `beads: int`.
- `duplicate()`, `is_equal()`, `to_dict()` / `from_dict()` (used by fixtures, captures and solver
  output). Test K5 rotates the parts instead (`MassProps.cavity_parts`, `DieGeometry.rotations()`),
  because a rotated pip layout does not map onto the site table.

### `MassProps.compute(design, balance) -> MassResult`
Implements `game-design.md` "Mass properties": mass, `com`, `centroid`, `widths`, and
`float_offset = |com − centroid|`. Cavity bores start at the shaved face plane.

### `FaceModel.probabilities(design, mass, balance) -> PackedFloat64Array[6]`
Implements the barrier model exactly as written in `game-design.md`. Uses log-sum-exp for the
soft minimum and softmax. Fallback (pre-approved if calibration fails): linear-feature softmax;
record the switch and why here.

### `Inspection`
- `band(n, z) -> Vector2i` (lo, hi).
- `pass_probability(p, n, lo, hi) -> float`: independent Poisson counts with means n·pᵢ,
  truncated to the band and convolved over the six faces, divided by P(Poisson(n) = n). This
  equals the multinomial probability exactly and stays in linear space. `approx_roll_risk` is a
  normal approximation used only inside solver search loops.
- `readings(mass, balance) -> Dictionary` and `check_passes(inspector, readings) -> Dictionary`.
- `catch_risk(p, n, inspector, readings) -> float`: 1.0 if any active check fails, else
  `1 − pass_probability`.
- `roll(p, n, seed) -> PackedInt32Array` (face per roll, 1–6) and `tally()`.
- Seed: `hash([contract_id, attempt, save_seed])`; practice rolls add `"practice", k`.

### `Verdict.result(design, contract, rolls, balance) -> VerdictResult`
Pure. Order: rolls band check → caliper → float → scale (first failure wins, `cause_*`), then
paid lines and hold floors (`verdict_unpaid` with `cause_paid_line` / `cause_hold_floor`),
else `verdict_paid` with edge and payout.

### `BenchSession`
- Holds `design`, `undo: Array[DieDesign]`, `clock_s: float`, the contract and unlocked tools.
- `apply(cmd: BenchCommand) -> ApplyResult {ok, clipped_amount, reason, duration_s}`.
  Kinds: `drill(site, to_depth)`, `fill(site, material)`, `shave(face, to_amount)`,
  `round(edge, to_radius)`, `bead_add`, `bead_remove`, `undo`, `reset`.
  Holds from the UI send growing targets each frame and close the undo group on release; a bot
  sends the final target once. Duration = |Δ| / rate (pours and beads fixed); undo and reset
  cost 0.
- Drill collisions: the new bore's axis segment must stay ≥ `bore_diameter + drill_wall` from
  every other bore's axis segment; the depth is clipped to the largest legal value and
  `reason = "collision:<site>"`.
- `preview(cmd) -> PackedFloat64Array`: probabilities after the command, without applying it.

### Game clock
- `Campaign.clock_s` is game time. In play it advances by the real frame delta on every screen
  between pressing Start and the ending (pause menu excluded). Bots advance it by command
  durations, `action_s` per deliberate action, novice delays, and the fixed forced durations
  (arrival, inspection parts, verdict, set restart). The forced durations come from `balance.tres`
  in both cases, so play and bot time agree on what the game forces.

### `Campaign`
- Contract index, take, per-contract payout and edge, attempts per contract, times caught,
  `save_seed`. Caught: forfeit the payouts of the current inspector's cleared contracts and set
  the index to the set's first contract. Unpaid: same contract, design kept. Paid: next index;
  after the last → complete.
- `to_config()` / `from_config()` for `user://save.cfg`. Never written in headless, capture or
  bot runs.

## Bots

### `DesignSearch` (solver brain)
- Space: drill depth per site (0.5 mm steps), fill per drilled site, shave per face (0.05 mm),
  round per edge (0.125 mm), beads (0–8), restricted to the contract's tools.
- Objective: maximise payout subject to every active check passing, every paid line and hold
  floor met, and catch risk ≤ `solver_max_risk`; tie-break on fewer commands.
- Method: seeded multi-start greedy coordinate ascent using a fast normal-approximation risk
  filter; exact DP risk confirms each accepted step's final design. If the exact risk exceeds
  the limit, back off the last step. Budget `solver_time_budget_s` per contract headless.
- Also answers "best reachable probability for face f at risk ≤ r with these tools" for the
  authoring rules in `contracts.md`.

### `SolverBot`
Turns a design into commands in a fixed order (drills, fills, shaves, rounds, beads), each
charged `action_s` + its duration, then submits. It never practice-rolls, hovers or undoes.
If caught (seeded bad luck), it plays the restarted set like any player.

### `NoviceBot`
Reads only `BenchObservation`. Rules a first-time player could take from the hints:
1. For each favoured face F, candidates: drill sites on F ("hollow side lands up"); tungsten fill
   on sites of opposite(F) after drilling them ("heavy side lands down"); shave F ("a flat raises
   its pair"); round edges around F; add a bead when the scale reads under its range.
2. Hover up to `novice_hover_max` candidates (each costs `novice_hover_s`), reading the preview
   ghost bars; pick the one that raises the favoured bars most while keeping visible gauges in
   range and hold bars above floors.
3. Apply it with the hold scaled by U(1 − jitter, 1 + jitter); every action costs a reaction
   delay in `novice_delay_s`.
4. Undo the last action if a gauge turns red, a hold bar drops under its floor, or the shown risk
   exceeds `novice_undo_risk`.
5. Submit when every favoured bar is at or above its paid line and the shown risk ≤
   `novice_submit_risk`, or after `novice_max_actions`, or when no candidate improves.
Noise is seeded by (contract, attempt, save seed). It never calls `DesignSearch`, `FaceModel` or
`Inspection` directly.

### Scripted bots
`bot_fair` submits the blank. `bot_overload` drills every pip of opposite(F) for the first
favoured face F to max depth and fills them with tungsten (ignoring collisions it clips on).

## Bench controller and scene
- `BenchController` (`scripts/flow/`, node-free, no signals; `revision` counts visible changes) owns the
  `BenchSession` and everything the pointer and keyboard do to it: tool and fill material, hovered or
  Tab-selected target, hold-to-apply (`hold_begin` / `tick` / `hold_end`), bead buttons, undo, the
  two-step reset (`reset_request` arms for `reset_confirm_s`, the second call resets), x-ray, practice
  roll and submit. `handle_action(action, pressed)` is the single route for input actions, so tests
  drive the bench exactly as the keyboard does. `tick(delta)` advances the display clock (real frame
  time) and the active hold; `session.clock_s` keeps the bot-style clock (command durations).
- A hold sends a growing absolute target each frame (`current + rate x delta`) inside one undo group.
  A `limit`, `collision:<site>` or `site_filled` result stalls the hold, flags the target as blocked
  (red glow) and sets the status line; moving the pointer to another target clears it.
- `observe()` returns a `BenchObservation`: bar percents, band (percent and rolls), paid lines,
  floors, gauges (reading rounded as drawn, pass range, OVER / UNDER / SHORT flag, a failing gauge
  never displays inside its range), catch risk text and colour level, edge points, payout, take,
  warning line, hover ghost bars with arrows, and the practice tally. It holds no design, seed or
  unrounded probability.
- Practice roll: `Inspection.roll` with `inspection_seed(contract, attempt, save_seed, k)` (k counts
  practice rolls), revealed at an even rate over the inspection's roll-phase duration, held for
  `practice_linger_s`, then the chart returns to live odds. Any change to the die ends it.
- `bench_scene.gd` builds the 3D bench, forwards pointer events (hover pick, hold, RMB orbit, wheel
  zoom) and key actions to the controller, and redraws the views when `revision` changes.
  `DebugCapture` still owns `--capture`; `CaptureSetup` applies the bench-state flags.

## Flow, screens and bots
- `FlowMachine` (`scripts/flow/`, node-free) is the single owner of where the player is: states
  `TITLE`, `SETTINGS`, `CARD`, `BENCH`, `INSPECTION`, `VERDICT`, `RESTART`, `PAUSE`, `ENDING`. It holds the
  `Campaign`, the current `ContractDef`, the `BenchController` (a fresh one per contract card; an unpaid
  verdict returns to the same controller, so the die is kept), the `HintTracker`, the `InspectionSequence`
  and the `Verdict.Result`. `tick(dt)` advances `campaign.clock_s` in every state except title, settings and
  pause. `handle_action` routes `confirm` (the screen's primary button), `pause` (Esc) and, on the bench,
  every bench action. Esc from any playing state opens the pause menu (Resume, Restart contract, Settings,
  Title); Esc inside it or the settings returns; no state lacks a way back to the bench or the title.
- `submit()` draws the inspection rolls with `Inspection.inspection_seed(contract, attempt, save_seed)`,
  computes the verdict at once, records it in the `Campaign` (`Campaign.record`) and requests a save, then
  builds the `InspectionSequence`; the sequence and verdict panel only show the result, so leaving through
  the pause menu (Restart contract, Title) cannot dodge it. A caught
  verdict goes `VERDICT -> RESTART (set_restart_s) -> CARD` of the set's first contract.
- A contract whose data file is missing shows a locked card (Accept is disabled; the only way on is the
  menu). `data/contract_order.json` lists all 12 ids; `Campaign.PLANNED_INSPECTORS` supplies the inspector of
  a contract that has no file yet, so sets are known.
- `InspectionSequence`: parts `rolls`, then each active check in order, ending at the first failing check
  (or straight after a failed roll phase). `rolls_shown()` counts up evenly across the roll phase. N = 30
  lasts 6.5 s; the verdict stamp holds Continue for `verdict_s` more.
- `FlowHost` wraps a `FlowMachine` with settings, the save (`user://save.cfg`, never written in headless,
  capture, bot or progress runs) and the CLI start states; the `GameFlow` autoload owns one and the scenes
  (`title.tscn`, `bench.tscn`) render from it and call `host.advance(delta)`. `bench_scene.gd` shows the card,
  verdict, pause and settings panels over the bench, rebuilds its tray when the flow hands it a new
  controller, and plays the stage during inspections and practice rolls. Scripts under test must not name
  the `GameFlow` autoload (the test runner compiles them before autoloads exist); scenes reach it with
  `get_node_or_null("/root/GameFlow")` and tests assign `scene.host` before adding the scene.
- `InspectionStage` (3D, in the bench viewport): a brass-edged tray, two abstract hands that throw, three dice
  on `Tumble` paths that land exactly on the drawn faces (`Tumble.rest_basis`), the caliper jaws closing on
  each axis, a glass of salt water in which the die leans by `float_visual_deg_per_mm` x the off-centre
  reading toward its heavy side, and a pan scale with a needle. The bench camera pulls back while it plays.
  A practice roll plays the same roll phase on the stage (`show_rolls`) for its roll-phase time.
- `HintTracker` shows at most one hint at a time. A hint appears when its trigger holds (`start`,
  `after_first:<tool>` once the tool has changed the die, `crossed_paid_line`), a later hint replaces an
  earlier active one, and it fades on its dismissal (`hold_ended`, `design_changed`, `dot_moved` by 0.1 mm,
  `timeout` after 8 s). `bench_scene.anchor_position` turns an anchor (`pip:`, `face:`, `edge:`, `com_dot`,
  `tool:`, `bead_button`, `gauge:`, `bar:`, `paid_line:`, `hold_floor:`, `band`) into a screen point.
- `SolverPlayer` and `NoviceBot` are step-driven (`step(flow, dt)`; the caller ticks the flow afterwards), so
  the same code plays headless (`CampaignRunner`) and windowed (`--bot`). The solver searches once per
  contract, then clicks through every command (`action_s` plus its duration) and submits. The novice works
  through the controller's pointer and button calls and reads only `BenchObservation`, the tool tray and the
  die's visible targets.

## Views
- `DieMeshBuilder` rebuilds an `ArrayMesh` from `DieDesign` on change (target ≤ 2 ms). The view
  scale is 1 unit = 1 cm.
- `DieView` draws the die, x-ray cavities (flat colour by fill), the centre cross, the weight dot
  (its offset from the cross drawn `com_visual_gain` times larger, capped at 6 mm, and joined by a line
  when the real offset exceeds 0.05 mm), the amber hover glow (red when blocked) and pulsing targets.
  The body material is double-sided: the mesh winding is not consistent. The felt sits 0.03 cm under the
  die; coplanar with the die's bottom face it z-fights through the x-ray body.
- `Picker`: ray from the camera; with the drill or fill tool active the nearest pip site within
  2 mm of the hit wins; with shave the hit face; with round the nearest edge within 3 mm.
  Tab / Shift+Tab cycle through the active tool's targets in catalog order.
- `OddsChart` draws from a `BenchObservation`, so what the novice reads is what the player sees.
- `InspectionSequence` is a timeline with the forced durations; `InspectionStage` and `Tumble`
  animate it. During tally, results arrive in the drawn order at an even rate over the roll
  phase.

## Progress and persistence
`GameFlow` loads `user://save.cfg` at start and writes it after each verdict and settings
change. Flags that suppress writes: `--headless` runs, `--capture`, `--bot`, `--progress`.
Settings: master volume, fullscreen (desktop only), x-ray default.

## Performance budgets (measured in Phase 1)
Measured with `scripts/tools/calibrate.gd` and `scenes/mesh_sheet.tscn` on the dev machine:
| Operation | Budget | Measured |
|---|---|---|
| `MassProps` + `FaceModel` | ≤ 0.5 ms | 0.04 ms |
| `catch_risk` at N = 300 | ≤ 10 ms | 0.6 ms (exact, band 31–69) |
| `DieMeshBuilder` | ≤ 2 ms | 0.8 ms |
| `DesignSearch` per contract | ≤ 20 s headless | 0.6–2.0 s (fixtures) |
| `playtime.sh` total | ≤ 10 min | ~15 s |

## Verification tooling
- **Headless tests:** `tests/run_all.gd` discovers `tests/test_*.gd` (skips `test_slow_*`
  unless `--slow`; `--only <name>` filters). `./check.sh` runs the import twice (the first
  registers classes), then the tests, and exits non-zero on a failing test or any
  `SCRIPT ERROR`, `Parse Error`, `ERROR:` or `Failed to load script` line. Pattern from the
  owner's Hump Yard project. Run before every commit. CI runs it on a stock Ubuntu runner, so it
  stays headless and uses only Godot, bash and Python's standard library, with no paths outside
  the repo.
- **Capture tool:** `DebugCapture` autoload, windowed runs only:
  `godot --audio-driver Dummy --display-driver wayland -- --capture <out.png> [--contract <id>]
  [--design <json path>] [--screen title|card|bench|inspection|verdict|ending] [--at <s>]
  [--tool <id>] [--hover <target>] [--xray on|off] [--progress <n>] [--frames <n>]`.
  Bench-state flags (`CaptureSetup`): `--do "drill:pip_6_1:4,fill:pip_6_1:fill_lead,shave:face_2:0.2,
  round:edge_2_3:1,bead:2,undo"` applies commands, `--hold <target>` starts a held tool, `--hover
  <target>`, `--bead-hover 1|-1`, `--material <id>`, `--practice [<nth roll>]`, `--advance <s>`
  (ticks the controller), `--camera yaw,pitch,distance_cm`, and `--do hold:<target>:<seconds>[:<tool>]` (a real
  hold, so the tool's use counts for hints). Screens: `--screen title` (default without `--contract`), `card`,
  `bench` (default with `--contract`; arrival skipped), `inspection --at <s>` (submitted, then advanced `s`
  seconds), `verdict` (advanced past the stamp time), `restart`, `pause`. `--seed <n>` sets the save seed (and
  with it the inspection rolls), `--attempt <n>` sets the attempt number. `--every <s> --until <s>` writes
  numbered captures at real-time intervals instead of one.
  It counts frames in `_process`, saves the viewport texture, and quits. Claude views PNGs with
  Read. `tools/contact_sheet.sh` tiles PNGs with ImageMagick.
- **Autoplay:** `-- --bot solver|novice --contract <id> [--fast <k>]` plays windowed for visual checks, starting
  on the contract card, with the save untouched. Combine with `--capture <base>.png --every 10 --until 120`
  to watch the first two minutes.
- **Bot report:** `godot --headless --audio-driver Dummy -s scripts/tools/bot_report.gd` prints a
  per-contract table: solver design, edge, risk, payout, seconds; novice attempts; fair payout;
  overload caught rate vs displayed risk.
- **Calibration:** `scripts/tools/calibrate.gd` prints K0–K6.

### `./playtime.sh` contract
`./playtime.sh` (git-tracked, executable) runs headless with `--audio-driver Dummy`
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

In this game a content unit is a contract. The solver runs a fresh `Campaign` from contract 1
through the ending; `bot_seconds` is `Campaign.clock_s` at the ending. A novice unit is cleared
when the contract is paid; unpaid and caught both count as failed attempts.

## Conventions
- Typed GDScript, `class_name` for shared types, signals for node-to-node communication in
  views; the model has no signals.
- Data in Resources and JSON; IDs match `content-catalog.md` exactly.
- JSON parsed with `JSON.new().parse()` and checked (never `JSON.parse_string`); numbers converted
  with `int()` where used as indices.
- Comments only for constraints the code can't express. Never reference docs, phases or
  milestones in code.
- Player-facing strings in `data/strings.gd`. Quit buttons hidden when `OS.has_feature("web")`.
