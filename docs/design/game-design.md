# Game Design Document — Loaded (working title)

## One-line pitch
You make crooked dice for a casino, and the inspector rolls every die a hundred times, so each
die has to cheat just enough to pass.

## Design pillars
1. **Everything you must judge is on screen.** The die's true face odds are a live bar chart
   that moves while you sculpt. The inspector's tolerance is a shaded band on that chart. The
   chance of getting caught is a plain percentage. Every physical check is a gauge with its
   limit drawn on it. The player never computes anything, and no p-value, chi-square or formula
   is ever shown.
2. **The die is a physical object.** You change only its mass and shape: drill and fill cavities
   under the pips, shave a face, round an edge, seat a counterweight. The pips never change. Bias
   comes from where the centre of mass sits and how stable each resting face is.
3. **Outcomes are computed, never simulated.** A deterministic analytic model turns the die's
   design into six face probabilities. Rolls are drawn from those probabilities with a seeded
   RNG. Tumble animations are cosmetic and always land on the drawn face. This makes hundreds of
   rolls instant and every result reproducible.
4. **One new thing at a time, taught by doing.** Each contract adds at most one new tool, check or
   constraint. Its card says what to do in one line, the screen shows where to do it, and the bars
   show the effect while you do it.
5. **Hard but fair.** The inspector's roll is random, so the risk is stated before you submit.
   Every failure names its cause on screen (which bar left the band, which gauge read over its
   limit). Getting caught costs the current inspector's set, never the whole game.

## What this game is NOT
- Not a roll-time skill game. No steering, timing or nudging dice while they tumble; all play
  happens on the workbench.
- Not a face-swapping or combo game. No pip editing, scoring combos, decks or relics.
- Not a physics toy. Godot's rigid bodies never decide a roll.
- Not an economy game. Money is the score; there is no shop or upgrade tree.
- Not a story game. One-line contract cards and an ending ledger; no characters beyond abstract
  inspector hands.

## Genre neighbours
- **Rig the Dice (itch.io):** steer weighted dice mid-roll while a suspicion meter fills. We take
  nothing from its real-time play; our tension is the sample size of a detector.
- **Loaded Dice / Load Roll Die / Loaded Bones roguelikes:** swap faces and build combos. We never
  touch the faces.
- **Opus Magnum / workbench puzzle games:** a design bench, an exact simulation and a verdict. We
  share the "build, test, submit" rhythm, with risk instead of optimisation histograms.

---

## Structure

| Timescale | What happens | Success | Failure | Carries over |
|---|---|---|---|---|
| Moment (1–10 s) | Hold a tool on a pip, face or edge; the bars, centre-of-mass dot and gauges move live | Favoured bars rise past the paid line | A gauge crosses its limit (shown red) | Undo always available |
| Contract (~1.5 min) | Read card → sculpt → optional practice roll → submit → inspection sequence → verdict | **Paid**: passes inspection and meets the paid lines | **Unpaid**: passes but misses a paid line or hold floor → die comes back, retry. **Caught**: fails a check → set restarts | Payout added to the take |
| Inspector set (3 contracts) | The same inspector judges three contracts with rising roll counts | All three paid | Caught on any → the set's take is forfeited and the set restarts at its first contract | The take from earlier sets |
| Game (12 contracts, ~18–22 min) | Four inspectors, each adding one detection method | Contract 12 paid → ending ledger | None beyond the set restart; the game cannot be lost outright | Save file |

There is no game-over. The worst outcome is replaying the current set of three contracts.

### Contract flow
1. **Card.** The contract card shows the client line, the favoured face(s) with their paid line,
   any hold face with its floor, the inspector, his roll count and his checks, and the rate per
   point of edge. The new tool or check for this contract is highlighted. `Accept` (or Enter).
2. **Bench.** A fresh blank die arrives (1.5 s, tunable). The player sculpts. The right panel
   shows the live chart, gauges, catch risk and the payout if it passes. Undo and Reset are free.
