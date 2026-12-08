# Dev Environment & Toolchain — verified 2026-12-08

The dev machine: CachyOS / Arch Linux, kernel 7.3.0-4-cachyos. Builds run inside a sandbox
where only the project directory persists. The display is a private headless Wayland compositor
(`WAYLAND_DISPLAY` is set); there is **no X11 `DISPLAY`**. This is a rolling-release system and
versions drift; if anything behaves oddly, re-verify with the commands shown.

## Verified present
| Tool | Version / location | Used for |
|---|---|---|
| Godot | 4.7.2.stable.arch_linux.ed1daf0bf (`godot --version`) | everything; the CLI is the whole workflow |
| `godot` wrapper | `/home/daniel/projects/orchestration/sandbox-bin/godot` | kills a windowed run that stalls on shutdown and exits 125; files written before the stall are intact |
| Export templates | `~/.local/share/godot/export_templates/4.7.2.stable/` (`linux_release.x86_64`, `web_nothreads_release.zip`, ...) | Linux and Web exports |
| Vulkan | Vulkan 1.4.363, Forward+, Intel Graphics (MTL) | windowed 3D captures |
| Python | 3.14.10, stdlib only (numpy not installed; don't pip install) | `tools/gen_audio.py`, WAV analysis |
| ImageMagick | `magick` present | contact sheets |
| ffmpeg | present | optional audio file analysis |
| Node.js | v26.13.1 | the Web check tool |
| Web check | `/home/daniel/projects/orchestration/tools/web-check.mjs` | boots a Web export silently in headless Chromium |
| git | 2.56.1 | version control (repo exists on branch `master`, no commits yet) |
| curl | present; the Google Fonts URLs below answered HTTP 200 | font download |

Measured this session (probe in `.orch/probe/`, excluded from the project by `.orch/.gdignore`):
- A windowed Forward+ 3D run (box at 35% alpha, cylinder inside, sphere with `no_depth_test`,
  directional light with shadows, a Label) saved `get_viewport().get_texture().get_image()`
  after 30 `_process` frames. The PNG was correct: translucent die, cavity and dot visible
  through it, label drawn. Default window was 1152×648.
- At 1 unit = 1 mm (die 16 units) the felt showed shadow banding. Use 1 unit = 1 cm in the 3D
  scene and tune `shadow_bias` in Phase 0.
- The catch-risk DP (6 faces, N = 300, band z = 3, log space) took 6.7 ms in GDScript.
- Python prototype of the barrier model (`.orch/model_probe.py`) at β 1.2, γ 4: fair → 16.7%
  each; six `face_6` pips drilled 7 mm → p6 19.2%; CoM 0.5 mm toward `face_1` → p6 21.7%;
  shaving the 1–6 axis by 0.3 mm total → p1 = p6 = 18.1%; rounding the four edges around
  `face_6` to 1.5 mm → p6 24.0%.

## Gaps
- None needing root. Anything that ever does is asked of the owner as `sudo pacman -Syu <pkg>`;
  never run it.
- numpy is unavailable and Python is externally managed; keep Python tools to the stdlib.

## Godot CLI gotchas
Carried over from the owner's Godot projects (pinball, roomba2, and the pipeline games Lossy,
Drift Script and Hump Yard), plus what was checked here.
1. **Import cache:** after creating the project or changing any asset, run
   `godot --headless --audio-driver Dummy --import` before tests or captures. `check.sh` does it
   twice (the first pass registers new `class_name`s).
2. **Custom CLI args** go after `--`: `godot -- --capture x.png`. Read them with
   `OS.get_cmdline_user_args()`.
3. **Silent runs, always:** `--audio-driver Dummy` on every Godot invocation, headless or
   windowed, including the exported binary. Never play audio files.
4. **`--headless` can't render.** Use it for imports, tests, bots and `playtime.sh`. Captures need
   a windowed run with `--display-driver wayland` (without it Godot logs
   `ERROR: X11 Display is not available` before falling back, which trips error greps).
5. **Capture timing:** count frames in a node's `_process`, then read the viewport texture.
   Awaiting `RenderingServer.frame_post_draw` in `-s` scripts hung in an earlier project.
6. **Renderer:** Forward+ on desktop (3D verified above). The Web export uses Compatibility via
   `rendering_method.web`; check its look through the web-check screenshot.
7. **The editor is never required.** `project.godot`, `.tscn` and `.tres` are written by hand.
8. **`-s` scripts compile before autoloads exist:** anything they preload must not name an
   autoload. Shared helpers are plain `class_name` classes.
