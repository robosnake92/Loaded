# Content Catalog — Canonical IDs

Canonical IDs for everything in Loaded. Resource file names, code, data and tests use these IDs
exactly. New content is added here first. All numbers are starting values in
`data/balance.tres` or the contract JSON files, tuned through the solver and calibration tests.

Notation: lengths in mm, mass in g, probabilities in percent, edge in percentage points (pts).

## Faces
| ID | Normal | Opposite | Pips |
|---|---|---|---|
| `face_1` | +Y | `face_6` | 1 |
| `face_2` | +X | `face_5` | 2 |
| `face_3` | +Z | `face_4` | 3 |
| `face_4` | −Z | `face_3` | 4 |
| `face_5` | −X | `face_2` | 5 |
| `face_6` | −Y | `face_1` | 6 |

Face-local axes (u, v) for pip positions:
| Face | u | v |
|---|---|---|
| `face_1`, `face_6` | +X | +Z |
| `face_2`, `face_5` | +Z | +Y |
| `face_3`, `face_4` | +X | +Y |

## Pip sites (drill sites)
`a` = `pip_offset_mm` (4.0). Positions are (u, v) on the face. IDs are `pip_<face>_<index>`,
index in the order listed.
| Face | Sites |
|---|---|
| 1 | `pip_1_1` (0, 0) |
| 2 | `pip_2_1` (−a, −a), `pip_2_2` (a, a) |
| 3 | `pip_3_1` (−a, −a), `pip_3_2` (0, 0), `pip_3_3` (a, a) |
| 4 | `pip_4_1` (−a, −a), `pip_4_2` (a, −a), `pip_4_3` (−a, a), `pip_4_4` (a, a) |
| 5 | `pip_5_1` (−a, −a), `pip_5_2` (a, −a), `pip_5_3` (0, 0), `pip_5_4` (−a, a), `pip_5_5` (a, a) |
| 6 | `pip_6_1` (−a, −a), `pip_6_2` (−a, 0), `pip_6_3` (−a, a), `pip_6_4` (a, −a), `pip_6_5` (a, 0), `pip_6_6` (a, a) |

21 sites. A bore runs from the site along the face's inward normal.

## Edges
IDs are `edge_<a>_<b>` with a < b, for the 12 pairs of adjacent faces:
`edge_1_2`, `edge_1_3`, `edge_1_4`, `edge_1_5`, `edge_2_3`, `edge_2_4`, `edge_2_6`, `edge_3_5`,
`edge_3_6`, `edge_4_5`, `edge_4_6`, `edge_5_6`.

## Tools
| ID | Key | Target kind | Step for preview | Rate | Limit | First contract |
|---|---|---|---|---|---|---|
| `tool_drill` | 1 | pip site | +3.0 mm | 1.0 mm/s | 7.0 mm depth; 0.6 mm wall to other cavities | `c01_sixes` |
| `tool_fill` | 2 | drilled pip site | selected material | 1.5 s per pour | drilled sites only | `c02_ones` |
| `tool_shave` | 3 | face | +0.05 mm | 0.02 mm/s | 0.40 mm per face | `c05_pair` |
| `tool_round` | 4 | edge | +0.25 mm | 0.15 mm/s | 1.0 mm radius | `c08_corners` |
| `tool_counterweight` | 5 | the die (+/− buttons) | +1 bead | 2.0 s per bead | 8 beads | `c11_bead` |

Bore diameter 2.8 mm. Bead mass 0.05 g, seated at the origin.

## Fill materials
| ID | Density g/cm³ | X-ray colour | First contract |
|---|---|---|---|
| `fill_empty` | 0.0 | dark hollow outline | `c01_sixes` (every drilled site starts empty) |
| `fill_lead` | 11.34 | lead grey | `c02_ones` |
| `fill_tungsten` | 19.25 | blue steel | `c02_ones` |

## Checks
| ID | Reading shown | Pass range (tunable) | Sequence duration |
|---|---|---|---|
| `check_rolls` | tally counts per face vs band | every count in [lo, hi] for z = 3.0 | 5.0 + 0.05·N s |
| `check_caliper` | widths X, Y, Z (mm, 2 dp) | each ≥ 15.70 mm | 4.0 s |
| `check_float` | off-centre (mm, 2 dp) | ≤ 0.15 mm | 5.0 s |
| `check_scale` | mass (g, 2 dp) | 5.275–5.375 g | 4.0 s |

## Inspectors
| ID | Display name | Checks | Rate $/pt | Band z | Contracts |
|---|---|---|---|---|---|
| `insp_floor` | The Floor Man | `check_rolls` | 50 | 3.0 | `c01_sixes`, `c02_ones`, `c03_fives` |
| `insp_machinist` | The Machinist | `check_rolls`, `check_caliper` | 80 | 3.0 | `c04_caliper`, `c05_pair`, `c06_hold` |
| `insp_chemist` | The Chemist | `check_rolls`, `check_caliper`, `check_float` | 120 | 3.0 | `c07_float`, `c08_corners`, `c09_doubles` |
| `insp_commissioner` | The Commissioner | `check_rolls`, `check_caliper`, `check_float`, `check_scale` | 200 | 3.0 | `c10_scale`, `c11_bead`, `c12_final` |

