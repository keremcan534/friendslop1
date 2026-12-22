# Rubber Hose Dishwasher — Project State

## Overview
- **Game:** Köpük ve Gölge — 1933 Bulaşıkhanesi (`friendslop1`). A single-player survival game where washing dishes pays the family's bills while a threat builds behind the service window.
- **Engine / Target:** Godot 4.8, 2D, Forward Plus | PC / Steam, 1920 × 1080 reference viewport.
- **Current Milestone:** Milestone 1 — Modular vertical slice.

## Milestone 1
- The playable loop runs from the main menu through a kitchen shift, evening family ledger and seasonal shop. Four 15-day seasons lead to the Day 60 ending and optional endless play from Year 2.
- Season Preview starts on Days 1, 16, 31, 46 or 60, or Year 2 Day 1. Use it to check late-game content without replacing the campaign.
- `PlatformService` tracks achievements and the best endless record in memory. Steam integration is still a stub.

## Active Scene
- `res://scenes/main/main_flow.tscn` is the startup scene. [MainFlow](scripts/main/main_flow.gd) swaps screens under `ScreenHost` and owns the timeline modal and vintage film overlay.
- `GameState` holds the run. `SaveManager` handles snapshots. `ContentDB`, `LocalizationService`, `PlatformService` and `AudioManager` provide shared services.
- Esc closes the timeline first. From a gameplay screen it returns to the menu.

## Implemented Features

### Three-wall kitchen shift
- The player pans between `LEFT`, `CENTER` and `RIGHT` walls (`A`/`D`, arrow keys, or the buttons at the screen edges). A tool works only on the wall in view. Dirty dishes are finite: look through the peephole, then pull the shutter for the next batch. Anomalies arrive inside those batches.
- [KitchenShiftController](scripts/systems/shift/kitchen_shift_controller.gd) owns the rules and runs on `advance(delta)`. [shift_scene.gd](scripts/shift/shift_scene.gd) is only the view. Every timing lives in `data/shift/`, `data/shutter_threats/` and the `survival` blocks in `data/seasons/seasons.json`.

| Threat | Wall | Answer | Jumpscare key |
| --- | --- | --- | --- |
| Vent crawler | RIGHT | Hit the grate with the broom | `vent_monster` |
| Doorway breather | LEFT | Light off until the footsteps fade | `door_monster` |
| Boiler pressure | RIGHT | Hold the valve; steam fogs the peephole | `heat_valve` |
| Staring too long | CENTER | Short looks only | `peephole_stare` |
| Bell Watcher | CENTER | Service bell | `shutter_bell_watcher` |
| Melody Fiend | CENTER | Hold the harmonica | `shutter_melody_fiend` |
| Grease Gremlin | CENTER | Wet rag | `shutter_grease_gremlin` |
| Blind Mimic | CENTER | Hold still, touch nothing | `shutter_blind_mimic` |
| Fast Lunger | CENTER | Slam the shutter | `shutter_fast_lunger` |

- Shared hazards: noise speeds every monster up. A neglected sink overflows, leaks to the left wall and shorts the light for a few seconds.
- Clean plates fill the rack on the right. A bundle of 5 can be cashed in for a bonus (`rack_banking_mode` in `data/shift/shift_config.json`).
- New upgrades: `clear_brass_peephole`, `wrapped_broom`, `brass_pressure_valve`, `oiled_shutter`.
- Sound cues are panned by wall and have a visual tell and an optional directional caption. `SettingsService` stores captions and reduced motion in `user://settings.cfg`, apart from the saves.
- Walls, props and monsters are drawn by code as placeholders. See the [pivot spec](docs/superpowers/specs/2026-12-22-three-wall-shift-pivot.md).

### Kitchen shift
- Hold the left mouse button and drag the sponge across dishes to earn money. The fast sponge upgrade reduces the strokes required. Normal dishes and resolved anomalies count separately.
- [ThreatController](scripts/systems/threat_controller.gd) advances through stages at 35, 70 and 100. A growing dirty pile accelerates the threat. The shutter slam and bell reduce it by 28 with a 3.5-second cooldown.
- At 100, the kitchen threat triggers a jumpscare. Combat and genie encounters cap background threat at 90. A jumpscare disables scrubbing and earnings.

### Anomalies
| Encounter | Player action |
| --- | --- |
| Chomping pot | Parry with right-click or Space, then scrub while stunned. Three bites trigger a jumpscare. |
| Sealed eye plate | Follow the indicated seal order. |
| Whispering kettle | Answer a localized riddle. A second wrong answer triggers a jumpscare. |
| Cracked mug | Talk to gain affinity and slow the threat while time continues to pass. |
| Magic lamp | Rub the lamp and choose cash, bill relief or silence. The genie can grant, refuse or attach a cost to the wish. |

