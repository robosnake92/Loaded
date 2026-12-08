# Art Direction — Loaded

## Style
A quiet back-room workbench under one warm lamp: an ivory die on green felt, rendered in simple
3D, beside a cream ledger page that holds every number. The die is the only 3D object that
matters; the felt, a brass tray edge and the inspector's hands are primitives. The ledger UI is
flat 2D (Control nodes and `_draw()`), styled like ruled accounting paper with ink figures and
rubber stamps. Everything is authored as code: the die mesh is generated from the design
parameters, materials are `StandardMaterial3D`, the UI is drawn. Reference mood: an accounting
ledger meets a jeweller's bench.

## Camera / framing
- 1280×720 base, stretch mode `canvas_items`, aspect `expand`.
- Left 60% of the screen: the 3D bench viewport (`SubViewportContainer`). Right 40%: the ledger
  panel. The tool tray runs along the bottom of the bench view.
- Camera: perspective, FOV 35°, orbiting the die's centre at distance 60 mm (zoom 40–90 mm),
  pitch clamped to 10°–80°. Default view: three-quarter from above showing the contract's
  primary face toward the camera (bench start rules in `contracts.md`).
- Render scale: the model is in mm; the 3D scene uses 1 unit = 1 cm (model × 0.1), which keeps
  shadow maps stable (the probe at 1 unit = 1 mm showed shadow banding on the felt).

## The die
- Mesh rebuilt from the design on every change (`DieMeshBuilder`): a box whose face planes move
  with shaving, edges as quarter-cylinder strips with their own radius (5 segments), corners
  closed with a triangle fan between the strip ends. Shaving is drawn exaggerated ×5 (tunable
  `shave_visual_gain`) so a 0.1 mm flat is visible; rounding is drawn at true size.
- Pips: dark inset discs (diameter 2.8 mm, recessed 0.3 mm), never altered by any tool.
- Normal view: opaque ivory, soft specular. **X-ray view** (default on): ivory at 30% alpha,
  cavities as cylinders coloured by fill, the centre-of-mass dot (red sphere, drawn on top) and
  the geometric-centre cross (thin ink lines, drawn on top). A faint line joins cross and dot
  when they are more than 0.05 mm apart, so a tiny offset is still visible.
- The weight dot is drawn `com_visual_gain` (10) times farther from the centre cross than its real
  offset (real offsets are 0.01-0.5 mm), and the x-ray caption says so ("moved x10"). Rounding is
  drawn at true size: a 1.0 mm round reads clearly at the default zoom.
- Hover: the target under the pointer glows amber (pip ring, face outline or edge strip).
  Blocked targets (limit reached, collision) glow red.
- Tool in action: a small drill bit / file / bead primitive moves to the target and animates
  while held (spins, strokes), with fine dust particles (≤ 30, CPU particles).

## Signature presentation: the ledger chart
- The percent axis starts at 0 and tops out at 30% (more when a bar or paid line needs it); value
  labels sit on the bar top and move above a paid or floor tick that would cross them.
- Six vertical bars, faces 1–6 left to right, labelled with pip glyphs and the percentage to
  0.1%. A dashed fair line at 16.7%.
- The inspector's band for the current N is a pale grey shaded strip across all bars (same
  range for every face).
- Favoured bars are ink-blue; a short gold tick marks each paid line. Hold bars carry a red
  floor tick. Other bars are graphite.
- Hover preview: ghost outlines of the bars after one step, with small ▲/▼ arrows on bars that
  move by 0.1 pt or more.
