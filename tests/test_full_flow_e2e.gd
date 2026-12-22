extends RefCounted

const E2E_SAVE_DIR := "user://test_saves_e2e"

func _cleanup() -> void:
	var dir := DirAccess.open(E2E_SAVE_DIR + "/slot_1")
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
	var flow_res := load("res://scenes/main/main_flow.tscn")
	t.assert_true(flow_res != null, "main_flow.tscn must exist")
	if flow_res == null:
		return

	_cleanup()

	var flow = flow_res.instantiate()
	flow.save_base_dir = E2E_SAVE_DIR
	root.add_child(flow)

	# 1. Boots to MENU and switches TR -> EN -> TR cleanly
	t.assert_eq(flow.get_current_screen(), "MENU", "MainFlow boots to MENU")
	LocalizationService.set_locale("en")
	t.assert_eq(LocalizationService.get_locale(), "en", "live switch to EN")
	LocalizationService.set_locale("tr")
	t.assert_eq(LocalizationService.get_locale(), "tr", "live switch back to TR")

	# 2. New Game -> saves Day 1 snapshot -> mounts SHIFT -> finishes shift -> HOME_LEDGER
	flow.start_new_run(1, 1, false)
	t.assert_eq(flow.get_current_screen(), "SHIFT", "New Game mounts SHIFT")
	var snaps_d1: Array = SaveManager.list_snapshots("slot_1", E2E_SAVE_DIR)
	t.assert_eq(snaps_d1.size(), 1, "Day 1 morning snapshot saved automatically")
	var snap_d1_id: String = snaps_d1[0]["snapshot_id"]

	# Simulate shift finish -> HOME_LEDGER -> confirm evening -> Day 2 SHIFT
	flow.finish_active_shift_for_test({"dishes_washed": 10, "dish_earnings": 50, "anomaly_tips": 15, "jumpscared": false, "hospital_fine": 0})
	t.assert_eq(flow.get_current_screen(), "HOME_LEDGER", "Finishing shift mounts HOME_LEDGER")
	var ledger = flow.get_active_screen_node()
	ledger.set_selections({"pay_rent": true, "food_tier": "full", "pay_seasonal": true, "medicine_targets": []})
	ledger.confirm_evening()
	t.assert_eq(GameState.day_in_year, 2, "Confirming Day 1 advances to Day 2")
	t.assert_eq(flow.get_current_screen(), "SHIFT", "Day 2 mounts SHIFT")
	t.assert_eq(SaveManager.list_snapshots("slot_1", E2E_SAVE_DIR).size(), 2, "Day 2 morning snapshot saved")

	# 3. Timeline Rewind back to Day 1
	flow.rewind_to_snapshot_id(snap_d1_id)
	t.assert_eq(GameState.day_in_year, 1, "Timeline Rewind restores Day 1")
	t.assert_eq(flow.get_current_screen(), "SHIFT", "Rewind launches Day 1 SHIFT")

	# 4. Season Preview Day 60 -> Ending -> Continue to Year 2 -> SeasonShop -> Year 2 Day 1 SHIFT
	flow.start_new_run(1, 60, false)
	GameState.cash = 160
	flow.finish_active_shift_for_test({"dishes_washed": 10, "dish_earnings": 70, "anomaly_tips": 20, "jumpscared": false, "hospital_fine": 0})
	t.assert_eq(flow.get_current_screen(), "HOME_LEDGER", "Day 60 evening mounts HOME_LEDGER")
	var ledger60 = flow.get_active_screen_node()
	ledger60.set_selections({"pay_rent": true, "food_tier": "full", "pay_seasonal": true, "medicine_targets": []})
	ledger60.confirm_evening()
	t.assert_eq(flow.get_current_screen(), "ENDING", "Day 60 routes to ENDING screen first")
	var ending_node = flow.get_active_screen_node()
	ending_node.trigger_continue_endless()
	t.assert_eq(flow.get_current_screen(), "SEASON_SHOP", "Continue to Year 2 opens Winter SEASON_SHOP first")
	var shop_node = flow.get_active_screen_node()
	shop_node.shop_closed.emit()
	t.assert_eq(GameState.year, 2, "Closing Day 60 shop rolls over to Year 2")
	t.assert_eq(GameState.day_in_year, 1, "Year 2 begins on Day 1")
	t.assert_eq(flow.get_current_screen(), "SHIFT", "Year 2 Day 1 mounts SHIFT")

	# Verify project.godot points run/main_scene to main_flow.tscn
	t.assert_eq(str(ProjectSettings.get_setting("application/run/main_scene", "")), "res://scenes/main/main_flow.tscn", "main_scene wired to main_flow.tscn")

	flow.free()
	_cleanup()