9. **`_initialize()` runs before autoloads join the tree:** the test runner awaits one
   `process_frame` first.
10. **Lambdas capture locals by value:** counters updated in a lambda live in an Array or
    Dictionary.
11. **Freed objects in typed code** log errors that fail the run; check `is_instance_valid`.
12. **Non-resource files in exports:** `data/*.json` and `data/contracts/*.json` must be in both
    presets' `include_filter`.
13. **`JSON.parse_string` logs an engine error on bad input;** use `JSON.new().parse()` and check
    the code.
14. **Keep `.orch/` out of the import scan:** `.orch/.gdignore` exists (created this session).
15. **Audio playing at exit leaks resources:** `Sfx` stops every player before quitting and quits
    after a 0.3 s wait (Hump Yard needed this).
16. **Freed nodes in deferred lambdas:** capture a `WeakRef`.
17. **JSON numbers are floats:** convert with `int()` before using them as keys or indices.
18. **`WARNING: ObjectDB instances were leaked` at exit** appears even in bare probes. It's a
    warning, not an error; `check.sh` doesn't fail on it.
19. **Variable fonts:** `LibreBaskerville[wght].ttf` has brackets in its name; quote the path in
    shell commands. Godot loads variable fonts as `FontFile`; set weight through
    `FontVariation` if needed.

## Exports (Phase 0 writes the presets; Phase 6 ships)
- **Linux:**
  `godot --headless --audio-driver Dummy --export-release "Linux" export/linux/loaded.x86_64`.
  Preset: x86_64, release, embedded PCK,
  `include_filter="data/*.json,data/contracts/*.json"`, `exclude_filter="tests/*,tools/*"`.
  Smoke test (the pipeline runs the same):
  `export/linux/loaded.x86_64 --audio-driver Dummy --display-driver wayland --quit-after 600`
  must exit 0 with no `SCRIPT ERROR` / `ERROR:` lines. If the binary stalls on shutdown, run it
  through the wrapper:
  `GODOT_BINARY=$PWD/export/linux/loaded.x86_64 godot --audio-driver Dummy --display-driver wayland --quit-after 600`.
- **Web:** `godot --headless --audio-driver Dummy --export-release "Web" export/web/index.html`.
  Preset "Web": `variant/thread_support=false` (GitHub Pages can't send the COOP/COEP headers a
  threaded build needs), the same include/exclude filters as Linux. `project.godot` sets
  `renderer/rendering_method.web="gl_compatibility"`.
  Check: `node /home/daniel/projects/orchestration/tools/web-check.mjs export/web .orch/shots/web.png`
  boots the build silently in headless Chromium and exits 0 only if it loads with no errors;
  view the screenshot with Read.
- Both `export/` directories are gitignored.
- Phase 0 result: the 3D graybox (translucent die, shadow-only caster, directional light with
  shadows, `_draw()` ledger) renders correctly in the Web export under Compatibility with no
  changes. The felt reads brighter than on desktop (different colour handling); no fix needed.

## Publishing
After the game is finished, the pipeline publishes it to a public GitHub repo whose Actions
workflow runs `./check.sh` on a stock Ubuntu runner with the official Godot build and deploys
the Web export to GitHub Pages. Sessions never add a remote and never push.

## External fetches
- Fonts from the Google Fonts GitHub repo via curl, vendored with their OFL licences:
  - `https://raw.githubusercontent.com/google/fonts/main/ofl/courierprime/CourierPrime-Regular.ttf`
  - `https://raw.githubusercontent.com/google/fonts/main/ofl/courierprime/CourierPrime-Bold.ttf`
  - `https://raw.githubusercontent.com/google/fonts/main/ofl/courierprime/OFL.txt`
  - `https://raw.githubusercontent.com/google/fonts/main/ofl/librebaskerville/LibreBaskerville%5Bwght%5D.ttf`
  - `https://raw.githubusercontent.com/google/fonts/main/ofl/librebaskerville/OFL.txt`
  Save as `assets/fonts/CourierPrime-Regular.ttf`, `assets/fonts/CourierPrime-Bold.ttf`,
  `assets/fonts/OFL-CourierPrime.txt`, `assets/fonts/LibreBaskerville[wght].ttf`,
  `assets/fonts/OFL-LibreBaskerville.txt`.
- Nothing else: no third-party assets, addons or plugins. Export templates are installed.
