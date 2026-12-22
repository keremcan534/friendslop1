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

### Kitchen shift
- Hold the left mouse button and drag the sponge across dishes to earn money. The fast sponge upgrade reduces the strokes required. Normal dishes and resolved anomalies count separately.
- [ThreatController](scripts/systems/threat_controller.gd) advances through stages at 35, 70 and 100. A growing dirty pile accelerates the threat. The shutter and bell reduce it by 28 with a 3.5-second cooldown.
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
- [DishroomView](scripts/shift/dishroom_view.gd) (`scenes/shift/dishroom_view.tscn`) shows the realistic 1933 dishroom as a room the player can look around in. The layers in `art/backgrounds/dishroom/` are rendered from [the Blender script](tools/blender/build_dishroom.py). It pans by mouse edge, A/D, arrows or touch drag, moves the shutter, switches the lamp and emits `prop_pressed`. It is not wired into the shift screen yet; run the scene on its own (F6) to try it.

## Persistence
- [SaveManager](scripts/autoload/save_manager.gd) stores morning snapshots under `user://saves`. Continue loads the latest morning. Rewinding discards later snapshots and restarts the selected shift.
- **New Game and the main menu's Endless start clear the main slot** (`slot_1`). Season Preview clears only `preview`.

## Verification
- 2026-12-22 — Godot 4.8 stable passed 11 headless suites with 328 assertions and zero failures with writable user data. Coverage includes the dishroom view, boot, localization, economy, saves, encounters, shifts, home, shop, audiovisual components and end-to-end flow.
- Godot reported 17 leaked ObjectDB instances and 6 resources still in use at shutdown. The cause remains open. This run did not verify interactive gameplay or a packaged build.
- From the project root, run `godot --headless --path . --script res://tests/test_runner.gd` with Godot 4.8 on PATH. Append `-- --suite test_review_fixes` to run only the review regressions.

## Next Up / Active Focus (Milestone 2 Candidates)
- Identify and fix the 17 leaked ObjectDB instances and 6 resources still in use on shutdown.
- Run an interactive playtest pass across normal shifts, all 5 anomalies, timeline rewind, Day 60 ending, and Year 2+ endless play.
- Replace placeholder visuals with final Rubber Hose sprites following [docs/ART_SWAP_GUIDE.md](docs/ART_SWAP_GUIDE.md).
- Replace the in-memory `PlatformService` stub with real Steamworks integration and verify a packaged Windows build.

See [change history](HISTORY.md), [game design](docs/superpowers/specs/2026-12-22-rubber-hose-dishwasher-design.md) and [Milestone 1 plan](docs/superpowers/plans/2026-12-22-milestone-1-vertical-slice.md).