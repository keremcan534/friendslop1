# Milestone 1 — Rubber Hose Anomali Bulaşıkçısı (`friendslop1`) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a complete, playable Godot 4.8 (2D) modular vertical slice of the Rubber Hose 1930s FNAF × Papers, Please dishwasher horror game — including Godot 4.8 installation, TR+EN localization, 60-day/4-season + Year 2+ Endless economy, timeline save/rewind, AI-generated Rubber Hose visuals & retro audio, hybrid sink + background FNAF threat gameplay, all 5 anomaly archetypes (including Aladdin's Lamp Genie), and the Evening Family Ledger + End-of-Season Shop.

**Architecture:** Clean Godot 4 (2D, GDScript) modular architecture split into six autoload services (`GameState`, `SaveManager`, `ContentDB`, `LocalizationService`, `AudioManager`, `PlatformService`), three pure-logic systems (`EconomyCalculator`, `EndlessScaler`, `ThreatController`) testable headlessly, a folder-convention `VisualActor` wrapper (AI transparent PNG frames + `AnimationPlayer` Rubber Hose squash/stretch + 1930s film grain/ink shaders), and two primary gameplay screens (`ShiftScene` with non-blocking `AnomalyBase` slots + `HomeLedgerScene` / `SeasonShopScene`) coordinated by `MainFlow`.

**Tech Stack:** Godot 4.8-stable (Windows x64, 2D, GDScript), Python 3.14 (asset/audio pipeline helper scripts), AI image generation (`image-generator`), Git / GitHub (`keremcan534/friendslop1`).

**Spec:** `docs/superpowers/specs/2026-12-22-rubber-hose-dishwasher-design.md`

## Global Constraints

- Engine pinned to **Godot 4.8-stable (Windows x64, 2D, GDScript)** installed at `%LOCALAPPDATA%\Godot4\Godot_v4.8-stable_win64.exe` (and console exe) with User `PATH` updated; all project files remain plain text (`.tscn`, `.tres`, `.gd`, `.json`).
- Viewport locked to **1920×1080 (16:9)** with `canvas_items` stretch scaling; desktop PC (Steam) mouse-first controls with optional keyboard shortcuts (`Space`/RMB parry, `Esc` pause/menu).
- **TR + EN bilingual architecture** from day one (`data/locales/tr/`, `data/locales/en/`); default startup locale is `tr`, switchable live to `en`; fonts must render Turkish diacritics (`ğ ş ı İ ö ü ç`); save files store IDs only, never raw localized strings.
- **Zero graphic family deaths:** member `health <= 0` transitions to `hospitalized` (never dead); Game Over occurs at `>= 2` members `hospitalized`/`departed` (**Family Collapsed**) or `>= 3` consecutive failed shifts / debt threshold (**Fired**).
- **Mandatory jumpscare penalty + Papers, Please Timeline Rewind:** jumpscares end the shift immediately and write a mandatory hospital/broken-dish fine to the Evening Ledger (no free instant shift retry); players may rewind to any prior morning snapshot from `SaveManager`.
- **Non-blocking anomaly contract & fair FNAF threat:** top Service Window shutter/bell stays clickable during `chat`, `riddle`, and `puzzle`; during `combat` and `genie`, background Kitchen Threat caps at `90.0` so unfair simultaneous dual-jumpscares cannot happen.
- **Visual-logic decoupling (`VisualActor`):** entity hitboxes and scrub zones bind to fixed logical bounds, never PNG dimensions; AI PNG frames load by folder convention `res://art/sprites/<entity_id>/<state>_XX.png`.

## Review Focus

1. **Missing locale key or riddle entry when switching TR ↔ EN:** Switching language mid-session or requesting an ID missing in one locale must fall back cleanly to the alternate locale or key ID without null crashes or broken UI. *(Pinned in Task 2)*
2. **Corrupt save JSON or Timeline Rewind state leakage:** A truncated/malformed snapshot file must return a clean error without deleting intact snapshots, and rewinding from Day N to Day K must fully restore Day K's immutable morning state (cash, family, flags, upgrades) with zero leakage from later days. *(Pinned in Task 3)*
3. **Zero/negative cash and toggle combinations in Evening Ledger:** Toggling Rent, Food (`full`/`half`/`none`), Seasonal Bill, and multiple per-member Medicine checkboxes with insufficient cash must never underflow or allow unpayable negative balances beyond explicit debt rules. *(Pinned in Task 3 & Task 8)*
4. **Swapped PNG resolutions or missing animation states in `VisualActor`:** Replacing a PNG with a larger/smaller image or requesting a state with 0 PNG frames must render a graceful fallback and keep logical collision/interaction bounds unchanged. *(Pinned in Task 4)*
5. **Overflowing dirty stack during active `combat` or `genie` encounter:** Even at maximum stack overflow, `ThreatController` must hold background threat at `<= 90.0` during `combat`/`genie`, resume immediately when the anomaly finishes, and never block Service Window countermeasure clicks during `chat`/`riddle`/`puzzle`. *(Pinned in Task 5 & Task 6)*

---

### Task 1: Godot 4.8 Stable Setup, Project Scaffolding & Headless Test Runner

**Files:**
- Create: `.gitignore`
- Create: `project.godot`
- Create: `default_bus_layout.tres`
- Create: `tests/test_runner.gd`
- Create: `tests/test_boot.gd`

**Interfaces:**
- Consumes: Windows PowerShell + `gh` CLI (`godotengine/godot` release `4.8-stable`)
- Produces:
  - Installed `%LOCALAPPDATA%\Godot4\Godot_v4.8-stable_win64_console.exe` on User `PATH`
  - Headless test CLI: `Godot_v4.8-stable_win64_console.exe --headless --path d:\friendslop --script res://tests/test_runner.gd -- [--suite <suite_name>]` (exits `0` on all pass, `1` on any failure)
  - Test helper API in `tests/test_runner.gd`: `assert_true(cond, msg)`, `assert_eq(a, b, msg)`, `assert_approx(a, b, eps, msg)`
  - Audio buses in `default_bus_layout.tres`: `Master`, `SFX`, `Ambience`, `UI`, `Jumpscare`

