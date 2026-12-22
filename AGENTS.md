# AGENTS.md — Köpük ve Gölge (1933 Bulaşıkhanesi / `friendslop1`)

## 1. Project Identity & Stack
- **Game:** Köpük ve Gölge — 1933 Bulaşıkhanesi (`friendslop1`), a single-player 1930s Rubber Hose survival game combining FNAF-style kitchen threat management with *Papers, Please*-style household budgeting.
- **Engine:** Godot 4.8-stable (2D, Forward Plus) | Target: PC / Steam (`1920 × 1080` reference viewport).
- **Startup Scene:** `res://scenes/main/main_flow.tscn` (`scripts/main/main_flow.gd`).

---

## 2. Mandatory Agent Workflow
Before making any change:
1. **Read First:** Read `STATE.md`, `HISTORY.md`, and the relevant design/plan docs under `docs/superpowers/` before editing code.
2. **Scoped Changes:** Only modify systems required by the current task. Do not refactor unrelated screens, autoloads, or data schemas without explicit approval.
3. **Verify Headless:** Run the automated test suite from the repository root after every code or data change (see Section 5). All suites must pass before reporting completion.
4. **Sync Docs:**
   - Update `STATE.md` whenever behavior, scenes, known issues, or verification counts change.
   - Append a dated entry to the **bottom** of `HISTORY.md` (preserving chronological order) for every completed feature, bug fix, or milestone. Never delete or rewrite past entries.

---

## 3. Architecture & File Map
- **Flow & UI:** `MainFlow` (`scripts/main/main_flow.gd`) swaps active screens under `ScreenHost` and owns the timeline modal and vintage film overlay. `Esc` closes the timeline first, then returns to the main menu from gameplay screens.
- **Autoloads / Shared Services:**
  - `GameState` — live run state.
  - `SaveManager` (`scripts/autoload/save_manager.gd`) — morning snapshots under `user://saves`.
  - `ContentDB`, `LocalizationService`, `PlatformService` (Steam stub), `AudioManager`.
- **Core Systems:**
  - `ThreatController` (`scripts/systems/threat_controller.gd`) — threat stages at `35`, `70`, `100`; shutter & bell reduce threat by `28` (`3.5s` cooldown).
  - `EconomyCalculator` (`scripts/systems/economy_calculator.gd`) — household bills, debt projections, dismissal, and family collapse.
  - `EndlessScaler` (`scripts/systems/endless_scaler.gd`) — Year 2+ difficulty scaling.
  - `AnomalyBase` — base class for all 5 anomaly archetypes (`combat`, `puzzle`, `riddle`, `chat`, `genie`).
  - `VisualActor` — loads numbered sprite frames from `art/sprites/<entity_id>/<state>_01.png` (follow `docs/ART_SWAP_GUIDE.md`).
- **Data-Driven Content:** Keep all definitions out of scripts:
  - Localization: `data/locales/tr/` (default) and `data/locales/en/`.
  - Shared definitions: `data/anomalies/`, `data/family/`, `data/modifiers/`, `data/seasons/`.

---

## 4. Non-Negotiable Invariants (Do Not Break)
These rules protect previously fixed regressions (`tests/test_review_fixes.gd`) and keep collaboration safe:
- **Dish & Anomaly Pacing:** Normal dishes must appear between anomalies, and normal dishes vs. resolved anomalies must keep separate counters. The fast sponge upgrade must reduce scrubbing strokes.
- **Threat & Jumpscare Rules:** Combat (`combat`) and Genie (`genie`) encounters cap background threat at `90`. Once a jumpscare triggers, scrubbing and earnings must be disabled immediately, and jumpscare attribution (e.g., kettle vs. kitchen threat) must remain accurate.
- **Economy & Failure States:** Three consecutive failed shifts or debt `>= 120` can end the run. Skipping an empty shift must preserve the failed-shift streak. The ledger must display both current and projected debt before committing.
- **Save Isolation & Rewind Safety:**
  - `slot_1` is the main campaign slot (cleared by New Game and Main Menu Endless).
  - `preview` is strictly isolated for Season Preview (Days 1, 16, 31, 46, 60, Year 2 Day 1) and must never overwrite `slot_1`.
  - Rewinding must discard future snapshots, and incomplete/corrupted snapshots must be rejected *before* mutating live `GameState`.
- **Localization:** Every new user-facing string must be added to both `tr` and `en` locale files with clean fallback and zero hardcoded Turkish labels leaking into English mode.
- **Memory Hygiene:** Free temporary nodes/resources properly. Avoid introducing new ObjectDB leaks (there is currently an open issue of 17 leaked objects / 6 resources on exit).
- **Collaboration & Path Portability:** Never commit machine-specific paths (drive letters, user home directories, or local Godot install paths) into code, scripts, or shared docs. Always use `res://`, `user://`, or repository-root-relative `.`. Do not revert or reformat unrelated changes made by collaborators.

---

## 5. Build & Test Commands
Run from the repository root with Godot 4.8-stable on `PATH` (if `godot` is not on `PATH`, substitute your local Godot 4.8 executable / console binary path locally without committing it):

- **Run all headless tests:**
  ```sh
  godot --headless --path . --script res://tests/test_runner.gd
  ```
- **Run regression suite only:**
  ```sh
  godot --headless --path . --script res://tests/test_runner.gd -- --suite test_review_fixes
  ```
- **Launch game:**
  ```sh
  godot --path .
  ```
- **Open in Godot Editor:**
  ```sh
  godot --editor --path .
  ```

*Note: Snapshot tests require writable Godot user data (`user://saves`). If running in a restricted sandbox, note any environment-caused failures separately in `STATE.md`.*