### Household and progression
- At the ledger, allocate earnings to rent, food, seasonal bills and individual medicine for four family members. Check current and projected debt before committing.
- [EconomyCalculator](scripts/systems/economy_calculator.gd) checks family collapse and dismissal. Three consecutive failed shifts or debt of 120 or more can end the run.
- The season shop offers upgrades between seasons. [EndlessScaler](scripts/systems/endless_scaler.gd) controls difficulty beyond the first year.

### Content and presentation
- Turkish is the default. Switch to English in the main menu. UI, story and anomaly text live under `data/locales/{tr,en}/`. Shared definitions live in `data/anomalies/`, `data/family/`, `data/modifiers/` and `data/seasons/`.
- `VisualActor` loads numbered frames from `art/sprites/<entity_id>/<state>_01.png`. See the [art swap guide](docs/ART_SWAP_GUIDE.md) for replacement rules. Kitchen ambience follows the threat stage.
- [DishroomView](scripts/shift/dishroom_view.gd) (`scenes/shift/dishroom_view.tscn`) shows the realistic 1933 dishroom as a room the player can look around in. The layers in `art/backgrounds/dishroom/` are rendered from [the Blender script](tools/blender/build_dishroom.py). It pans by mouse edge, A/D, arrows or touch drag, moves the shutter, switches the lamp and emits `prop_pressed`. It is a standalone study of the room (run the scene with F6); the shift screen uses its own three-wall render of the same room.
- The shift screen shows that room as three pre-rendered walls. [build_shift_walls.py](tools/blender/build_shift_walls.py) adds the gameplay props to the Blender room and renders lit, unlit and depth pictures plus every moving part into `art/backgrounds/shift_walls/`, with their positions in `layout.json`. `WallBackdrop` shows the walls, `RoomProp` and `PropPainter` put the moving parts, needles, water and monsters on top, and `WallArt` is the only reader of `layout.json`. Clickable areas stay in `data/shift/wall_layout.json`.
- Monsters, anomalies and jumpscare faces are still ink drawings and sprites. The main menu still uses `kitchen_bg.png`.

## Persistence
- [SaveManager](scripts/autoload/save_manager.gd) stores morning snapshots under `user://saves`. Continue loads the latest morning. Rewinding discards later snapshots and restarts the selected shift.
- **New Game and the main menu's Endless start clear the main slot** (`slot_1`). Season Preview clears only `preview`.

## Verification
- 2026-12-22 (rendered shift walls) — Godot 4.8 stable passed 15 headless suites with 1598 assertions and zero failures. All three walls were checked in screenshots with the lamp on and off, the shutter half open, a leak, the door and vent monsters, high boiler pressure and while turning. The main states were also captured with the `gl_compatibility` renderer. A simulated mouse click on each of the 14 usable props, at the spot where it is drawn, triggered its own action. Not tested: a phone or tablet, frame rate on weak hardware, a packaged build and a shift played by a person.
- 2026-12-22 (three-wall shift) — Godot 4.8 stable passed 14 headless suites with 1439 assertions and zero failures, and reported no leaked objects or resources at exit. The game was also run with rendering and real mouse and key events from the main menu through a shift, a jumpscare, the ledger and the shop at 1280 × 720. Not tested: touch hardware, audible sound balance, a packaged build and a full campaign played by a person.
- 2026-12-22 — Godot 4.8 stable passed 10 headless suites with 264 assertions and zero failures with writable user data. Coverage includes boot, localization, economy, saves, encounters, shifts, home, shop, audiovisual components and end-to-end flow.
- That earlier run reported 17 leaked ObjectDB instances and 6 resources still in use at shutdown. The cause was sounds still playing at quit; it is fixed. That run did not verify interactive gameplay or a packaged build.
- From the project root, run `godot --headless --path . --script res://tests/test_runner.gd` with Godot 4.8 on PATH. Append `-- --suite test_review_fixes` to run only the review regressions.

## Next Up / Active Focus (Milestone 2 Candidates)
- Bring the monsters and anomalies closer to the look of the rendered room.
- Tune the three-wall shift with real players. The current numbers come from a simulated player.
- Run an interactive playtest pass across normal shifts, all 5 anomalies, timeline rewind, Day 60 ending, and Year 2+ endless play.
- Replace placeholder visuals with final Rubber Hose sprites following [docs/ART_SWAP_GUIDE.md](docs/ART_SWAP_GUIDE.md).
- Replace the in-memory `PlatformService` stub with real Steamworks integration and verify a packaged Windows build.

See [change history](HISTORY.md), [game design](docs/superpowers/specs/2026-12-22-rubber-hose-dishwasher-design.md) and [Milestone 1 plan](docs/superpowers/plans/2026-12-22-milestone-1-vertical-slice.md).