## Contracts
Full specs (cards, hints, paid lines, budget) in `contracts.md`. Data files
`data/contracts/<id>.json`; order in `data/contract_order.json`.
| ID | Inspector | N | Favour (paid line %) | Hold (floor %) | New |
|---|---|---|---|---|---|
| `c01_sixes` | `insp_floor` | 30 | 6 (18.0) | — | `tool_drill` |
| `c02_ones` | `insp_floor` | 40 | 1 (20.0) | — | `tool_fill` |
| `c03_fives` | `insp_floor` | 50 | 5 (21.0) | — | none (set exam) |
| `c04_caliper` | `insp_machinist` | 60 | 4 (20.0) | — | `check_caliper` |
| `c05_pair` | `insp_machinist` | 80 | 1 (17.5), 6 (17.5) | — | `tool_shave` |
| `c06_hold` | `insp_machinist` | 100 | 6 (19.0) | 1 (16.0) | hold constraint |
| `c07_float` | `insp_chemist` | 120 | 3 (18.5) | — | `check_float` |
| `c08_corners` | `insp_chemist` | 150 | 2 (19.0) | — | `tool_round` |
| `c09_doubles` | `insp_chemist` | 180 | 1 (18.0), 6 (18.0) | — | none (set exam) |
| `c10_scale` | `insp_commissioner` | 200 | 4 (18.5) | — | `check_scale` |
| `c11_bead` | `insp_commissioner` | 250 | 5 (18.5) | — | `tool_counterweight` |
| `c12_final` | `insp_commissioner` | 300 | 6 (18.5) | 1 (16.0) | none (final) |

Depth-reserve contracts (`c13_twos` … `c20_house`) are specified in `contracts.md` and built only
if the play-time gate fails.

## Verdicts and causes
| ID | Shown as |
|---|---|
| `verdict_paid` | PAID stamp, payout count-up |
| `verdict_unpaid` | "Passed, but the client wanted more" |
| `verdict_caught` | CAUGHT stamp with its cause |
| `cause_rolls` | the out-of-band bar in red with its count and the band |
| `cause_caliper` | caliper gauge needle in red, the short width named |
| `cause_float` | float gauge needle in red, the die tilting in the glass |
| `cause_scale` | scale gauge needle in red, over or under |
| `cause_paid_line` | red marker on the favoured bar that missed its line |
| `cause_hold_floor` | red marker on the hold bar under its floor |

## Calibration cases
`cal_k0_fair`, `cal_k1_drill`, `cal_k2_fill`, `cal_k3_flat`, `cal_k4_round`,
`cal_k5_symmetry`, `cal_k6_monotone` (definitions in `game-design.md`, "Calibration targets").

## Bots
| ID | Role |
|---|---|
| `bot_solver` | Searches designs with the model, executes the best one as `BenchCommand`s, submits |
| `bot_novice` | Reads only `BenchObservation`; tutorial-rule heuristic with reaction delay and imprecision |
| `bot_fair` | Submits the blank die unmodified (must earn $0) |
| `bot_overload` | Fills every pip of the opposite face with tungsten at max depth (must get caught at the stated rate) |

## Sounds (`assets/audio/<id>.wav`, generated by `tools/gen_audio.py`)
`sfx_drill` (loop), `sfx_rasp` (loop, shave and round), `sfx_pour`, `sfx_bead`, `sfx_clatter`,
`sfx_tick`, `sfx_stamp`, `sfx_caught`, `sfx_till`, `sfx_ui`.

## Fonts
| ID | File | Role |
|---|---|---|
| `font_ledger` | `assets/fonts/LibreBaskerville[wght].ttf` | headings, card text, stamps |
| `font_figures` | `assets/fonts/CourierPrime-Regular.ttf`, `CourierPrime-Bold.ttf` | numbers, gauges, chart labels |

## Test fixtures (not in `contract_order.json`, never shown to players)
| ID | Inspector | N | Favour | Tools |
|---|---|---|---|---|
| `c00_test_rolls` | `insp_floor` | 50 | 6 | all five |
| `c00_test_caliper` | `insp_machinist` | 100 | 1, 6 | all five |
| `c00_test_float` | `insp_chemist` | 150 | 3 | all five |
| `c00_test_scale` | `insp_commissioner` | 300 | 4 | all five |

Paid lines (rule 5 in `contracts.md`, from the solver): `c00_test_rolls` 6 ≥ 22.0, `c00_test_caliper`
1 ≥ 18.0 and 6 ≥ 18.0, `c00_test_float` 3 ≥ 19.0, `c00_test_scale` 4 ≥ 18.0. Derivation in the
GDD balance notes.

## Scenes
Three scene files: `scenes/title.tscn`, `scenes/bench.tscn`, `scenes/ending.tscn`. The contract
card, inspection, verdict, pause and settings are panels inside `bench.tscn` (settings also
opens from the title).
