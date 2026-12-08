# Contracts — the 12 contracts, authoring rules, play-time budget, depth reserve

Every contract is one JSON file in `data/contracts/<id>.json` (format in `architecture.md`).
`data/contract_order.json` lists the IDs in play order. IDs, inspectors and the "New" column
match `content-catalog.md`. Paid lines here are starting values: the authoring rules below
decide the final numbers, and every change is logged in the GDD balance notes.

## Card and hint format
- **Client line:** one sentence on the card, under 70 characters.
- **Spec block** (generated from data, never hand-written): favoured faces with paid lines, hold
  face with floor, inspector name, roll count, checks with their limits, rate per point.
- **New badge:** the new tool, check or constraint, highlighted on the card.
- **Hints:** at most three per contract, each under 60 characters, each anchored to a thing on
  the bench (a target, a gauge, a chart bar or the CoM dot). A hint appears when its trigger
  fires and fades after its dismiss condition. Hints are never the only teaching: the hover
  preview and live bars always show the effect.

## The contracts

### Inspector 1 — The Floor Man (`insp_floor`): rolls only

**`c01_sixes`** — N 30 · favour 6 ≥ 18.0% · new `tool_drill` (only tool available)
- Client: "The house wants more sixes."
- Bench start: `face_6` turned toward the camera, drill selected, its six pip sites pulse.
- Hints: (1) at the pulsing pips, on start: "Hold on a pip to drill under it." (dismiss: first
  hold ends). (2) at the CoM dot, after the first hold: "The red dot is the weight. Push it away
  from the six." (dismiss: dot moves 0.1 mm more). (3) at the six bar, when it crosses the paid
  line: "Past the line. Check the risk, then Submit."
- Teaches: drilling, the chart, the paid line, the catch risk, submitting.

**`c02_ones`** — N 40 · favour 1 ≥ 22.0% · new `tool_fill`
- Client: "Now the house wants ones."
- Bench start: `face_6` toward the camera, drill selected, its six pips pulse (the metal goes on the
  six side, so the one comes up).
- Hints: (1) at a pulsing pip, on start: "Drill the six side, then weigh it with metal." (dismiss:
  first hold ends). (2) at the fill tool, after the first drill hold: "Pick Fill, then press the
  cavity." (dismiss: first pour; the Fill button pulses until then, and the drilled cavities pulse
  once Fill is selected) (3) at the CoM dot, after the first pour: "Heavy side lands face-down."
- Teaches: fill materials; heavy goes down, the opposite face comes up.

**`c03_fives`** — N 50 · favour 5 ≥ 22.0% · new: nothing (set exam)
- Client: "Fives. The Floor Man is counting closer now."
- Hint: (1) at the chart band, on start: "50 rolls now: stay inside the grey band." 
- Teaches: combining a hollow side and a heavy side; the band narrows as N grows.

### Inspector 2 — The Machinist (`insp_machinist`): rolls + caliper

**`c04_caliper`** — N 60 · favour 4 ≥ 21.0% · new `check_caliper`
- Client: "Fours. The Machinist measures every side."
- Hint: (1) at the caliper gauge, on start: "He measures sizes, not weight." 
- Teaches: the caliper gauge exists and reads the die's widths; mass loading still passes.

**`c05_pair`** — N 80 · favour 1 ≥ 17.7%, 6 ≥ 17.7% · new `tool_shave`
- Client: "Ones and sixes, both at once."
- Bench start: shave selected, `face_1` and `face_6` pulse.
- Hints: (1) at a pulsing face: "Hold to shave a face flat." (2) at the caliper gauge, after the
  first shave: "Shaving shows on the caliper. Stay inside."
- Teaches: a flat raises its face pair; mass can't raise two opposite faces.

**`c06_hold`** — N 100 · favour 6 ≥ 19.5% · hold 1 ≥ 16.0% · new: hold constraint
- Client: "Sixes, but the ones must look honest."
- Hint: (1) at the hold floor on the one bar, on start: "Ones must stay above this line."
- Teaches: hold floors; mass loading toward 1 drops the ones, so flats must carry part of it.

### Inspector 3 — The Chemist (`insp_chemist`): rolls + caliper + float