- Below the chart: **Catch risk** in large figures, **Payout if it passes** ("+2.4 pts →
  $120"), and the take.
- Gauges (only those the inspector uses) sit under that: horizontal dials with the pass range
  as a green arc, the reading as a needle and as figures. A failing reading turns the needle
  and figures red.

## The inspection
- The bench view pulls back. Two abstract hands (flat-shaded capsules and boxes, no faces)
  throw the die into a brass-edged tray; a few dice tumble at a time on scripted tweened paths
  that land on the drawn faces. The ledger chart switches to tally mode: bars count up as
  results land, inside the band.
- Caliper: a two-jaw primitive closes on each axis in turn; the gauge needle settles.
- Float: a glass cylinder of liquid; the die bobs and leans by `float_visual_deg_per_mm` × the
  off-centre reading (tunable, starting 60°/mm) toward its heavy side.
- Scale: a pan scale; the needle swings and settles.
- Verdict: a rubber stamp hits the ledger page: PAID (ink blue), UNPAID (graphite), CAUGHT (red),
  with the cause highlighted (`content-catalog.md`, "Verdicts and causes").

## Palette
| Role | Colour | Use |
|---|---|---|
| Felt | `#1f5a3a` | bench surface |
| Felt shadow | `#16432b` | vignette, background |
| Ledger paper | `#efe6cf` | right panel, cards |
| Ledger rule | `#c9b991` | ruled lines, chart grid |
| Ink | `#2a2a2a` | text, figures, centre cross |
| Ink blue | `#2c4a7a` | favoured bars, PAID stamp |
| Red ink | `#b03a2e` | CoM dot, failures, hold floor, CAUGHT |
| Gold | `#b8902f` | paid-line ticks, payout, brass tray |
| Amber | `#e0a030` | hover glow, risk 10–30% |
| Die ivory | `#f4efe4` | die body |
| Pip black | `#1b1b1b` | pips |
| Lead | `#8a8f96` | lead fill |
| Tungsten | `#5d6f86` | tungsten fill, beads |
| Hollow | `#3b3b3b` outline | empty cavities |
| Band | `#7a7a7a` at 25% alpha | inspector band |

## Readability rules
1. Any quantity the player must judge is drawn as a mark against a limit: bars vs paid line,
   floor and band; gauge needle vs pass arc; risk as a number with a colour.
2. Every number on screen has a unit or a percent sign.
3. The bars respond within one frame of a design change; catch risk within 0.1 s.
4. A failure's cause is red, labelled and in the place it happened.
5. Text in the world is at least 16 px at 1280×720; hints at least 18 px.
6. Colour is never the only signal: favoured bars carry a gold tick, failing gauges show the
   word "OVER" or "UNDER" or "SHORT".

## Typography
- `font_ledger`: Libre Baskerville (variable, OFL), for headings, card text, stamps and hints.
- `font_figures`: Courier Prime Regular and Bold (OFL), for every number, gauge and chart label.
- Sizes at 1280×720: card title 30, body 18, hints 18, chart labels 16, risk figure 40.
- Fonts vendored in `assets/fonts/` with their `OFL.txt` licences.

## Audio (placeholder, file-generated)
Generated by `tools/gen_audio.py` (Python stdlib, seeded, deterministic), 44.1 kHz 16-bit mono
WAVs, peaks ≤ −1 dBFS. Never auditioned during development; checked by file analysis.
| ID | Sound | Target RMS |
|---|---|---|
| `sfx_drill` | loop, 1.0 s: whine at 820 Hz with noise grit | −22 dBFS |
| `sfx_rasp` | loop, 0.8 s: band-passed noise strokes (shave and round) | −24 dBFS |
| `sfx_pour` | 1.2 s: falling metallic trickle | −24 dBFS |
| `sfx_bead` | 0.15 s: small click | −20 dBFS |
| `sfx_clatter` | 0.6 s: dice hitting a tray, several clicks | −20 dBFS |
| `sfx_tick` | 0.04 s: tally tick | −26 dBFS |
| `sfx_stamp` | 0.3 s: thud | −16 dBFS |
| `sfx_caught` | 0.8 s: low two-note sting | −18 dBFS |
| `sfx_till` | 0.7 s: register bell | −18 dBFS |
| `sfx_ui` | 0.05 s: soft click | −28 dBFS |

Sounds are feedback only; nothing must be heard to play.
