extends RefCounted

const FIX_SAVE_DIR := "user://test_saves_review_fixes"

func _clean_dir(rel: String) -> void:
	var dir := DirAccess.open(FIX_SAVE_DIR + "/" + rel)
	if dir != null:
		dir.list_dir_begin()
		var f := dir.get_next()
		while f != "":
			if not dir.current_is_dir():
				dir.remove(f)
			f = dir.get_next()
		dir.list_dir_end()

func run(t) -> void:
	var root: Window = t.root
	_clean_dir("slot_1")
	_clean_dir("preview")

	# Fix #1: VisualActor handles exported .png.import files & deduplicates
	var va = load("res://scenes/actors/visual_actor.tscn").instantiate()
	root.add_child(va)
	if va.has_method("extract_png_names_from_entries"):
		var resolved: Array[String] = va.extract_png_names_from_entries(["idle_01.png.import", "idle_02.png.import", "idle_01.png", "ignore.txt"])
		t.assert_eq(resolved, ["idle_01.png", "idle_02.png"], "Fix #1: resolves .png.import and deduplicates cleanly")
	else:
		t.assert_true(false, "Fix #1: VisualActor must provide extract_png_names_from_entries for exported .pck builds")
	va.free()

	# Fix #2: ShiftScene must not lock into 100% back-to-back anomalies and must track anomalies separately from normal dishes
	var shift = load("res://scenes/shift/shift_scene.tscn").instantiate()
	root.add_child(shift)
	GameState.start_new_game(1, 1, false)
	shift.start_shift()
	shift.dishes_washed = 1
	shift._anomaly_counter = 1
	shift._on_anomaly_resolved({"anomaly_id": "cracked_mug", "archetype": "chat", "success": true, "reward": 20, "threat_delta": 0.0, "affinity_delta": 1, "trigger_jumpscare": false, "special_effect": {}})
	t.assert_eq(shift.dishes_washed, 1, "Fix #2: resolving anomaly must not inflate normal dishes_washed")
	t.assert_true(shift.has_method("should_force_normal_after_anomaly") and shift.should_force_normal_after_anomaly(), "Fix #2: next spawn after an anomaly returns to normal dishwashing")
	shift.free()

	# Fix #3: MainFlow/SaveManager clears stale snapshots on New Game, isolates Preview, and truncates future snapshots on Rewind
	var flow = load("res://scenes/main/main_flow.tscn").instantiate()
	flow.save_base_dir = FIX_SAVE_DIR
	root.add_child(flow)
	flow.start_new_run(1, 1, false)
	GameState.advance_to_next_day()
	SaveManager.save_morning_snapshot("slot_1", FIX_SAVE_DIR) # day 2
	GameState.advance_to_next_day()
	SaveManager.save_morning_snapshot("slot_1", FIX_SAVE_DIR) # day 3
	t.assert_eq(SaveManager.list_snapshots("slot_1", FIX_SAVE_DIR).size(), 3, "3 snapshots before rewind")
	flow.rewind_to_snapshot_id("day_0001_001")
	t.assert_eq(SaveManager.list_snapshots("slot_1", FIX_SAVE_DIR).size(), 1, "Fix #3: rewind truncates later discarded snapshots")
	# Preview must not write into slot_1
	if flow.has_method("start_preview_run"):
		flow.start_preview_run(1, 60, false)
	else:
		flow.start_new_run(1, 60, false)
	var main_snaps := SaveManager.list_snapshots("slot_1", FIX_SAVE_DIR)
	t.assert_eq(main_snaps.size(), 1, "Fix #3: Season Preview does not pollute slot_1")
	t.assert_eq(main_snaps[0]["snapshot_id"], "day_0001_001", "Fix #3: slot_1 latest stays Day 1 after Day 60 preview")
	# True New Game clears prior slot_1 history
	GameState.advance_to_next_day()
	SaveManager.save_morning_snapshot("slot_1", FIX_SAVE_DIR)
	flow.start_new_run(1, 1, false)
	t.assert_eq(SaveManager.list_snapshots("slot_1", FIX_SAVE_DIR).size(), 1, "Fix #3: New Game clears stale snapshots from prior run")
	flow.free()

	# Fix #4: Corrupt partial schema inside snapshot rejected atomically without mutating GameState
	GameState.start_new_game(1, 5, false)
	GameState.cash = 77
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FIX_SAVE_DIR + "/slot_1"))
	var bad_f := FileAccess.open(FIX_SAVE_DIR + "/slot_1/day_0001_077.json", FileAccess.WRITE)
	bad_f.store_string('{"snapshot_id":"day_0001_077","state":{"year":9,"day_in_year":20,"cash":999,"owned_upgrades":42,"family":{"spouse":null}}}')
	bad_f.close()
	var bad_rw: Dictionary = SaveManager.rewind_to_snapshot("day_0001_077", "slot_1", FIX_SAVE_DIR)
	t.assert_eq(bad_rw.get("ok", true), false, "Fix #4: malformed schema inside state rejected")
	t.assert_eq(GameState.day_in_year, 5, "Fix #4: failed rewind does not partially mutate day_in_year")
	t.assert_eq(GameState.cash, 77, "Fix #4: failed rewind does not partially mutate cash")

	# Fix #5: Riddle 2nd wrong jumpscare reports whispering_kettle even when threat >= 78
	var shift5 = load("res://scenes/shift/shift_scene.tscn").instantiate()
	root.add_child(shift5)
	GameState.start_new_game(1, 1, false)
	shift5.start_shift()
	shift5.threat_controller.threat = 85.0
	shift5._on_anomaly_resolved({
		"anomaly_id": "whispering_kettle",
		"archetype": "riddle",
		"success": false,
		"reward": 0,
		"threat_delta": 22.0,
		"affinity_delta": -1,
		"trigger_jumpscare": true,
		"special_effect": {}
	})
	t.assert_true(shift5.has_method("get_last_jumpscare_source") and shift5.get_last_jumpscare_source() == "whispering_kettle", "Fix #5: anomaly jumpscare source not masked by kitchen_shadow")
	shift5.free()

	# Fix #6: DishPlate cleared/disabled during jumpscare so no scrubbing/earnings happen behind overlay
	var shift6 = load("res://scenes/shift/shift_scene.tscn").instantiate()
	root.add_child(shift6)
	GameState.start_new_game(1, 2, false)
	shift6.start_shift()
	shift6.trigger_jumpscare("kitchen_shadow", false)
	t.assert_true(shift6.has_method("has_active_sink_item") and not shift6.has_active_sink_item(), "Fix #6: sink cleared immediately on jumpscare")
	shift6.free()

	# Fix #7: 0-dish/0-anomaly early skip does not reset consecutive_failed_shifts
	GameState.start_new_game(1, 2, false)
	GameState.cash = 80
	GameState.consecutive_failed_shifts = 2
	GameState.last_shift_summary = {"dishes_washed": 0, "anomalies_resolved": 0, "dish_earnings": 0, "anomaly_tips": 0, "jumpscared": false, "hospital_fine": 0}
	EconomyCalculator.apply_evening_resolution(GameState, {"pay_rent": true, "food_tier": "half", "pay_seasonal": false, "medicine_targets": []})
	t.assert_eq(GameState.consecutive_failed_shifts, 2, "Fix #7: zero-work skip does not clear consecutive_failed_shifts")

	# Fix #8: HomeLedgerScene displays current debt, projected added debt, and firing threshold
	var ledger8 = load("res://scenes/home/home_ledger_scene.tscn").instantiate()
	root.add_child(ledger8)
	GameState.start_new_game(1, 1, false)
	GameState.cash = 50
	GameState.debt = 36
	ledger8.load_evening({"dishes_washed": 4, "dish_earnings": 20, "anomaly_tips": 0, "jumpscared": false, "hospital_fine": 0})
	ledger8.set_selections({"pay_rent": false, "food_tier": "half", "pay_seasonal": false, "medicine_targets": []})
	var debt_txt: String = ledger8.get_debt_display_text() if ledger8.has_method("get_debt_display_text") else ""
	t.assert_true(debt_txt.contains("36") and debt_txt.contains("120"), "Fix #8: ledger shows current debt (36) and fired threshold (120)")
	ledger8.free()

	# Fix #9: Symmetric locale fallback in ContentDB (TR -> EN when missing in TR, including display name)
	LocalizationService.set_locale("tr")
	t.assert_eq(ContentDB.get_anomaly_display_name("test_en_only_anomaly", "tr"), "EN-Only Test Dish", "Fix #9: missing TR anomaly display name falls back to EN")

	# Fix #10: DishPlate base scrub requires multiple strokes; fast_sponge clears faster than base
	var p_base = load("res://scenes/shift/dish_plate.tscn").instantiate()
	var p_fast = load("res://scenes/shift/dish_plate.tscn").instantiate()
	root.add_child(p_base)
	root.add_child(p_fast)
	p_base.setup(5, 1.0)
	p_fast.setup(5, 1.45)
	var cov_base: float = p_base.scrub_at_local_pos(Vector2(-75, -75), 20.0)
	var cov_fast: float = p_fast.scrub_at_local_pos(Vector2(-75, -75), 20.0)
	t.assert_true(cov_base > 0.0 and cov_base < 0.06, "Fix #10: single base stroke cleans partial grime, not instant 100% cell clear")
	t.assert_true(cov_fast > cov_base, "Fix #10: fast_sponge (1.45x) clears strictly more grime per stroke than base")
	p_base.free()
	p_fast.free()

	# Fix #11: EN mode has zero hardcoded Turkish labels across Timeline, Combat, Genie, HomeLedger
	LocalizationService.set_locale("en")
	var tm = load("res://scenes/main/timeline_modal.tscn").instantiate()
	root.add_child(tm)
	var tm_snaps: Array[Dictionary] = [{"snapshot_id": "day_0001_001", "year": 1, "day_in_year": 1, "season_id": "spring", "cash": 40}]
	tm.open_timeline(tm_snaps)
	var tm_close_txt: String = tm.get_node("Panel/Margin/VBox/CloseBtn").text
	var tm_row_txt: String = tm.get_node("Panel/Margin/VBox/Scroll/SnapList").get_child(0).text
	t.assert_true(not tm_close_txt.contains("Kapat"), "Fix #11: Timeline close button localized in EN")
	t.assert_true(not tm_row_txt.contains("Yıl") and not tm_row_txt.contains("Gün"), "Fix #11: Timeline row localized in EN")
	tm.free()

	var cb = load("res://scenes/anomalies/combat_anomaly.tscn").instantiate()
	root.add_child(cb)
	cb.setup(ContentDB.get_anomaly_def("chomping_pot"), {})
	var scrub_txt: String = cb.get_node("VBox/Buttons/ScrubBtn").text
	var bites_txt: String = cb.get_node("VBox/BitesLabel").text
	t.assert_true(not scrub_txt.contains("SÜNGERLE"), "Fix #11: Combat ScrubBtn localized in EN")
	t.assert_true(not bites_txt.contains("Isırık"), "Fix #11: Combat BitesLabel localized in EN")
	cb.free()

	var gn = load("res://scenes/anomalies/genie_anomaly.tscn").instantiate()
	root.add_child(gn)
	gn.setup(ContentDB.get_anomaly_def("magic_lamp"), {})
	var gn_btn_txt: String = gn.get_node("VBox/ConfirmOutcomeBtn").text
	t.assert_true(not gn_btn_txt.contains("Devam"), "Fix #11: Genie confirm button localized in EN")
	gn.free()

	var lg11 = load("res://scenes/home/home_ledger_scene.tscn").instantiate()
	root.add_child(lg11)
	GameState.start_new_game(1, 1, false)
	lg11.load_evening({"dishes_washed": 4, "dish_earnings": 20, "anomaly_tips": 0, "jumpscared": false, "hospital_fine": 0})
	var fam_lbl_txt: String = lg11.get_node("LedgerPaper/Margin/VBox/Columns/RightCol/FamilyList").get_child(0).get_node("InfoLabel").text
	t.assert_true(fam_lbl_txt.contains("Morale") and not fam_lbl_txt.contains("Moral:"), "Fix #11: Ledger family row uses English 'Morale'")
	lg11.free()

	LocalizationService.set_locale("tr")
	_clean_dir("slot_1")
	_clean_dir("preview")