3. **Practice roll** (optional). Rolls the die N times (the inspector's N) into the chart against
   the band, with the same animation as the inspection, without consequence. Each practice roll
   uses a new seed.
4. **Submit.** If the catch risk is 100% (a gauge is over its limit) or a paid line is missed,
   the submit button shows a warning line, but submitting is always allowed.
5. **Inspection sequence** (fixed length, not skippable): roll phase (tally bars climb inside the
   band), then each physical check in order caliper → float → scale. The first failing check
   stops the sequence and stamps CAUGHT on the cause.
6. **Verdict.**
   - **Paid:** stamp, payout counts up into the take. `Next contract`.
   - **Unpaid:** "Passed the inspector, but the client wanted more" with the failing paid line or
     hold floor highlighted on the chart. `Back to the bench` returns the same die with its
     design intact.
   - **Caught:** the cause is shown (the bar outside the band, or the gauge over its limit). The
     set's take is forfeited. `Start the set again` goes to the set's first contract card.

## Controls (mouse + keyboard; no gamepad)
| Action | Mouse | Keyboard | Input action |
|---|---|---|---|
| Apply tool (hold) | Hold LMB on a target | Hold Space on the highlighted target | `apply_tool` |
| Orbit the die | Drag with RMB | A / D yaw, W / S pitch | `orbit_left`, `orbit_right`, `orbit_up`, `orbit_down` |
| Zoom | Wheel | `+` / `-` | `zoom_in`, `zoom_out` |
| Next / previous target | — | Tab / Shift+Tab | `target_next`, `target_prev` |
| Select tool | Click tool in tray | 1–5 | `tool_1` … `tool_5` |
| Cycle fill material; with the bead tool, remove / add a bead | Click swatch; + / - bead buttons | Q / E | `material_prev`, `material_next` |
| Undo | Undo button | Ctrl+Z or Z | `undo` |
| Reset die | Reset button (press twice) | R (press twice within 3 s) | `reset_die` |
| X-ray view | Toggle button | X | `toggle_xray` |
| Practice roll | Button | T | `practice_roll` |
| Submit / Accept / Continue | Button | Enter | `confirm` |
| Pause menu / back | — | Esc | `pause` |

Bench behaviour: with a pointer target selected a hold applies the tool at its rate; a limit or a
collision stops the hold, flags the target red and shows the reason under the tray. Reset confirms
by arming on the first press (the button reads "Press R again") and resetting on the second; it
expires after `reset_confirm_s`. A practice roll fills the chart over the inspection's roll-phase
time, stays up `practice_linger_s`, and ends early when the die changes. Submit on the bench shows the
verdict line only; the inspection sequence replaces it later.

Gamepad is not supported: precise picking of pips and edges is a pointer task. The Web build uses
the same scheme.

## The die

### Geometry (decided)
- A cube, side 16.00 mm (tunable `die_side_mm`), sharp-edged like a casino die. Model coordinates
  in mm with the origin at the blank's centre.
- Faces and outward normals: `face_1` +Y, `face_6` −Y, `face_2` +X, `face_5` −X, `face_3` +Z,
  `face_4` −Z. Opposite faces sum to 7.
- "Face *u* comes up" means the die rests on the opposite face.
- Pips sit at offsets of `pip_offset_mm` (4.0, tunable) from the face centre in standard layouts.
  Each pip is a drill site. 21 sites, IDs in `content-catalog.md`.
- 12 edges, each joining two adjacent faces, IDs in `content-catalog.md`.

### Tools (decided; numbers tunable)
| Tool | Target | Effect | Rate / step | Limits |
|---|---|---|---|---|
| `tool_drill` | a pip site | Bores a cylinder (diameter 2.8 mm) straight in from under the pip; depth grows while held | 1.0 mm/s | Depth 0–7.0 mm. Stops when the bore would come within 0.6 mm of another cavity (the blocking cavity flashes red, line: "The drill stops: another cavity is too close."). A filled cavity cannot be drilled deeper (`site_filled`); it can be refilled with another material |
| `tool_fill` | a drilled site | Fills the whole cavity with the selected material: `fill_empty`, `fill_lead`, `fill_tungsten` | 1.5 s pour per click | Only drilled sites |
| `tool_shave` | a face | Sands the face flat, moving its plane inward while held | 0.02 mm/s | 0–0.40 mm per face |
| `tool_round` | an edge | Rounds the edge to a radius that grows while held | 0.15 mm/s | Radius 0–1.0 mm |
| `tool_counterweight` | the die (button +/−) | Seats or removes one tungsten bead at the die's centre | 2.0 s per bead | 0–8 beads of 0.05 g |

Every hold or click is one undo step. Holds can stop anywhere; amounts are continuous and shown
to 0.1 mm / 0.01 mm / 0.05 g. A tool whose limit is reached stops and shows the limit line.

Cavities are sealed under pip paint, so drilled sites look unchanged in normal view. X-ray view
shows the die translucent with cavities coloured by fill, the centre-of-mass dot and the
geometric-centre cross.

### Mass properties (decided model)
- Body density 1.30 g/cm³ (cellulose acetate; tunable). Blank mass = 5.325 g.
- Shaving face *f* by *s* moves that face plane inward by *s*. The outer shape stays a box with
  half-extents `8 − shave` on each side.
- Rounding the edge between faces *a* and *b* to radius ρ removes `(1 − π/4)·ρ²·L` of body (L =
  edge length) whose centroid sits `0.2234·ρ` in from the sharp corner along both face normals,
  centred along the edge. Overlap at corners is ignored.
- A cavity is a cylinder of radius 1.4 mm and depth *d* from its face plane, centroid at depth
  `d/2`. It removes body and adds its fill (`fill_empty` 0, `fill_lead` 11.34, `fill_tungsten`
  19.25 g/cm³).
- Beads add 0.05 g each at the origin.
- Outputs: total mass *M*, centre of mass **c**, geometric centroid **g** of the outer shape
  (cavities and fills ignored, because buoyancy and the caliper see only the outside), and the
  three face-to-face widths.

### Face probabilities — the barrier model (decided form; constants tunable)
For each up face *u*, the die rests on face *o* = opposite(*u*), whose normal is axis *k* with
sign σ and whose plane sits at half-extent *h_o*.
1. Resting height of the centre of mass: `h_rest = h_o − σ·c_k`.
2. For each of the four edges between *o* and a neighbour *n* (axis *j*, sign τ, half-extent
   *h_n*, edge radius ρ): the tipping pivot is the rounding axis at
   `P = (σ·(h_o − ρ), τ·(h_n − ρ))` in the (*k*, *j*) plane. The edge barrier is
   `B = |P − (c_k, c_j)| + ρ − h_rest`: how far the centre of mass must rise to tip over that
   edge.
3. Stability of the rest: `S_u = −(1/γ)·ln(¼·Σ_edges exp(−γ·B))`, a soft minimum of the four
   barriers.
4. Probabilities: `p_u = exp(β·S_u) / Σ_v exp(β·S_v)`.

Starting constants: β = 1.2 per mm, γ = 4.0 per mm (both in `balance.tres`). A fair blank gives
exactly 1/6 on every face. Moving mass toward a face makes the opposite face come up more; a flat
makes its face pair come up more; rounding the edges around a face makes that face come up more
and its opposite less. The player never sees this section: they see the bars move.

**Calibration targets** (Phase 1 tunes β, γ and tool limits until all hold; record the values in
the balance notes):
| Case | Design | Target |
|---|---|---|
| K0 fair | blank | every p = 1/6 within 1e-9 |
| K1 drill | all six pips of `face_6` at max depth, empty | p6 in [18.5, 20.5] % |
| K2 fill | K1 plus `pip_1_1` at max depth filled with tungsten | p6 in [24, 32] % |
| K3 flat | `face_1` shaved to the caliper limit (0.30 mm) | p1 + p6 − 33.33 in [2.0, 4.0] pts |
| K4 round | the four edges around `face_2` at max radius | p2 − 16.67 in [1.5, 4.5] pts |
| K5 symmetry | any design rotated by a cube symmetry | probabilities permuted the same way, within 1e-9 |
| K6 monotone | drilling any `face_6` pip deeper (others fixed, no collision) | p6 never decreases |

### Edge, paid lines and payout
- A contract **favours** one or two faces. Each favoured face has a **paid line** (a probability,
  e.g. 19.0%). A contract may also name a **hold** face with a **floor** (e.g. 1 must stay at or
  above 16.0%).
- A line is met when the probability **as the chart draws it** (rounded to 0.1 pt) reaches it, so a bar
  that reads 18.0% against an 18.0% line is paid. What is drawn is what is judged.
- **Edge** = Σ over favoured faces of (p_f − 1/6), in percentage points, from the true model
  probabilities.
- **Payout** = rate × edge, rounded to the nearest dollar, if every favoured face is at or above
  its paid line and every hold face at or above its floor; otherwise $0 (unpaid). Rates by
  inspector: $50, $80, $120, $200 per point (tunable).
- Money is the score. The **take** is the sum of payouts of cleared contracts. It is shown on the
  bench header and in the ending ledger. It buys nothing.

## The inspector

### Roll check (decided)
- The inspector rolls the die N times (N from the contract). Each roll is drawn from the model
  probabilities with a seeded RNG.
- **Band:** for each face, the allowed count range is
  `lo = max(0, ceil(N/6 − z·√(N·5/36)))`, `hi = floor(N/6 + z·√(N·5/36))`, z = 3.0 (tunable per
  inspector). The chart draws this range as a shaded band in percent (`lo/N` to `hi/N`).
- The die is **caught** if any face's count falls outside its band. This is exactly what the band
  shows: what is drawn is what is checked.
- A fair die is caught 1.2–2.3% of the time at the planned roll counts. The catch-risk readout
  shows this honestly for an unmodified die.

### Physical checks (decided; limits tunable)
| Check | Inspectors | Reading | Pass if |
|---|---|---|---|
| `check_caliper` | 2, 3, 4 | the three face-to-face widths | every width ≥ 16.00 − 0.30 mm (15.70) |
| `check_float` | 3, 4 | off-centre distance \|**c** − **g**\| in mm | ≤ 0.15 mm |
| `check_scale` | 4 | total mass in g | within 5.325 ± 0.05 g |

All gauges are shown live on the bench for the checks the current inspector uses, with the
pass range drawn on each gauge. Gauges for checks the inspector does not use are hidden.

### Catch risk (decided)
- If any active gauge is outside its pass range: **100%**, and the gauge is red.
- Otherwise: `1 − P(every face count inside its band)` for the model probabilities and N,
  computed exactly by dynamic programming over the multinomial in log space.
- Display: whole percent; "under 1%" below 0.5%; "over 99%" above 99.5% when no gauge fails.
  Colour: ink below 10%, amber 10–30%, red above 30% (tunable).
- Inspection seed: hash of (contract id, attempt number, save seed). Identical seeds give
  identical rolls.

### Inspection sequence timing (forced, not skippable; tunable)
| Part | Duration |
|---|---|
| Die arrival on the bench | 1.5 s |
| Roll phase | 5.0 + 0.05·N s |
| `check_caliper` | 4.0 s |
| `check_float` | 5.0 s |
| `check_scale` | 4.0 s |
| Verdict stamp and count-up | 3.0 s before Continue is enabled |
| Set restart notice | 3.0 s |

The sequence stops at the first failing check, so getting caught is quicker than passing.

## Onboarding (decided)
- Each contract's card names the new thing in one line. On the bench, the new tool is
  pre-selected, its valid targets pulse, and a one-line hint sits next to the target, not on a
  card. Hints are in `contracts.md`.
- **Hover preview:** with a tool selected, hovering a target draws ghost bars on the chart showing
  the probabilities after one step (+3 mm drill, the selected fill, +0.05 mm shave, +0.25 mm
  round, +1 bead), with a small up/down arrow on each bar that would move by 0.1 pt or more. This
  teaches every tool by showing, never by rule text.
- The centre-of-mass dot and centre cross are visible from contract 1 (x-ray on by default).
- A new check is introduced with its gauge highlighted and a hint line pointing at the limit
  marker.
- Every failure shows its cause in the world and on the chart: the out-of-band bar is red with
  its count, the failing gauge needle sits in the red with its reading, a missed paid line is a
  red marker on that bar.

## Economy (defaults, all tunable)
- Rates: $50 / $80 / $120 / $200 per point of edge for inspectors 1–4.
- Caught forfeits the take from the current set's cleared contracts.
- Nothing to buy.

## Targets / difficulty curve
- Roll counts climb 30 → 300 across the game, which narrows the band; later inspectors add
  checks that rule out the easy ways to hide bias. Contract numbers are in `contracts.md`.
- Paid lines follow the authoring rules in `contracts.md`: every contract has a design that
  meets its paid lines with a catch risk at or under 8%, found by the solver.

## Progress and saving
- Linear: contracts unlock in order. No replay of cleared contracts.
- Save after every verdict: current contract index, take, per-contract payout, attempt numbers,
  times caught, save seed, settings. `user://save.cfg` (ConfigFile).
- Title: Continue (if a save exists), New game (confirms if a save exists), Settings, Quit
  (hidden on the Web build).
- Ending (after contract 12 is paid): the ledger page lists every contract with its edge and
  payout, the total take and the times caught, then Title.

## Theme
A back-room workshop that makes gaffed dice for a casino. The client is "the house"; inspectors
are abstract hands and a ledger, named only by role (the Floor Man, the Machinist, the Chemist,
the Commissioner). Systems never depend on theme text.

---

## Risks
1. **The model may not make each tool matter.** If flats or rounding are too weak or too strong
   against mass, a single tool dominates. Phase 1 calibrates against K0–K6 and the solver checks
   each contract archetype needs its intended tool. Lever: tool limits, β, γ, then the fallback
   linear model.
2. **Legibility of 0.1 mm changes.** Shaving amounts are invisible at true scale. The die view
   exaggerates shaving ×5 (tunable) and every change shows on the chart and gauges.
3. **Play time.** A solver that knows the answer is fast. Contract count, forced tool rates and
   inspection length are budgeted in `contracts.md`; the depth reserve covers a shortfall.
4. **Edge picking on a 3D die** may be fiddly. Picking snaps to the nearest valid target of the
   active tool (pips within 2 mm, edges within 3 mm of the hit point), and Tab cycles targets.
5. **Catch-risk computation cost** at N = 300 is ~7 ms in GDScript (probed). It is recomputed at
   most every 0.1 s during a hold.

## Open questions (build uses the default in brackets)
- X-ray view on by default? [On, for all contracts.]
- Practice roll count? [The inspector's N.]
- Replay cleared contracts for a better payout? [No.]
- Show the edge in points or only dollars? [Both: "+2.4 pts → $120".]

## Balance notes
Record each tuning change to `data/balance.tres` and the contract JSON files here, with its date
and the data behind it.

### 2026-12-08 — Phase 1 calibration
The starting constants (β = 1.2, γ = 4.0, tool limits as in the tools table) already meet every
calibration target, so no constant changed and the linear-feature fallback was not needed.
`godot --headless --audio-driver Dummy -s scripts/tools/calibrate.gd` prints:
| Case | Result | Target |
|---|---|---|
| K0 fair | max \|p − 1/6\| = 0 | within 1e-9 |
| K1 drill | p6 = 19.19 % | 18.5–20.5 % |
| K2 fill | p6 = 27.97 % | 24–32 % |
| K3 flat | p1 + p6 gain = 2.79 pts | 2.0–4.0 pts |
| K4 round | p2 gain = 4.07 pts | 1.5–4.5 pts |
K5 (24 rotations of 5 random designs, cavities included) and K6 (every `face_6` pip in 0.5 mm
steps, with the other pips empty and at 3.5 mm) hold in `tests/test_model.gd`. K4 sits close to
the top of its range: rounding is strong. Revisit if Phase 4 finds `c08_corners` too easy.

Drill collisions use the solid distance between bores (axis distance minus both radii for crossing
bores, lateral and end gaps for parallel ones). Facing bores on opposite faces may meet to a 2 mm
web (7 mm + 7 mm), which the rule allows.

### 2026-12-08 — Fixture paid lines (rule 5)
The solver's best edge at risk ≤ 8 % with no paid line, minus 1.5 pts, rounded down to 0.5 %:
| Fixture | Best (solver) | Paid line |
|---|---|---|
| `c00_test_rolls` | p6 = 23.95 % (risk 7.6 %) | 6 ≥ 22.0 % |
| `c00_test_caliper` | p1 = 19.95 %, p6 = 20.24 % (risk 8.0 %) | 1 ≥ 18.0 %, 6 ≥ 18.0 % |
| `c00_test_float` | p3 = 20.55 % (risk 7.7 %) | 3 ≥ 19.0 % |
| `c00_test_scale` | p4 = 19.70 % (risk 7.8 %) | 4 ≥ 18.0 % |
The fixtures are not shipped; the real contracts' lines get the same treatment in Phases 4–5.
Solve times are 0.6–2.0 s per fixture against the 20 s budget.

### 2026-12-08 — Drill preview step
A single 1 mm drill step moves a face by 0.07 pts (0.29 pts at the full 7 mm), which rounds away on
the chart: the hover ghost looked identical to the live bar and drew no arrow, so the first tool
taught nothing on hover. `preview_step` for `tool_drill` is now 3.0 mm (0.18 pts, a visible ghost and
an arrow). Shave (0.05 mm) and round (0.25 mm) steps already move a bar by more than 0.1 pt.

### 2026-12-08 — Lines judged on the drawn percent
The first novice-bot runs on `c01_sixes` showed a bar reading "18.0%" against an 18.0% paid line that
the verdict still called unpaid (the true value was 17.96%). `Verdict.meets` now judges paid lines and
hold floors on the probability rounded to 0.1 pt, as the chart draws it; payout and edge still use the
exact probabilities. The solver's search stays stricter (it requires the unrounded value).

### 2026-12-08 — Contracts 1–6: paid lines (rule 5) and bot table
`scripts/tools/contract_lines.gd` prints the solver's best reachable probability at risk ≤ 8% with
the contract's tools and without its new tool. Rule 5 lines (best − 1.5, rounded down to 0.5):
| Contract | Best (all tools) | Best without new tool | Paid line set | Was |
|---|---|---|---|---|
| `c02_ones` | face 1 23.60 | 18.49 | 22.0 | 20.0 |
| `c03_fives` | face 5 23.93 | n/a | 22.0 | 21.0 |
| `c04_caliper` | face 4 22.65 | n/a | 21.0 | 20.0 |
| `c05_pair` | 1 and 6 both 18.0 (common level) | none above 16.7 | 17.7 | 17.5 |
| `c06_hold` | face 6 21.31 with ones at 16.09 | n/a | 19.5 | 19.0 |
- `c05_pair`: rule 5 gives 16.5, under rule 2's floor of 17.67. Rule 2 wins: the line is 17.7,
  0.3 pt under the solver's best, so this is the tightest contract of the six. Rule 3 holds with
  room: no design reaches both faces above 16.7 without the shave.
- `c01_sixes` keeps 18.0 (rule 5 gives 17.5; the catalogue value stays, solver best 19.19).
- Hold floors are probabilities below fair (16.0 here): `ContractDef` now accepts a floor in (0, 40);
  only paid lines must exceed 16.67.
- Chart: the inspector's band is drawn with edge lines and the axis grows to fit its top (to 40%),
  so at N = 30–50 the band reads as a band rather than filling the plot.

`test_slow_contracts.gd` output (solver, seed 1; novice 3 seeds, `x` = not cleared in 5 attempts):
| Contract | Edge pts | Risk | Payout | Solver bench s | Fair $ | Overload caught / shown | Solver caught | Novice attempts |
|---|---|---|---|---|---|---|---|---|
| `c01_sixes` | 2.78 | 0.015 | 139 | 74.0 | 0 | 0.017 / 0.012 | 0.013 | 1, 1, 1 |
| `c02_ones` | 6.93 | 0.078 | 347 | 46.2 | 0 | 1.000 / 0.999 | 0.074 | 1, 1, 1 |
| `c03_fives` | 7.26 | 0.076 | 363 | 45.2 | 0 | 0.400 / 0.378 | 0.070 | 1, 1, 2 |
| `c04_caliper` | 5.98 | 0.077 | 478 | 30.4 | 0 | 0.915 / 0.915 | 0.074 | 1, 1, 1 |
| `c05_pair` | 2.86 | 0.021 | 229 | 51.1 | 0 | 1.000 / 1.000 | 0.021 | 5x, 1, 1 |
| `c06_hold` | 4.64 | 0.079 | 371 | 40.7 | 0 | 0.127 / 0.136 | 0.066 | 5x, 5x, 5x |
The solver clears c01–c06 in one campaign run: $1927 in 290 s, no catches. The novice bot learned
to drill the opposite face and pour metal after the c02 hint text changed; it still fails c06 (its
greedy drilling pushes the ones under the floor and its undo rule stops it) and one c05 seed.
Reported, not tuned toward.

### 2026-12-08 — Contracts 7–12: paid lines, rules 3 and 4, bot table
`DesignSearch` with no lines to meet climbs less well than with a target (it returned 18.2 for
`c10_scale` where a target of 17.7 gave a design at 20.4), so "best" below is the highest common
line the search can still meet (bisected, `.orch/p5_best.gd`).
| Contract | Best (all tools) | Rule 5 | Paid line set | Why |
|---|---|---|---|---|
| `c07_float` | face 3 19.21 | 17.5 | 17.7 | rule 2 floor beats rule 5 |
| `c08_corners` | face 2 20.64 (19.25 without rounding) | 19.0 | 19.5 | rule 3: 19.5 sits above what the tools before it reach |
| `c09_doubles` | 1 and 6 common 19.75 | 18.0 | 18.0 | rule 5 |
| `c10_scale` | face 4 19.61 | 18.0 | 18.0 | rule 5 |
| `c11_bead` | face 5 20.01 (same without beads) | 18.5 | 18.5 | rule 5 |
| `c12_final` | face 6 18.41 with ones at 16.0 | 16.5 | 17.7 | rule 2 floor |
- **Rule 3 does not hold for `c11_bead`.** Both with and without the counterweight the search is
  limited by the catch-risk cap (≈ 20% at N = 250), not by the scale: it sits at the scale floor
  (5.276 g) either way, and beads (tried at lines 20.5 and 21.5) do not raise what is reachable.
  The relaxed form of the rule (+1.0 pt) fails for the same reason. The bead stays: it lets a
  player restore the scale reading after hollows and shaving, which removes a failure mode, but
  it is not required for the paid line. Logged in `idea.md` for the owner.
- **Rule 4 holds**: the solver design for `c06_hold` fails the float check of `c07_float`, and the
  design for `c09_doubles` fails the scale of `c10_scale` (`test_new_check_fails_the_previous_solver_design`).
- Rule 7 and rule 6 hold on every contract (`test_slow_contracts.gd`).

`test_slow_contracts.gd` output for the new contracts (solver, seed 1; novice 3 seeds):
| Contract | Edge pts | Risk | Payout | Solver bench s | Fair $ | Overload caught / shown | Solver caught | Novice attempts |
|---|---|---|---|---|---|---|---|---|
| `c07_float` | 2.58 | 0.027 | 310 | 66.8 | 0 | 1.000 / 1.000 | 0.022 | 1, 1, 1 |
| `c08_corners` | 3.95 | 0.077 | 473 | 66.7 | 0 | 1.000 / 1.000 | 0.066 | 2, 1, 1 |
| `c09_doubles` | 6.24 | 0.079 | 749 | 71.7 | 0 | 1.000 / 1.000 | 0.078 | 1, 5x, 5x |
| `c10_scale` | 3.74 | 0.076 | 749 | 79.7 | 0 | 1.000 / 1.000 | 0.090 | 1, 1, 1 |
| `c11_bead` | 3.30 | 0.078 | 660 | 75.4 | 0 | 1.000 / 1.000 | 0.084 | 1, 1, 1 |
| `c12_final` | 3.02 | 0.078 | 605 | 71.4 | 0 | 1.000 / 1.000 | 0.074 | 5x, 5x, 5x |
`./playtime.sh` (seed 1): `{"bot_seconds":794.0,"cleared":true,"novice":{"attempts":[1,2,1,1,1,5,1,1,5,1,1,5],"cleared":9,"units":12}}`.
The solver finishes in 794 s with one chance catch. The novice clears 9 of 12 and fails c06, c09 and
c12 in five attempts (the contracts with a hold floor or a pair of faces under the Chemist's band).
Reported, not tuned toward.