- [ ] **Step 1: Download and install Godot 4.8-stable Windows x64 into `%LOCALAPPDATA%\Godot4` and add to User PATH**

Run via PowerShell:
```powershell
New-Item -ItemType Directory -Force "$env:LOCALAPPDATA\Godot4" | Out-Null
gh release download 4.8-stable --repo godotengine/godot --pattern "Godot_v4.8-stable_win64.exe.zip" --dir "$env:TEMP" --clobber
Expand-Archive -Path "$env:TEMP\Godot_v4.8-stable_win64.exe.zip" -DestinationPath "$env:LOCALAPPDATA\Godot4" -Force
$p = [Environment]::GetEnvironmentVariable("Path", "User")
if ($p -notlike "*$env:LOCALAPPDATA\Godot4*") { [Environment]::SetEnvironmentVariable("Path", "$p;$env:LOCALAPPDATA\Godot4", "User") }
```
Verify: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --version` outputs `4.8.stable.official...`.

- [ ] **Step 2: Write the failing boot test `tests/test_boot.gd`**

Define `run(t) -> void` asserting:
- `ProjectSettings.get_setting("display/window/size/viewport_width") == 1920`
- `ProjectSettings.get_setting("display/window/size/viewport_height") == 1080`
- `AudioServer.get_bus_index("SFX") != -1`, `"Ambience" != -1`, `"UI" != -1`, `"Jumpscare" != -1`

- [ ] **Step 3: Create `tests/test_runner.gd` and run it to confirm `test_boot` fails before `project.godot` exists**

Implement `tests/test_runner.gd` extending `SceneTree`: parses `--suite <name>` from `OS.get_cmdline_user_args()`, discovers `res://tests/test_*.gd` (or selected suite), executes each test script's `run(self)` method, prints `PASS`/`FAIL` summary, and calls `quit(0)` or `quit(1)`.
Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_boot`
Expected: FAIL (missing `project.godot` / settings).

- [ ] **Step 4: Create `.gitignore`, `project.godot`, and `default_bus_layout.tres`**

Configure `.gitignore` (ignore `.godot/`, `*.import` cache artifacts as appropriate — actually keep `.godot/` ignored, keep `.gd`, `.tscn`, `.tres`, `.json`, `.png`, `.wav`, `.gdshader` tracked).
Configure `project.godot` with `config_version=5`, `config/name="Rubber Hose Dishwasher (friendslop1)"`, `1920x1080` viewport, `window/stretch/mode="canvas_items"`, `audio/buses/default_bus_layout="res://default_bus_layout.tres"`, and folder scaffolding under `art/`, `audio/`, `data/`, `scenes/`, `scripts/`.
Configure `default_bus_layout.tres` with `Master`, `SFX`, `Ambience`, `UI`, `Jumpscare`.

- [ ] **Step 5: Run `test_boot` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_boot`
Expected: `PASS` and exit code `0`.

- [ ] **Step 6: Commit**

```powershell
git add .gitignore project.godot default_bus_layout.tres tests/test_runner.gd tests/test_boot.gd
git commit -m "chore: scaffold Godot 4.8 project and headless test runner"
```

---

### Task 2: Localization (`LocalizationService`), Data Database (`ContentDB`) & Steam Hook (`PlatformService`)

**Files:**
- Create: `scripts/autoload/localization_service.gd`
- Create: `scripts/autoload/content_db.gd`
- Create: `scripts/autoload/platform_service.gd`
- Create: `data/seasons/seasons.json`
- Create: `data/anomalies/anomalies.json`
- Create: `data/family/family.json`
- Create: `data/modifiers/modifiers.json`
- Create: `data/locales/tr/ui.json`, `data/locales/tr/anomalies.json`, `data/locales/tr/story.json`
- Create: `data/locales/en/ui.json`, `data/locales/en/anomalies.json`, `data/locales/en/story.json`
- Modify: `project.godot` (register autoloads `LocalizationService`, `ContentDB`, `PlatformService`)
- Test: `tests/test_content_and_l10n.gd`

**Interfaces:**
- Consumes: `tests/test_runner.gd`
- Produces:
  - `LocalizationService` (Autoload):
    - `signal locale_changed(new_locale: String)`
    - `get_locale() -> String` (default `"tr"`)
    - `set_locale(locale: String) -> void` (accepts `"tr"` or `"en"`, falls back to `"tr"` on invalid)
    - `tr_key(key: String, vars: Dictionary = {}) -> String` (falls back `"tr"` ↔ `"en"`, then returns `key` if missing everywhere)
    - `get_locale_bundle(domain: String) -> Dictionary` (`"ui"`, `"anomalies"`, `"story"`)
  - `ContentDB` (Autoload):
    - `get_season_for_day(day_in_year: int) -> Dictionary` (`1..15` spring, `16..30` summer, `31..45` autumn, `46..60` winter)
    - `get_anomaly_def(anomaly_id: String) -> Dictionary`
    - `get_all_anomalies() -> Array`
    - `get_riddle_pool(locale: String) -> Array`
    - `get_chat_script(anomaly_id: String, locale: String) -> Dictionary`
    - `get_genie_wishes(locale: String) -> Array`
    - `get_family_profiles() -> Array` (`spouse`, `mother_in_law`, `older_child`, `younger_child`)
    - `get_evening_event(season_id: String, day: int, locale: String) -> Dictionary`
    - `get_shift_note(season_id: String, day: int, locale: String) -> Dictionary`
    - `get_upgrades() -> Array` & `get_chef_modifiers() -> Array`
  - `PlatformService` (Autoload):
    - `unlock_achievement(id: String) -> void`, `submit_endless_record(days: int) -> void`, `is_steam_active() -> bool` (stub returns `false` until `GodotSteam` added)

- [ ] **Step 1: Write the failing test `tests/test_content_and_l10n.gd`**