**`c07_float`** — N 120 · favour 3 ≥ 17.7% · new `check_float`
- Client: "Threes. The Chemist floats every die in salt water."
- Hint: (1) at the float gauge, on start: "An off-centre weight tips it. Keep the dot on the cross."
- Teaches: the float gauge; most bias must now come from shape.

**`c08_corners`** — N 150 · favour 2 ≥ 19.5% · new `tool_round`
- Client: "Twos. The Chemist misses nothing heavy."
- Bench start: round selected, the four edges around `face_2` pulse.
- Hints: (1) at a pulsing edge: "Hold to round an edge." (2) at the chart, after the first
  round: "No gauge can see a rounded edge."
- Teaches: rounding the edges around a face raises that face; it passes every check.

**`c09_doubles`** — N 180 · favour 1 ≥ 18.0%, 6 ≥ 18.0% · new: nothing (set exam)
- Client: "Ones and sixes for the Chemist."
- No hints.

### Inspector 4 — The Commissioner (`insp_commissioner`): all checks

**`c10_scale`** — N 200 · favour 4 ≥ 18.0% · new `check_scale`
- Client: "Fours. The Commissioner weighs every die."
- Hint: (1) at the scale gauge, on start: "Metal adds weight. Hollows and shaving take it away."
- Teaches: mass must stay within the scale band.

**`c11_bead`** — N 250 · favour 5 ≥ 18.5% · new `tool_counterweight` (rule 3 does not hold: see the GDD balance notes)
- Client: "Fives, and the weight must match to the hundredth."
- Bench start: the bead button pulses after the first shave or round.
- Hint: (1) at the bead button: "A bead at the centre adds weight but doesn't move the dot."
- Teaches: restoring weight without moving the centre of mass.

**`c12_final`** — N 300 · favour 6 ≥ 17.7% · hold 1 ≥ 16.0% · new: nothing (final)
- Client: "The big table. Sixes, honest ones, every check."
- No hints. Paid → the ending ledger.

## Authoring rules (tests enforce them; "Must" = the test fails otherwise)
1. **Must be winnable:** `bot_solver`, restricted to the tools unlocked by that contract, finds a
   design that meets every paid line and hold floor with a catch risk ≤ 8%.
2. **Must pay something real:** each paid line ≥ 16.67% + 1.0 pt.
3. **Must need the new tool** (`c02_ones`, `c05_pair`, `c08_corners`, `c11_bead`): the solver
   restricted to the tools before it finds no design meeting the paid lines at catch risk ≤ 8%.
   If rules 1 and 3 can't both hold after tuning the paid line, relax rule 3 for that contract to
   "the new tool raises the solver's best edge by at least 1.0 pt" and log it in `idea.md`.
4. **Must make the new check bite** (`c07_float`, `c10_scale`): the solver's design for the
   previous contract fails the new check. `c04_caliper` is exempt (it introduces the gauge).
5. **Paid line placement:** set each paid line to the solver's best reachable probability for
   that face at catch risk ≤ 8%, minus 1.5 pts, rounded down to 0.5%; then apply rules 2–3.
6. **Fair die:** `bot_fair` earns $0 on every contract.
7. **Stated risk is the real risk:** over 2000 seeded inspections, `bot_overload`'s caught rate is
   within 3 pts of the displayed catch risk on every contract, and so is the solver design's.
8. **Hints:** every hint is under 60 characters and anchored to an existing bench element.

## Play-time budget
Game time is counted by the sim (`architecture.md`, "Game clock"). The solver's time per
contract is: card accept (0.6 s action) + die arrival 1.5 s + per command (0.6 s action + its
duration) + submit 0.6 s + inspection sequence + verdict 3.0 s + continue 0.6 s.

