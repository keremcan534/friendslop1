extends RefCounted

const TEST_SAVE_DIR := "user://test_saves_t3"

func _cleanup_test_saves() -> void:
	var dir := DirAccess.open(TEST_SAVE_DIR + "/slot_1")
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
	var gs = root.get_node_or_null("GameState")
	var sm = root.get_node_or_null("SaveManager")
	var db = root.get_node_or_null("ContentDB")
	t.assert_true(gs != null, "GameState autoload must exist")
	t.assert_true(sm != null, "SaveManager autoload must exist")
	if gs == null or sm == null:
		return

	_cleanup_test_saves()

	# New game defaults
	gs.start_new_game(1, 1, false)
	t.assert_eq(gs.year, 1, "start year is 1")
	t.assert_eq(gs.day_in_year, 1, "start day is 1")
	t.assert_eq(gs.get_current_season_id(), "spring", "day 1 is spring")
	t.assert_eq(gs.family.size(), 4, "4 family members initialized")
	t.assert_eq(gs.is_season_end_day(), false, "day 1 is not season end")

	# Season-end check
	gs.day_in_year = 14
	t.assert_eq(gs.is_season_end_day(), false, "day 14 is not season end")
	for d in [15, 30, 45, 60]:
		gs.day_in_year = d
		t.assert_eq(gs.is_season_end_day(), true, "day %d is season end" % d)

	# Day 60 rollover -> Year 2 Day 1 + Endless inflation & dual anomaly
	gs.start_new_game(1, 60, false)
	t.assert_eq(gs.is_year_end_day(), true, "day 60 is year end")
	gs.advance_to_next_day()
	t.assert_eq(gs.year, 2, "day 60 advances to year 2")
	t.assert_eq(gs.day_in_year, 1, "year 2 starts on day 1")
	t.assert_eq(gs.total_days, 61, "total_days is 61")
	t.assert_eq(gs.endless_mode_unlocked, true, "completing day 60 unlocks endless mode")
	t.assert_approx(EndlessScaler.get_inflation_multiplier(1), 1.0, 0.001, "year 1 inflation 1.0")
	t.assert_approx(EndlessScaler.get_inflation_multiplier(2), 1.25, 0.001, "year 2 inflation 1.25")
	var y2_mods: Dictionary = EndlessScaler.roll_day_modifiers(2, "winter", 46, 12345)
	t.assert_eq(y2_mods.get("enable_dual_anomaly", false), true, "Year 2 enables dual anomaly")

	# Great Freeze 2x & Home Insulation -25%
	var winter_base := 34
	var freeze_cost := EndlessScaler.get_seasonal_bill_cost(winter_base, 1, "great_freeze", [])
	t.assert_eq(freeze_cost, 68, "great_freeze doubles winter heating bill")
	var insulated_cost := EndlessScaler.get_seasonal_bill_cost(winter_base, 1, "", ["home_insulation"])
	t.assert_eq(insulated_cost, 26, "home_insulation cuts winter bill by 25%")

	# Genie erase_seasonal_bill & per-member medicine triage
	gs.start_new_game(1, 46, false)
	gs.cash = 100
	gs.family["mother_in_law"]["health"] = 45
	gs.family["mother_in_law"]["status"] = "sick"
	gs.family["spouse"]["health"] = 60
	gs.active_day_effects["erase_seasonal_bill"] = true
	var winter_def: Dictionary = db.get_season_for_day(46)
	var bill: Dictionary = EconomyCalculator.compute_night_bill(gs.to_dict(), winter_def, {
		"pay_rent": true,
		"food_tier": "full",
		"pay_seasonal": true,
		"medicine_targets": ["mother_in_law"]
	})
	t.assert_eq(int(bill.get("seasonal_cost", -1)), 0, "erase_seasonal_bill zeroes seasonal cost")
	t.assert_eq(bill.get("can_afford", false), true, "can afford bill with 100 cash")
	var res: Dictionary = EconomyCalculator.apply_evening_resolution(gs, {
		"pay_rent": true,
		"food_tier": "full",
		"pay_seasonal": true,
		"medicine_targets": ["mother_in_law"]
	})
	t.assert_eq(res.get("ok", false), true, "evening resolution succeeds")
	t.assert_true(int(gs.family["mother_in_law"]["health"]) > 45, "medicine heals chosen member")
	t.assert_eq(int(gs.family["spouse"]["health"]), 60, "unmedicated member not healed by medicine")

	# Review Focus #3: insufficient cash refuses unpayable checkout cleanly
	gs.start_new_game(1, 46, false)
	gs.cash = 5
	var broke_bill: Dictionary = EconomyCalculator.compute_night_bill(gs.to_dict(), winter_def, {
		"pay_rent": true,
		"food_tier": "full",
		"pay_seasonal": true,
		"medicine_targets": ["mother_in_law", "younger_child"]
	})
	t.assert_eq(broke_bill.get("can_afford", true), false, "cannot afford full winter bill on 5 cash")
	var broke_res: Dictionary = EconomyCalculator.apply_evening_resolution(gs, {
		"pay_rent": true,
		"food_tier": "full",
		"pay_seasonal": true,
		"medicine_targets": ["mother_in_law", "younger_child"]
	})
	t.assert_eq(broke_res.get("ok", true), false, "apply_evening_resolution rejects unpayable selections")
	t.assert_eq(gs.cash, 5, "cash unchanged after rejected checkout")

	# Zero graphic death -> hospitalized; 2 hospitalized -> family_collapsed Game Over
	gs.start_new_game(1, 46, false)
	gs.cash = 0
	gs.family["mother_in_law"]["health"] = 5
	gs.family["younger_child"]["health"] = 5
	var collapse_res: Dictionary = EconomyCalculator.apply_evening_resolution(gs, {
		"pay_rent": false,
		"food_tier": "none",
		"pay_seasonal": false,
		"medicine_targets": []
	})
	t.assert_eq(gs.family["mother_in_law"]["health"], 0, "health clamps at 0")
	t.assert_eq(gs.family["mother_in_law"]["status"], "hospitalized", "health 0 transitions to hospitalized, never dead")
	t.assert_eq(gs.family["younger_child"]["status"], "hospitalized", "second member also hospitalized")
	t.assert_eq(collapse_res.get("game_over_reason", ""), "family_collapsed", "2 hospitalized triggers family_collapsed")

	# Jumpscare penalty + 3 consecutive failed shifts -> fired
	gs.start_new_game(1, 1, false)
	gs.cash = 80
	gs.consecutive_failed_shifts = 2
	gs.last_shift_summary = {"dishes_washed": 3, "dish_earnings": 15, "anomaly_tips": 0, "jumpscared": true, "hospital_fine": 22}
	var fired_res: Dictionary = EconomyCalculator.apply_evening_resolution(gs, {
		"pay_rent": true,
		"food_tier": "half",
		"pay_seasonal": false,
		"medicine_targets": []
	})
	t.assert_eq(gs.consecutive_failed_shifts, 3, "jumpscare increments consecutive_failed_shifts")
	t.assert_eq(fired_res.get("game_over_reason", ""), "fired", "3 consecutive failed shifts triggers fired")

	# Review Focus #2: Immutable morning snapshots, rewind without leakage, corrupt save resilience
	gs.start_new_game(1, 1, false)
	gs.cash = 40
	gs.story_flags["ally_anomalies"] = false
	var snap1: String = sm.save_morning_snapshot("slot_1", TEST_SAVE_DIR)
	t.assert_true(snap1 != "", "day 1 snapshot saved")

	gs.advance_to_next_day()
	gs.cash = 99
	gs.story_flags["ally_anomalies"] = true
	gs.owned_upgrades.append("fast_sponge")
	var snap2: String = sm.save_morning_snapshot("slot_1", TEST_SAVE_DIR)
	t.assert_true(snap2 != "" and snap2 != snap1, "day 2 snapshot saved separately")

	# Mutate to Day 3
	gs.advance_to_next_day()
	gs.cash = 5
	gs.story_flags["later_flag"] = true

	# Write corrupt snapshot file alongside valid snapshots
	var corrupt_file := FileAccess.open(TEST_SAVE_DIR + "/slot_1/day_0001_099.json", FileAccess.WRITE)
	corrupt_file.store_string("{broken json truncated")
	corrupt_file.close()
	var corrupt_res: Dictionary = sm.rewind_to_snapshot("day_0001_099", "slot_1", TEST_SAVE_DIR)
	t.assert_eq(corrupt_res.get("ok", true), false, "corrupt snapshot returns ok=false without crashing")

	# Valid rewind to Day 1 clears Day 2 & Day 3 state completely
	var rw_res: Dictionary = sm.rewind_to_snapshot(snap1, "slot_1", TEST_SAVE_DIR)
	t.assert_eq(rw_res.get("ok", false), true, "rewind to day 1 succeeds even with corrupt sibling present")
	t.assert_eq(gs.day_in_year, 1, "day restored to 1")
	t.assert_eq(gs.cash, 40, "cash restored to 40")
	t.assert_eq(gs.owned_upgrades.size(), 0, "later upgrades not leaked after rewind")
	t.assert_eq(gs.story_flags.has("later_flag"), false, "later story flags not leaked after rewind")

	var snaps: Array = sm.list_snapshots("slot_1", TEST_SAVE_DIR)
	t.assert_true(snaps.size() >= 2, "intact snapshots preserved in listing")

	_cleanup_test_saves()