Assert:
- Default locale is `"tr"`; `tr_key("menu.new_game")` contains Turkish text and renders diacritics intact (`ğ ş ı İ ö ü ç` round-trip check).
- Switching to `"en"` emits `locale_changed("en")` and returns English text for `"menu.new_game"`.
- **Review Focus #1:** `tr_key("nonexistent.key")` returns `"nonexistent.key"` (never null/crash); a key present in `"tr"` but missing in `"en"` falls back to `"tr"`.
- `ContentDB.get_season_for_day(1).id == "spring"`, `(16).id == "summer"`, `(31).id == "autumn"`, `(46).id == "winter"`, `(60).id == "winter"`.
- `ContentDB.get_all_anomalies()` contains all 5 archetypes: `chomping_pot` (`combat`), `sealed_eye_plate` (`puzzle`), `whispering_kettle` (`riddle`), `cracked_mug` (`chat`), `magic_lamp` (`genie`).
- `ContentDB.get_riddle_pool("tr").size() >= 6` and `get_riddle_pool("en").size() >= 6`; each riddle has 3 choices and valid `correct_index`.
- `ContentDB.get_genie_wishes("tr").size() == 3` and `get_genie_wishes("en").size() == 3`.
- `ContentDB.get_family_profiles()` returns exact 4 IDs: `["spouse", "mother_in_law", "older_child", "younger_child"]`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_content_and_l10n`
Expected: FAIL (autoloads and data files missing).

- [ ] **Step 3: Author JSON data files (`data/seasons/`, `data/anomalies/`, `data/family/`, `data/modifiers/`, `data/locales/tr/`, `data/locales/en/`)**

Include authentic Turkish & English content:
- 4 seasons (`spring`: base bill 10, `summer`: AC bill 22, `autumn`: school/prep bill 20, `winter`: heating bill 34) + extreme weather definitions (`great_freeze`, `blackout_summer`, `autumn_flu`, `spring_flood`).
- 5 anomaly definitions with base reward, tip bonus, threat penalties, and archetype tags.
- 4 family profiles (`spouse`, `mother_in_law`, `older_child`, `younger_child`).
- 5 upgrades (`fast_sponge`, `warning_bell`, `home_insulation`, `ac_efficiency`, `medicine_kit`) and 4 daily chef modifiers (`no_hot_water`, `vip_anomaly_night`, `strict_inspection`, `broken_light`).
- Rich TR & EN locale pools: UI strings, >=6 natural riddles per language, 3-turn empathetic chat script for `cracked_mug`, 3 Aladdin's Lamp genie wishes (`fill_register`, `erase_seasonal_bill`, `silence_kitchen`) with `accepted`/`refused`/`monkey_paw` lines, shift-start notes, and evening family/story event cards across all 4 seasons.

- [ ] **Step 4: Implement `LocalizationService`, `ContentDB`, `PlatformService` and register them in `project.godot`**

Implement exact methods in the Interfaces block; load JSON via `FileAccess.get_file_as_string` + `JSON.parse_string` with clear error reporting on malformed JSON.

- [ ] **Step 5: Run `test_content_and_l10n` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_content_and_l10n`
Expected: `PASS` and exit code `0`.

- [ ] **Step 6: Commit**

```powershell
git add project.godot data/ scripts/autoload/localization_service.gd scripts/autoload/content_db.gd scripts/autoload/platform_service.gd tests/test_content_and_l10n.gd
git commit -m "feat: add TR/EN localization, ContentDB, and Steam service stub"
```

---

### Task 3: Core State (`GameState`), Economy (`EconomyCalculator`), Endless Scaling (`EndlessScaler`) & Timeline Save (`SaveManager`)

**Files:**
- Create: `scripts/autoload/game_state.gd`
- Create: `scripts/systems/economy_calculator.gd`
- Create: `scripts/systems/endless_scaler.gd`
- Create: `scripts/autoload/save_manager.gd`
- Modify: `project.godot` (register autoloads `GameState`, `SaveManager`)
- Test: `tests/test_economy_and_save.gd`

**Interfaces:**
- Consumes: `ContentDB` (Task 2)
- Produces:
  - `GameState` (Autoload):
    - Properties: `year: int`, `day_in_year: int` (`1..60`), `total_days: int`, `cash: int`, `debt: int`, `consecutive_failed_shifts: int`, `endless_mode_unlocked: bool`, `is_endless_run: bool`, `family: Dictionary` (`id -> {health, hunger, morale, status}`), `anomaly_affinity: Dictionary`, `story_flags: Dictionary`, `owned_upgrades: Array[String]`, `active_day_effects: Dictionary` (e.g. `erase_seasonal_bill`, `next_day_haunted`, `chef_modifier`, `extreme_weather`), `last_shift_summary: Dictionary`
    - Methods: `start_new_game(start_year := 1, start_day := 1, endless := false) -> void`, `get_current_season_id() -> String`, `is_season_end_day() -> bool` (true on days 15, 30, 45, 60), `is_year_end_day() -> bool` (true on day 60), `advance_to_next_day() -> void` (rolls Day 60 → Year+1 Day 1 & applies `EndlessScaler`), `apply_upgrade(upgrade_id: String, cost: int) -> bool`, `to_dict() -> Dictionary`, `from_dict(data: Dictionary) -> void`
  - `EconomyCalculator` (`class_name EconomyCalculator`):
    - `static func compute_night_bill(state_dict: Dictionary, season_def: Dictionary, selections: Dictionary) -> Dictionary` (inputs: `pay_rent: bool`, `food_tier: String` `"full"|"half"|"none"`, `pay_seasonal: bool`, `medicine_targets: Array[String]`; returns `{total_cost, seasonal_cost, net_cash_after, can_afford, debt_added}`)
    - `static func apply_evening_resolution(state: Node, selections: Dictionary) -> Dictionary` (updates cash/debt, member health/hunger/morale; clamps `health <= 0` to `0` + `status = "hospitalized"` (never dead); evaluates `game_over_reason: "" | "family_collapsed" | "fired"`)
  - `EndlessScaler` (`class_name EndlessScaler`):
    - `static func get_inflation_multiplier(year: int) -> float` (`1.0` in Year 1; `+0.25` per additional year)
    - `static func get_seasonal_bill_cost(base_cost: int, year: int, weather_id: String, owned_upgrades: Array) -> int` (applies inflation, `great_freeze` 2× winter heating, `home_insulation` -25% winter, `ac_efficiency` -25% summer)
    - `static func roll_day_modifiers(year: int, season_id: String, day_in_year: int, rng_seed: int) -> Dictionary` (`{chef_modifier, extreme_weather, enable_dual_anomaly}`)
  - `SaveManager` (Autoload):
    - `save_morning_snapshot(slot_id: String = "slot_1", base_dir: String = "user://saves") -> String` (returns `snapshot_id`, writes immutable `day_YYYY_DDD.json` containing IDs only)
    - `list_snapshots(slot_id: String = "slot_1", base_dir: String = "user://saves") -> Array[Dictionary]`
    - `rewind_to_snapshot(snapshot_id: String, slot_id: String = "slot_1", base_dir: String = "user://saves") -> Dictionary` (`{ok: bool, error: String}`)

