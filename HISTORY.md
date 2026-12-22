# Rubber Hose Dishwasher — Change History

## 2026-12-22 — Milestone 1 — Design and project setup
- Wrote the [game design](docs/superpowers/specs/2026-12-22-rubber-hose-dishwasher-design.md) and [vertical slice plan](docs/superpowers/plans/2026-12-22-milestone-1-vertical-slice.md). Defined the kitchen shift, family budget and four-season campaign.
- Set up the Godot 4.8 project and headless test runner. Added Turkish and English content, shared data loading and a Steam service stub.

## 2026-12-22 — Milestone 1 — Run state, saves and presentation
- Added GameState, EconomyCalculator and EndlessScaler for household finances and year progression. Added morning snapshots and timeline loading through SaveManager.
- Added VisualActor for interchangeable sprite sequences, vintage film shaders and AudioManager for staged kitchen ambience and sound effects.

## 2026-12-22 — Milestone 1 — Kitchen shift and anomalies
- Built the shift timer, sink scrubbing, dish earnings, service window, escalating threat, shutter and bell response, and jumpscare overlay.
- Introduced AnomalyBase with the pot parry and seal puzzle. Added the kettle riddle, mug conversation, genie wishes and side interruption banner.

## 2026-12-22 — Milestone 1 — Family ledger and full game flow
- Added evening spending decisions, family outcomes, seasonal upgrades, game over and the transition from the first year into endless play.
- Connected the main menu, shift, ledger, shop and endings through MainFlow. Added Continue, timeline rewind and season previews.
- Documented launch steps, controls and tests in the [README](README.md) and sprite replacement in the [art swap guide](docs/ART_SWAP_GUIDE.md).

## 2026-12-22 — Milestone 1 — Code review fixes
- Fixed exported sprite discovery and duplicate frames. Restored normal dishes between anomalies, separated their counters and made the fast sponge upgrade affect scrubbing.
- Isolated preview saves, cleared stale history on new runs, removed future snapshots after rewind and rejected incomplete snapshots before changing live state.
- Fixed kettle jumpscare attribution, blocked earnings during jumpscares and preserved the failed-shift streak when skipping an empty shift.
- Added debt projections and the dismissal threshold to the ledger. Fixed locale fallback and remaining Turkish labels in English mode. Added [regression tests](tests/test_review_fixes.gd) for the 11 findings in `7900068`.

## 2026-12-22 — Project documentation and verification
- Added [STATE.md](STATE.md) and HISTORY.md using the CarDrift project format. Reconstructed the Milestone 1 entries from commits `6f376ac` through `7900068`.
- Six snapshot assertions failed in the restricted environment. With writable Godot user data, all 10 suites passed all 264 assertions. Godot reported 17 leaked objects and 6 resources still in use on exit.

## 2026-12-22 — Pre-rendered 3D dishroom view
- Modelled the 1933 dishroom in Blender with a script and procedural materials, and rendered it as game layers: lit room, unlit room, shutter, depth and prop positions.
- Added `DishroomView` and its shader: look left and right with parallax, sliding shutter, lamp flicker, mouse, keyboard and touch input. Added `tests/test_dishroom_view.gd`. The shift screen still uses the old background.

## 2026-12-22 — Three-wall shift pivot
- Rebuilt the kitchen shift as a first-person station with `LEFT`, `CENTER` and `RIGHT` walls. Dirty dishes are now finite and come through the shutter in batches that can contain the Milestone 1 anomalies. The [pivot spec](docs/superpowers/specs/2026-12-22-three-wall-shift-pivot.md) describes the rules.
- Added separate controllers for noise, vent, door, boiler pressure, shutter, sink water and clean rack under `scripts/systems/shift/`, driven by [KitchenShiftController](scripts/systems/shift/kitchen_shift_controller.gd). Added five shutter threats in `data/shutter_threats/`, seasonal `survival` blocks and Year 2+ survival scaling.
- Added four shop upgrades, the "new tonight" briefing, and rack bonus and jumpscare cause lines in the ledger. All new text exists in Turkish and English. The Day 1 chef's note now explains the peephole.
- Added 27 generated sound cues, left and right wall buses, looped sounds, directional captions and `SettingsService` for captions and reduced motion.
- Replaced `scenes/shift/service_window.tscn` and its script with `scripts/shift/room/`. Sponge strokes now depend on drag distance instead of the number of mouse events.
- Fixed the shutdown leak: sounds still playing at quit were counted as leaked. The game and the test runner now stop them first.
- Added `test_shift_controllers`, `test_shutter_threats`, `test_kitchen_shift` and `test_shift_view`. All 14 suites passed 1439 assertions with zero failures and no leak report.

## 2026-12-22 — Rendered dishroom in the three-wall shift
- Joined the Blender dishroom and the three-wall shift. [build_shift_walls.py](tools/blender/build_shift_walls.py) adds the gameplay props to the same 3D room and renders each wall lit, unlit and as depth, plus every moving part, the plate, the sponge and the kitchen behind the peephole, into `art/backgrounds/shift_walls/`.
- `WallBackdrop` now shows the rendered walls with lamp blending, a sliding shutter and parallax while turning. `RoomProp` and `PropPainter` draw the rendered moving parts and only the changing effects in code. Added `WallArt` as the reader of the rendered positions, and a plate shader that wipes dirt away where the sponge has been.
- Moved the clickable areas in `data/shift/wall_layout.json` onto the rendered props. Rules, keys, actions and strings did not change. The payout text moved to the rack, which now stands on the left side of its wall.
- Extended `test_shift_view` with checks for the pictures, their positions and the lamp. All 15 suites passed 1598 assertions with zero failures.