Reference designs below are illustrative (the solver finds its own) and size the estimate.
| Contract | Reference design | Bench s | Inspection s | Total s |
|---|---|---|---|---|
| `c01_sixes` | drill 6 `face_6` pips × 7 mm | 45.6 | 6.5 | 58 |
| `c02_ones` | drill 6 `face_6` pips × 5 mm, tungsten ×6 | 46.2 | 7.0 | 60 |
| `c03_fives` | drill 5 `face_5` pips × 6 mm, drill 2 `face_2` pips × 6 mm, tungsten ×2 | 50.4 | 7.5 | 64 |
| `c04_caliper` | as c03 for face 4 | 50.0 | 12.0 | 68 |
| `c05_pair` | shave `face_1` 0.15, `face_6` 0.15 | 16.2 | 13.0 | 36 |
| `c06_hold` | shave 1 and 6, drill 4 `face_6` pips × 5 mm | 38.6 | 14.0 | 59 |
| `c07_float` | shave 3 and 4, drill 2 `face_3` pips × 4 mm | 25.4 | 20.0 | 52 |
| `c08_corners` | round 4 edges around 2 to 1.0, shave 2 and 5, one drill | 49.9 | 21.5 | 78 |
| `c09_doubles` | round the 4 belt edges, shave 1 and 6 | 45.3 | 23.0 | 75 |
| `c10_scale` | round 4 edges around 4, shave 3 and 4, symmetric tungsten pair | 60.7 | 28.0 | 95 |
| `c11_bead` | round 4 around face 5, shave 5 and 2, 2 beads, one drill | 57.1 | 30.5 | 94 |
| `c12_final` | belt rounding, partial rounding around 6, shave 1 and 6 | ~70 | 33.0 | 109 |
| **Total** | | | | **~848 s** |

- Solver estimate: ~848 s. Gate: `bot_seconds × 1.5 ≥ 0.75 × 18 min = 810 s`, so the solver
  needs ≥ 540 s. Estimate × 1.5 = ~1270 s (21 min), a 1.57× margin over the gate.
- Human first playthrough: solver time plus hovering, practice rolls, undo and reading
  (~+30 s per contract) plus a caught set or two ≈ 18–24 min.
- **Measured** (`test_slow_contracts.gd`, solver, bench-level clock per contract, seed 1): c01 74.0 s,
  c02 46.2, c03 45.2, c04 30.4, c05 51.1, c06 40.7, c07 66.8, c08 66.7, c09 71.7, c10 79.7,
  c11 75.4, c12 71.4 — 719 s in total. `./playtime.sh` (seed 1, whole campaign through the cards,
  one chance catch and its replayed set included) reports `bot_seconds` 794.0, so
  `bot_seconds × 1.5` = 1191 ≥ 810 with a 1.47× margin; the gate passes without the depth reserve.
  The estimates above stay as the authoring sizing; the measured figures are lower on the early
  contracts and higher on the late ones.

## Depth reserve
Pre-approved extra contracts, built **only** if `./playtime.sh` fails the gate after Phase 5 or
Phase 6. Build in this order and stop as soon as the gate passes with a 10% margin. Each uses
only existing tools and checks, follows the authoring rules, and gets a client line and no
hints. Reserve contracts are inserted before the last contract of their set (`c12_final` stays
last). Estimated solver time in brackets.

1. `c13_twos` — `insp_floor`, after `c02_ones`: N 50, favour 2 ≥ 21.0%. "Twos for the craps
   rail." [60 s]
2. `c14_threes` — `insp_machinist`, after `c05_pair`: N 100, favour 3 ≥ 19.0%, hold 4 ≥ 16.0%.
   "Threes, with the fours left alone." [60 s]
3. `c15_pair25` — `insp_chemist`, after `c08_corners`: N 180, favour 2 ≥ 18.0%, 5 ≥ 18.0%.
   "Twos and fives in the same die." [75 s]
4. `c16_heavy` — `insp_commissioner`, after `c11_bead`: N 250, favour 1 ≥ 18.5%, hold 6 ≥ 16.0%.
   "Ones, and the sixes must look clean." [95 s]
5. `c17_ones` — `insp_machinist`, after `c14_threes`: N 100, favour 1 ≥ 19.0%. "Ones for
   the high-roller room." [60 s]
6. `c18_fours` — `insp_chemist`, after `c15_pair25`: N 200, favour 4 ≥ 18.5%, hold 3 ≥ 16.0%.
   "Fours, threes held honest." [80 s]
7. `c19_pair34` — `insp_commissioner`, after `c16_heavy`: N 280, favour 3 ≥ 17.8%, 4 ≥ 17.8%.
   "Threes and fours under the Commissioner." [100 s]
8. `c20_house` — `insp_commissioner`, after `c19_pair34`: N 300, favour 5 ≥ 18.5%, hold 2 ≥ 16.0%.
   "One for the house itself." [110 s]

Reserve total ≈ 640 s of solver time (≈ 75% of the planned 848 s).