- [ ] **Step 1: Write the failing test `tests/test_economy_and_save.gd`**

Assert:
- `start_new_game()` initializes Year 1 Day 1 (`spring`), 4 family members at healthy defaults, empty upgrades.
- Day 60 `advance_to_next_day()` rolls over to `year == 2`, `day_in_year == 1`, `total_days == 61`, `endless_mode_unlocked == true`, and enables Year 2 inflation (`1.25`) + dual-anomaly flag.
- `is_season_end_day()` is `true` for Days 15, 30, 45, 60 and `false` for Day 14.
- Jumpscare shift summary writes mandatory penalty (`hospital_fine > 0`) and increments `consecutive_failed_shifts`; 3 consecutive failed shifts triggers `game_over_reason == "fired"`.
- Per-member medicine triage: selecting `medicine_targets = ["mother_in_law"]` heals only `mother_in_law` and charges 1 medicine unit; `erase_seasonal_bill = true` zeroes seasonal bill cost.
- Zero graphic death: starving/freezing member reaching `health <= 0` becomes `status == "hospitalized"` (never `"dead"`); 2 members in `"hospitalized"` triggers `game_over_reason == "family_collapsed"`.
- **Review Focus #2:** Saving morning snapshots on Day 1 and Day 2 (with different cash/flags/upgrades), mutating state on Day 3, then `rewind_to_snapshot(day_1_id)` fully restores Day 1 cash/flags/upgrades with zero Day 3 leakage; loading a manually corrupted JSON file returns `{ok: false, error: ...}` without deleting Day 1 snapshot.
- **Review Focus #3:** Requesting `pay_rent = true`, `food_tier = "full"`, `pay_seasonal = true`, and 2 medicines when `cash == 5` returns `can_afford == false` and refuses unpayable checkout without integer underflow.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_economy_and_save`
Expected: FAIL.

- [ ] **Step 3: Implement `EndlessScaler`, `EconomyCalculator`, `GameState`, and `SaveManager` + register autoloads in `project.godot`**

Ensure `SaveManager` uses isolated `base_dir` parameter so tests write cleanly to `user://test_saves` without polluting real player saves. Ensure `GameState.to_dict()` stores IDs only (never localized strings).

