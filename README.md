# Floodrunner

**[Play it in your browser](https://harry0052.github.io/floodrunner/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original endless-arcade mobile game built with **Godot 4.7** and GDScript.

The water is rising and the building is the only way up. Run and jump from
ledge to ledge, grab the stranded cats and dogs on the way, and stay ahead of
the flood. Every animal you carry reaches your sanctuary, whether the climb
ends well or not.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | Practice | Rescue | Climb | Rising water | Results | Sanctuary |
|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Practice](store/screenshots/02_practice.png) | ![Rescue](store/screenshots/03_rescue.png) | ![Climb](store/screenshots/04_climb.png) | ![Rising water](store/screenshots/05_rising_water.png) | ![Results](store/screenshots/06_results.png) | ![Sanctuary](store/screenshots/07_sanctuary.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:** automated tests of the rules, the building generator and
  the save data; an automated play-through that drives every screen with real
  multi-touch input at four screen sizes; a 20-minute random-input soak; a
  climb sweep of every pooled building; and a debug Android build. Numbers and
  raw evidence are in [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet (two-thumb controls
  in particular need real hands), frame rate on real hardware, and how the
  sound actually sounds (it is synthesised by code and has not been listened to
  by a person). See [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md) for the device
  checklist to run before publishing.
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

| Input | Action |
|---|---|
| Left half: hold an arrow, or drag anywhere | Run left / right |
| Right half: tap | Jump. Hold for a higher jump |
| Keyboard (desktop, web) | Arrows or A / D to move, space / W / up to jump |

- Ledges are **one-way**: jump up through them from below and land on top.
- A jump pressed a moment before landing still fires on touchdown, and you can
  still jump for a moment after running off an edge. **Jump assist** (Settings)
  widens both windows; it is on by default.
- Touch a stranded animal to **rescue** it: it leaps into your arms and rides
  along. Animals the water reaches first float away on a crate, unharmed but
  out of reach.
- The **water** rises faster the higher you climb and never falls far behind.
  With the water over your waist you have **1.5 seconds** to get out.
- **Live wires** (striped strip, bolt sign, sparks) end the run if you stand on
  or land on one. Jumping up through the ledge underneath is safe.
- Score = height + rescues. Lifetime rescues unlock sanctuary rooms, animal
  moods, climber outfits and a second district. Nothing is bought.

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

On a desktop use the keyboard; the mouse acts as a single finger.

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. Run a subset with
`-- --only=<text>`, for example `-- --only=test_climb`.

The automated play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/flood-shots 390x844
```

It writes screenshots and a `report.json` to the output folder and exits
non-zero on any failure or engine error. `tools/collect_evidence.sh` runs
everything and refreshes `docs/evidence/`; `tools/make_test_report.py` then
rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, game, results, sanctuary (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, progression rules
scripts/game/           simulation, building generator, reference climber (no rendering code)
scripts/ui/             screens, HUD, touch controls and all drawing code
kit/                    shared foundation: save file, audio, screen flow, widgets, test tools
data/                   tuning.json, chunks.json (authored building sections), catalog.json
assets/                 font (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, climb sweep, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

How the blueprint's subsystems map to code:

| Subsystem | Where |
|---|---|
| PlayerPlatformMotor | `FloodSim._run`, `_jump`, `_fall` (one-way ledges, coyote time, jump buffer, variable height) |
| RisingWater | `FloodSim._rise_water`, `water_speed`, `_check_water` |
| RoomChunkStack | `TowerGen` (seeded stack of authored sections, mirrored at random) |
| RescueAnimal | `FloodSim._check_animals` (exactly once per animal) |
| SanctuarySave | `Progress.bank_run`, `checkpoint`, `bank_interrupted` |
| HeightScore | `FloodSim._track_height` |
| CameraTracker | `TowerView.update_view` (the climber is clamped to the middle band of the screen) |

Game rules never touch nodes: `scripts/game/flood_sim.gd` is a fixed-step
simulation that the screens only read from. That is what makes the rules
testable without a display and identical at 30, 60 or 120 fps.

## Tuning and content

- All balance numbers live in `data/tuning.json`.
- Building sections are authored in `data/chunks.json`: ledges, sliding planks,
  animals, live wires, and a `route` naming the ledges of the guaranteed climb.
  Every section starts and ends on a centred ledge so any two stack.
- After changing either file, re-check that there are no dead ends:

```bash
godot --headless --path . --script res://tests/run_tests.gd -- --only=test_tower
```

```bash
godot --headless --path . --script res://tools/tower_report.gd
```

  The second command climbs every pooled building with the reference climber
  and rewrites `docs/tower_report.txt`.
- Sound is rendered by `tools/make_audio.py` (needs `numpy`, `scipy`,
  `soundfile`). Icons are rasterised from `icon.svg` by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Nunito font under the SIL Open Font License). The design
brief this was built from is kept as [GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