- [ ] **Step 4: Run `test_economy_and_save` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_economy_and_save`
Expected: `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add project.godot scripts/autoload/game_state.gd scripts/autoload/save_manager.gd scripts/systems/economy_calculator.gd scripts/systems/endless_scaler.gd tests/test_economy_and_save.gd
git commit -m "feat: add GameState, EconomyCalculator, EndlessScaler, and timeline SaveManager"
```

---

### Task 4: AI Rubber Hose Asset Pipeline (`VisualActor`), 1930s Shaders & Audio Layer (`AudioManager`)

**Files:**
- Create: `tools/generate_audio_assets.py` (synthesizes crisp retro WAV SFX & ambience: scrub, water splash, plate ding, shutter slam, service bell, heartbeat, eerie whisper, parry clang, bite crunch, genie whoosh, jumpscare sting)
- Create: `tools/prepare_sprites.py` (processes AI-generated images into transparent, consistent-palette PNGs under `art/sprites/<entity>/<state>_01.png` + deterministic fallback Rubber Hose inked sprites if offline)
- Create: `art/backgrounds/kitchen_bg.png`, `art/backgrounds/home_ledger_bg.png` (generated via `image-generator` in 1930s Rubber Hose sepia/ink style!)
- Create: `art/sprites/*/*.png` (AI-generated + transparent Rubber Hose sprites for `dish_normal`, `sponge`, `chomping_pot`, `sealed_eye_plate`, `whispering_kettle`, `cracked_mug`, `magic_lamp`, `genie`, `kitchen_shadow`, `family_*`)
- Create: `audio/sfx/*.wav`, `audio/ambience/*.wav`
- Create: `art/shaders/vintage_film.gdshader`
- Create: `art/shaders/ink_wobble.gdshader`
- Create: `scenes/actors/visual_actor.tscn`
- Create: `scripts/actors/visual_actor.gd`
- Create: `scripts/autoload/audio_manager.gd`
- Modify: `project.godot` (register autoload `AudioManager`)
- Test: `tests/test_visual_and_audio.gd`

**Interfaces:**
- Consumes: `default_bus_layout.tres` (Task 1)
- Produces:
  - `VisualActor` (`scenes/actors/visual_actor.tscn`, `class_name VisualActor`):
    - Exports: `entity_id: String`, `target_display_size: Vector2` (fixed visual box; logical hitboxes remain external/fixed)
    - Methods: `set_entity(new_entity_id: String) -> void`, `play_state(state_name: String, loop := true) -> void`, `trigger_squash_stretch(intensity := 1.0) -> void`, `get_loaded_frame_count(state_name: String) -> int`
    - Convention: automatically scans `res://art/sprites/<entity_id>/<state>_XX.png`, builds `SpriteFrames` at runtime (or renders clean 1930s inked fallback texture when missing), applies `ink_wobble.gdshader` and `AnimationPlayer` rubber-hose idle bounce.
  - `AudioManager` (Autoload):
    - `play_sfx(sfx_id: String, pitch_jitter := 0.05) -> void`
    - `set_ambience_stage(stage: int) -> void` (`0..3`)
    - `play_jumpscare() -> void`
    - `stop_all_ambience() -> void`
  - Shaders: `vintage_film.gdshader` (uniforms `grain_strength`, `vignette_strength`, `flicker_intensity`), `ink_wobble.gdshader` (uniform `wobble_speed`, `wobble_amount`)

- [ ] **Step 1: Write the failing test `tests/test_visual_and_audio.gd`**

Assert:
- Instantiating `VisualActor` with `entity_id = "chomping_pot"` loads >=1 frame for `"idle"` and fits display inside `target_display_size` without mutating a sibling `CollisionShape2D` size.
- **Review Focus #4:** Calling `set_entity("missing_entity_xyz")` and `play_state("nonexistent_state")` never crashes, sets a valid non-null fallback texture, and preserves `target_display_size`; swapping a 64×64 PNG vs 512×512 PNG yields identical logical bounds.
- `AudioManager.play_sfx("scrub")`, `set_ambience_stage(2)`, and `play_jumpscare()` execute cleanly on the expected buses (`SFX`, `Ambience`, `Jumpscare`) without null stream errors.
- `vintage_film.gdshader` and `ink_wobble.gdshader` compile without shader load errors.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_visual_and_audio`
Expected: FAIL.

- [ ] **Step 3: Generate 1930s Rubber Hose visual assets (AI `image-generator` + `tools/prepare_sprites.py`) and retro WAV audio (`tools/generate_audio_assets.py`)**

Generate authentic 1930s Fleischer/Rubber Hose vintage ink-and-cream backgrounds (`kitchen_bg.png`, `home_ledger_bg.png`) and key character/dish sprites (Chomping Pot, Sealed Eye Plate, Whispering Kettle, Cracked Mug, Magic Lamp & Genie, Kitchen Shadow Jumpscare, Normal Plate & Sponge), strip backgrounds to clean alpha PNGs under `art/sprites/<entity>/<state>_01.png`, and run `python tools/generate_audio_assets.py` to generate all WAV files under `audio/sfx/` and `audio/ambience/`.

- [ ] **Step 4: Implement shaders, `VisualActor`, and `AudioManager` + register `AudioManager` in `project.godot`**

Implement `vintage_film.gdshader`, `ink_wobble.gdshader`, `scenes/actors/visual_actor.tscn` + `scripts/actors/visual_actor.gd`, and `scripts/autoload/audio_manager.gd`.

- [ ] **Step 5: Run `test_visual_and_audio` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_visual_and_audio`
Expected: `PASS` and exit code `0`.

- [ ] **Step 6: Commit**

```powershell
git add project.godot tools/ art/ audio/ scenes/actors/ scripts/actors/ scripts/autoload/audio_manager.gd tests/test_visual_and_audio.gd
git commit -m "feat: add AI Rubber Hose VisualActor pipeline, 1930s shaders, and AudioManager"
```

---

### Task 5: Background Threat (`ThreatController`), Scrubbing Sink & Core Shift Loop (`ShiftScene`)

**Files:**
- Create: `scripts/systems/threat_controller.gd`
- Create: `scenes/shift/dish_plate.tscn`
- Create: `scripts/shift/dish_plate.gd`
- Create: `scenes/shift/service_window.tscn`
- Create: `scripts/shift/service_window.gd`
- Create: `scenes/shift/jumpscare_overlay.tscn`
- Create: `scripts/shift/jumpscare_overlay.gd`
- Create: `scenes/shift/shift_scene.tscn`
- Create: `scripts/shift/shift_scene.gd`
- Test: `tests/test_shift_and_threat.gd`

**Interfaces:**
- Consumes: `GameState`, `ContentDB`, `LocalizationService`, `VisualActor`, `AudioManager`
- Produces:
  - `ThreatController` (`class_name ThreatController`):
    - Signals: `stage_changed(stage: int)`, `jumpscare_triggered()`
    - Properties: `threat: float` (`0.0..100.0`), `active_archetype: String` (`"" | "combat" | "puzzle" | "riddle" | "chat" | "genie"`), `frozen_for_shift: bool`
    - Methods: `tick(delta: float, dirty_pile_count: int, pile_threshold: int) -> void`, `add_threat(amount: float) -> void`, `activate_countermeasure() -> bool` (reduces threat by 28.0, enforces 3.5s cooldown), `get_stage() -> int` (`0` for 0–34, `1` for 35–69, `2` for 70–99, `3` for 100)
  - `DishPlate` (`scenes/shift/dish_plate.tscn`):
    - Signal: `cleaned(wage: int)`
    - Methods: `setup(base_wage: int, scrub_speed_mult := 1.0) -> void`, `scrub_at_local_pos(pos: Vector2, radius := 42.0) -> float` (returns `0.0..1.0` coverage; emits `cleaned` at `>= 0.95`)
  - `ShiftScene` (`scenes/shift/shift_scene.tscn`):
    - Signal: `shift_finished(summary: Dictionary)` (`{dishes_washed, dish_earnings, anomaly_tips, jumpscared, hospital_fine, story_choices}`)
    - Methods: `start_shift() -> void`, `mount_anomaly(anomaly_scene: Node, archetype: String) -> void`, `trigger_jumpscare(source_id: String) -> void`
    - Layout: 1920×1080 matching spec — top Service Window (`y: 0..220`) always clickable above sink layer (`y: 230..980`), Left Dirty Stack, Center Primary Sink Slot + Optional Side-Interrupt Banner slot, Right Clean Rack + Bell, Shift-Start Service Note overlay card.

- [ ] **Step 1: Write the failing test `tests/test_shift_and_threat.gd`**

Assert:
- `DishPlate`: scrubbing across all dirt cells reaches `>= 0.95` and emits `cleaned(base_wage)` exactly once.
- `ThreatController`: dirty pile > threshold escalates threat across Stages 0 → 1 (35) → 2 (70) → 3 (100, emits `jumpscare_triggered`).
- `ThreatController.activate_countermeasure()` drops threat by 28.0 and rejects immediate repeat during cooldown.
- **Review Focus #5:** When `active_archetype` is `"combat"` or `"genie"` and dirty pile overflows for 30s, `threat` stays capped at `<= 90.0` and `jumpscare_triggered` does NOT fire; clearing `active_archetype = ""` allows escalation past 90 to 100. When `active_archetype` is `"chat"`, `"riddle"`, or `"puzzle"`, threat continues rising AND `activate_countermeasure()` remains allowed.
- `ShiftScene.trigger_jumpscare("kitchen_shadow")` ends shift and emits `shift_finished` with `jumpscared == true` and `hospital_fine > 0`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_shift_and_threat`
Expected: FAIL.

- [ ] **Step 3: Implement `ThreatController`, `DishPlate`, `ServiceWindow`, `JumpscareOverlay`, and `ShiftScene`**

Implement grid-cell dirt scrubbing (`4×4` dirt patches with visual foam/sparkle feedback), Service Window Rubber Hose eyes/tendrils + clickable Shutter/Bell countermeasure, Shift-Start Service Note card (reads `ContentDB.get_shift_note`), and `ShiftScene` shift clock (default 150s configurable for fast testing), pileup spawning, and `fast_sponge` / `warning_bell` upgrade hooks.

- [ ] **Step 4: Run `test_shift_and_threat` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_shift_and_threat`
Expected: `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add scripts/systems/threat_controller.gd scenes/shift/ scripts/shift/ tests/test_shift_and_threat.gd
git commit -m "feat: implement ThreatController, scrubbing sink, and core ShiftScene"
```

---

### Task 6: Anomaly Contract (`AnomalyBase`) + Combat (`ChompingPot`) & Puzzle (`SealedEyePlate`)

**Files:**
- Create: `scripts/anomalies/anomaly_base.gd`
- Create: `scenes/anomalies/combat_anomaly.tscn`
- Create: `scripts/anomalies/combat_anomaly.gd`
- Create: `scenes/anomalies/puzzle_anomaly.tscn`
- Create: `scripts/anomalies/puzzle_anomaly.gd`
- Test: `tests/test_anomalies_action.gd`

**Interfaces:**
- Consumes: `VisualActor`, `AudioManager`, `LocalizationService`, `ContentDB`, `ShiftScene`
- Produces:
  - `AnomalyBase` (`class_name AnomalyBase`, extends `Control`):
    - Signal: `resolved(result: Dictionary)` (`{anomaly_id, archetype, success: bool, reward: int, threat_delta: float, affinity_delta: int, trigger_jumpscare: bool, special_effect: Dictionary}`)
    - Signal: `threat_pulse(delta: float)` (emitted mid-encounter on mistakes without ending anomaly yet)
    - Methods: `setup(anomaly_def: Dictionary, context: Dictionary = {}) -> void`
  - `CombatAnomaly` (`chomping_pot`): `attempt_parry() -> bool`, `scrub_stunned(amount: float) -> void`, `get_bites_taken() -> int` (3 bites → `resolved` with `trigger_jumpscare = true`; scrubbing to 1.0 → `resolved` with `success = true`)
  - `PuzzleAnomaly` (`sealed_eye_plate`): `get_expected_order() -> Array[int]`, `interact_symbol(symbol_index: int) -> bool` (correct sequence solves; wrong symbol emits `threat_pulse(+14.0)` and resets step)

- [ ] **Step 1: Write the failing test `tests/test_anomalies_action.gd`**

Assert:
- `CombatAnomaly`: parrying during `telegraph` transitions to `stunned`, scrubbing during `stunned` to 100% emits `resolved` with `success == true`, `reward > 0`, `trigger_jumpscare == false`.
- `CombatAnomaly`: missing 3 telegraphed lunges results in `get_bites_taken() == 3` and emits `resolved` with `trigger_jumpscare == true`.
- `PuzzleAnomaly`: interacting with `get_expected_order()` in exact sequence emits `resolved` with `success == true`, `reward > 0`.
- `PuzzleAnomaly`: interacting with wrong symbol emits `threat_pulse` with `delta > 0` and does NOT solve.
- Both anomaly scenes sit strictly inside the sink layer bounds (`y >= 220`, never covering the top Service Window countermeasure area).

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_anomalies_action`
Expected: FAIL.

- [ ] **Step 3: Implement `AnomalyBase`, `CombatAnomaly` (Dişli Tencere), and `PuzzleAnomaly` (Mühürlü Göz Tabağı)**

Wire `VisualActor` state transitions (`idle`, `telegraph`, `stunned`, `bite`, `clean`), RMB/`Space` parry button + clickable on-screen Parry control for mouse-only accessibility, visual eye-gaze sequence cues for the puzzle, and SFX cues via `AudioManager`.

- [ ] **Step 4: Run `test_anomalies_action` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_anomalies_action`
Expected: `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add scripts/anomalies/anomaly_base.gd scenes/anomalies/combat_anomaly.tscn scripts/anomalies/combat_anomaly.gd scenes/anomalies/puzzle_anomaly.tscn scripts/anomalies/puzzle_anomaly.gd tests/test_anomalies_action.gd
git commit -m "feat: add AnomalyBase contract with Combat and Puzzle anomalies"
```

---

### Task 7: Riddle, Friendly Chat, Aladdin's Lamp Genie & Year 2+ Side-Interrupt Slot

**Files:**
- Create: `scenes/anomalies/riddle_anomaly.tscn`
- Create: `scripts/anomalies/riddle_anomaly.gd`
- Create: `scenes/anomalies/chat_anomaly.tscn`
- Create: `scripts/anomalies/chat_anomaly.gd`
- Create: `scenes/anomalies/genie_anomaly.tscn`
- Create: `scripts/anomalies/genie_anomaly.gd`
- Create: `scenes/shift/side_interrupt_banner.tscn`
- Create: `scripts/shift/side_interrupt_banner.gd`
- Modify: `scripts/shift/shift_scene.gd` (spawn queue for all 5 archetypes, apply `special_effect` & `affinity_delta`, mount Year 2+ `SideInterruptBanner`)
- Test: `tests/test_anomalies_narrative.gd`

**Interfaces:**
- Consumes: `AnomalyBase` (Task 6), `ContentDB`, `LocalizationService`, `GameState`, `ShiftScene`, `ThreatController`
- Produces:
  - `RiddleAnomaly` (`whispering_kettle`): `submit_answer(choice_index: int) -> void` (correct → high tip; 1st wrong → `threat_pulse(+22.0)`; 2nd wrong → `resolved` with `trigger_jumpscare = true`)
  - `ChatAnomaly` (`cracked_mug`): `choose_reply(choice_index: int) -> void` (2–3 turns; empathetic path → `affinity_delta = +1`, `reward`, `special_effect = {"threat_slow_seconds": 25.0}`; rude path → `affinity_delta = -1`, `threat_delta = +18.0`)
  - `GenieAnomaly` (`magic_lamp`): `rub_lamp(amount: float) -> float` (wishes locked until rub `>= 1.0`), `select_wish(wish_id: String, forced_outcome := "") -> void` (resolves `"accepted"`, `"refused"`, or `"monkey_paw"` with concrete `special_effect`: `{"bonus_cash": 45}`, `{"erase_seasonal_bill": true}`, `{"freeze_threat": true}`, plus `{"next_day_haunted": true}` on monkey paw)
  - `SideInterruptBanner` (`scenes/shift/side_interrupt_banner.tscn`): non-blocking top-of-sink Year 2+ secondary anomaly banner (`trigger_interrupt(data)`, `dismiss_interrupt()`, ticks extra threat until clicked/dismissed)

- [ ] **Step 1: Write the failing test `tests/test_anomalies_narrative.gd`**

Assert:
- `RiddleAnomaly`: correct choice emits `resolved` with `success == true`, `reward > 0`; 1st wrong emits `threat_pulse` without ending; 2nd wrong emits `resolved` with `trigger_jumpscare == true`.
- `ChatAnomaly`: empathetic replies across turns emit `resolved` with `affinity_delta > 0` and `special_effect.has("threat_slow_seconds")`; rude reply emits `affinity_delta < 0` and `threat_delta > 0`.
- `GenieAnomaly`: calling `select_wish` before `rub_lamp` reaches `1.0` is ignored; rubbing to `1.0` unlocks 3 wishes; testing all 3 outcomes (`"accepted"`, `"refused"`, `"monkey_paw"`) produces exact expected `special_effect` (`erase_seasonal_bill`, zero reward on refused, `next_day_haunted` on monkey paw).
- `ShiftScene` integration: resolving `magic_lamp` with `erase_seasonal_bill` sets `GameState.active_day_effects["erase_seasonal_bill"] = true`, and resolving `freeze_threat` sets `ThreatController.frozen_for_shift = true`.
- `SideInterruptBanner`: spawns in Year 2+ without blocking sink input and clears on `dismiss_interrupt()`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_anomalies_narrative`
Expected: FAIL.

- [ ] **Step 3: Implement `RiddleAnomaly`, `ChatAnomaly`, `GenieAnomaly`, `SideInterruptBanner`, and wire all 5 archetypes into `ShiftScene`**

Ensure `ShiftScene` spawns normal dishes interspersed with anomalies weighted by season/day (and guarantees players see variety early in Milestone 1 — e.g. Days 1–3 guarantee encountering all 5 archetypes across shifts!). Ensure `ChatAnomaly` remembers `GameState.anomaly_affinity["cracked_mug"]` for alternate friendly lines.

- [ ] **Step 4: Run `test_anomalies_narrative` and `test_shift_and_threat` to verify both pass**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_anomalies_narrative`
Expected: `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add scenes/anomalies/ scripts/anomalies/ scenes/shift/side_interrupt_banner.tscn scripts/shift/side_interrupt_banner.gd scripts/shift/shift_scene.gd tests/test_anomalies_narrative.gd
git commit -m "feat: add Riddle, Chat, Genie Lamp anomalies and SideInterruptBanner"
```

---

### Task 8: Evening Family Ledger (`HomeLedgerScene`), Season Shop (`SeasonShopScene`) & Ending/Game Over Screens

**Files:**
- Create: `scenes/home/home_ledger_scene.tscn`
- Create: `scripts/home/home_ledger_scene.gd`
- Create: `scenes/home/season_shop_scene.tscn`
- Create: `scripts/home/season_shop_scene.gd`
- Create: `scenes/home/ending_and_gameover_scene.tscn`
- Create: `scripts/home/ending_and_gameover_scene.gd`
- Test: `tests/test_home_and_shop.gd`

**Interfaces:**
- Consumes: `GameState`, `EconomyCalculator`, `EndlessScaler`, `ContentDB`, `LocalizationService`, `SaveManager`, `AudioManager`
- Produces:
  - `HomeLedgerScene` (`scenes/home/home_ledger_scene.tscn`):
    - Signals: `day_completed(next_action: String)` (`"next_shift" | "season_shop" | "year_ending" | "game_over"`), `rewind_requested()`
    - Methods: `load_evening(shift_summary: Dictionary) -> void`, `set_selections(selections: Dictionary) -> void`, `confirm_evening() -> Dictionary`
  - `SeasonShopScene` (`scenes/home/season_shop_scene.tscn`):
    - Signal: `shop_closed()`
    - Methods: `open_shop() -> void`, `try_buy_upgrade(upgrade_id: String) -> bool`
  - `EndingAndGameOverScene` (`scenes/home/ending_and_gameover_scene.tscn`):
    - Signals: `continue_endless_requested()`, `rewind_requested()`, `return_to_menu_requested()`
    - Methods: `show_game_over(reason: String) -> void`, `show_year_ending() -> String` (computes ending ID from `story_flags`, family health, cash)

- [ ] **Step 1: Write the failing test `tests/test_home_and_shop.gd`**

Assert:
- `HomeLedgerScene.load_evening()` displays dish pay, tips, mandatory hospital fine, and zeros seasonal bill when `GameState.active_day_effects["erase_seasonal_bill"] == true`.
- **Review Focus #3:** Attempting `confirm_evening()` with selections exceeding available `cash` returns `{ok: false}` and keeps ledger open until affordable choices are made.
- Confirming Day 15/30/45 returns `next_action == "season_shop"`; Day 60 returns `"year_ending"` (and selecting Continue to Year 2 routes through `SeasonShopScene` before Year 2 Day 1); 2 hospitalized family members returns `"game_over"`.
- `SeasonShopScene.try_buy_upgrade("home_insulation")` deducts cash, adds `"home_insulation"` to `GameState.owned_upgrades`, prevents duplicate purchase, and reduces winter heating bill via `EndlessScaler`.
- `EndingAndGameOverScene.show_year_ending()` returns a valid ending ID and emits `continue_endless_requested` when player chooses Year 2+.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_home_and_shop`
Expected: FAIL.

- [ ] **Step 3: Implement `HomeLedgerScene`, `SeasonShopScene`, and `EndingAndGameOverScene`**

Build the 1930s sepia paper ledger matching the spec layout: Left column = Income/Penalties + Rent checkbox + Food (`full`/`half`/`none`) radio group + Seasonal Heating/AC checkbox + Rewind button; Right column = 4 Family Members (Eş, Kaynana, Büyük Çocuk, Küçük Çocuk) with Health/Morale bars + per-member Medicine checkboxes + Evening Story/Event card with interactive choice buttons (`story_flags`).

- [ ] **Step 4: Run `test_home_and_shop` to verify it passes**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_home_and_shop`
Expected: `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add scenes/home/ scripts/home/ tests/test_home_and_shop.gd
git commit -m "feat: add Evening Family Ledger, Season Shop, and Ending/GameOver scenes"
```

---

### Task 9: Main Menu, Timeline Rewind UI, Season Preview & Full Flow (`MainFlow`)

**Files:**
- Create: `scenes/main/main_menu.tscn`
- Create: `scripts/main/main_menu.gd`
- Create: `scenes/main/timeline_modal.tscn`
- Create: `scripts/main/timeline_modal.gd`
- Create: `scenes/main/main_flow.tscn`
- Create: `scripts/main/main_flow.gd`
- Modify: `project.godot` (set `run/main_scene="res://scenes/main/main_flow.tscn"`)
- Test: `tests/test_full_flow_e2e.gd`

**Interfaces:**
- Consumes: All autoloads, `ShiftScene`, `HomeLedgerScene`, `SeasonShopScene`, `EndingAndGameOverScene`, `vintage_film.gdshader`
- Produces:
  - `MainFlow` (`scenes/main/main_flow.tscn`):
    - Coordinates top-level state transitions: `MENU` → `SHIFT` (auto-saves morning snapshot before shift) → `HOME_LEDGER` → (`SEASON_SHOP` on Days 15/30/45; on Day 60 routes to `ENDING` first, and clicking Continue to Year 2 opens `SEASON_SHOP` before Year 2 Day 1; on `GAME_OVER` shows Rewind/Menu) → next `SHIFT`.
    - Global `CanvasLayer` applying `vintage_film.gdshader` across all screens with threat-driven flicker uniform.
  - `MainMenu` (`scenes/main/main_menu.tscn`):
    - Buttons: New Game, Continue, Endless Contract, Timeline Rewind, **TR / EN Language Toggle**, and **Quick Season Preview** dropdown (`Spring Day 1`, `Summer AC Day 16`, `Autumn Day 31`, `Winter Freeze Day 46`, `Year 2 Endless Day 61`).

- [ ] **Step 1: Write the failing end-to-end test `tests/test_full_flow_e2e.gd`**

Assert full playable lifecycle on `MainFlow`:
- Boots cleanly to `MENU`, toggles `LocalizationService` TR → EN → TR without errors.
- Starts New Game → saves Day 1 morning snapshot → mounts `ShiftScene` → simulates shift completion → mounts `HomeLedgerScene` → confirms evening → advances to Day 2 + saves Day 2 snapshot.
- Opens Timeline Rewind to Day 1 snapshot → `GameState.day_in_year == 1` and mounts fresh Day 1 `ShiftScene`.
- Launches Season Preview at `Year 1 Day 60` → completes evening → mounts `EndingAndGameOverScene` → clicks Continue to Year 2 → `GameState.year == 2` and `day_in_year == 1`.

- [ ] **Step 2: Run test to verify it fails**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd -- --suite test_full_flow_e2e`
Expected: FAIL.

- [ ] **Step 3: Implement `MainMenu`, `TimelineModal`, `MainFlow`, and wire `run/main_scene` in `project.godot`**

Style the Main Menu with 1930s Rubber Hose sepia title card, crisp typography supporting Turkish characters, and smooth fade transitions between screens.

- [ ] **Step 4: Run ALL test suites to verify everything passes together**

Run: `& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd`
Expected: ALL 9 test suites `PASS` and exit code `0`.

- [ ] **Step 5: Commit**

```powershell
git add project.godot scenes/main/ scripts/main/ tests/test_full_flow_e2e.gd
git commit -m "feat: wire MainFlow, MainMenu, Timeline Rewind, and Season Preview"
```

---

### Task 10: Verification Pass, Runtime Smoke Check & Documentation (`README.md`, `ART_SWAP_GUIDE.md`)

**Files:**
- Create: `README.md`
- Create: `docs/ART_SWAP_GUIDE.md`

**Interfaces:**
- Consumes: Complete Milestone 1 project
- Produces: Team-ready documentation + verified clean headless & GUI smoke run + pushed GitHub repo (`keremcan534/friendslop1`)

- [ ] **Step 1: Run full headless test suite and Godot script/scene parse validation**

Run:
```powershell
& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --import --quit
& "$env:LOCALAPPDATA\Godot4\Godot_v4.8-stable_win64_console.exe" --headless --path d:\friendslop --script res://tests/test_runner.gd
```
Expected: Zero parse/import errors, ALL test suites `PASS`, exit code `0`.

- [ ] **Step 2: Run brief non-headless GUI launch smoke test (2 seconds) to verify shaders, fonts, and MainMenu render without runtime errors**

Run Godot briefly with `--quit-after 120` (2s at 60fps) capturing stdout/stderr and verify zero `ERROR:` / `SCRIPT ERROR:` lines.

- [ ] **Step 3: Write `README.md` and `docs/ART_SWAP_GUIDE.md`**

- `README.md`: How to launch the game in Godot 4.8, keyboard/mouse controls, how to run headless tests, folder structure, and how to use the Quick Season Preview.
- `docs/ART_SWAP_GUIDE.md`: Exact `res://art/sprites/<entity_id>/<state>_XX.png` drop convention, animation state names per entity, target aspect ratios, and how `VisualActor` auto-animates Rubber Hose sprites without editing code.

- [ ] **Step 4: Commit and push to `origin main`**

```powershell
git add README.md docs/ART_SWAP_GUIDE.md
git commit -m "docs: add README and Rubber Hose art swap guide"
git push origin main
```
