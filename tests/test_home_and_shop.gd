extends RefCounted

func run(t) -> void:
	var root: Window = t.root
	var ledger_res := load("res://scenes/home/home_ledger_scene.tscn")
	var shop_res := load("res://scenes/home/season_shop_scene.tscn")
	var ending_res := load("res://scenes/home/ending_and_gameover_scene.tscn")
	t.assert_true(ledger_res != null, "home_ledger_scene.tscn must exist")
	t.assert_true(shop_res != null, "season_shop_scene.tscn must exist")
	t.assert_true(ending_res != null, "ending_and_gameover_scene.tscn must exist")
	if ledger_res == null or shop_res == null or ending_res == null:
		return

	# 1. HomeLedgerScene with erase_seasonal_bill + Review Focus #3 unpayable guard
	var ledger = ledger_res.instantiate()
	root.add_child(ledger)
	var next_action := {"val": ""}
	ledger.day_completed.connect(func(act: String): next_action["val"] = act)

	GameState.start_new_game(1, 15, false)
	GameState.cash = 10
	GameState.active_day_effects["erase_seasonal_bill"] = true
	ledger.load_evening({"dishes_washed": 5, "dish_earnings": 25, "anomaly_tips": 0, "jumpscared": false, "hospital_fine": 0})
	t.assert_eq(ledger.get_displayed_seasonal_cost(), 0, "erase_seasonal_bill displays seasonal cost as 0")

	ledger.set_selections({"pay_rent": true, "food_tier": "full", "pay_seasonal": true, "medicine_targets": []})
	var bad_res: Dictionary = ledger.confirm_evening()
	t.assert_eq(bad_res.get("ok", true), false, "unpayable ledger selection rejected")
	t.assert_eq(next_action["val"], "", "rejected evening does not emit day_completed")

	# Now give enough cash on Day 15 -> emits season_shop
	GameState.cash = 90
	ledger.load_evening({"dishes_washed": 8, "dish_earnings": 40, "anomaly_tips": 10, "jumpscared": false, "hospital_fine": 0})
	ledger.set_selections({"pay_rent": true, "food_tier": "full", "pay_seasonal": true, "medicine_targets": []})
	var ok_res: Dictionary = ledger.confirm_evening()
	t.assert_eq(ok_res.get("ok", false), true, "affordable Day 15 evening confirms")
	t.assert_eq(next_action["val"], "season_shop", "Day 15 routes to season_shop")

	# Day 60 -> routes to year_ending first
	next_action["val"] = ""
	GameState.start_new_game(1, 60, false)
	GameState.cash = 150
	ledger.load_evening({"dishes_washed": 10, "dish_earnings": 70, "anomaly_tips": 15, "jumpscared": false, "hospital_fine": 0})
	ledger.set_selections({"pay_rent": true, "food_tier": "full", "pay_seasonal": true, "medicine_targets": []})
	ledger.confirm_evening()
	t.assert_eq(next_action["val"], "year_ending", "Day 60 routes to year_ending")

	# 2 hospitalized family members -> routes to game_over
	next_action["val"] = ""
	GameState.start_new_game(1, 46, false)
	GameState.cash = 0
	GameState.family["mother_in_law"]["health"] = 5
	GameState.family["younger_child"]["health"] = 5
	ledger.load_evening({"dishes_washed": 0, "dish_earnings": 0, "anomaly_tips": 0, "jumpscared": false, "hospital_fine": 0})
	ledger.set_selections({"pay_rent": false, "food_tier": "none", "pay_seasonal": false, "medicine_targets": []})
	ledger.confirm_evening()
	t.assert_eq(next_action["val"], "game_over", "2 hospitalized members triggers game_over")
	ledger.free()

	# 2. SeasonShopScene: buys home_insulation once, prevents duplicate, discounts winter heating
	var shop = shop_res.instantiate()
	root.add_child(shop)
	GameState.start_new_game(1, 15, false)
	GameState.cash = 100
	shop.open_shop()
	t.assert_eq(shop.try_buy_upgrade("home_insulation"), true, "buys home_insulation upgrade")
	t.assert_eq(GameState.has_upgrade("home_insulation"), true, "home_insulation saved to GameState")
	t.assert_eq(shop.try_buy_upgrade("home_insulation"), false, "duplicate upgrade purchase blocked")
	var winter_after := EndlessScaler.get_seasonal_bill_cost_for_season(34, "winter", 1, "", GameState.owned_upgrades)
	t.assert_eq(winter_after, 26, "purchased home_insulation reduces winter heating to 26")
	shop.free()

	# 3. EndingAndGameOverScene: computes valid ending ID and emits continue_endless_requested
	var ending = ending_res.instantiate()
	root.add_child(ending)
	var cont := {"pressed": false}
	ending.continue_endless_requested.connect(func(): cont["pressed"] = true)
	GameState.start_new_game(1, 60, false)
	GameState.story_flags["ally_anomalies"] = true
	GameState.story_flags["helped_rebels_autumn"] = true
	var ending_id: String = ending.show_year_ending()
	t.assert_eq(ending_id, "anomaly_ally", "ally flags produce anomaly_ally ending")
	ending.trigger_continue_endless()
	t.assert_eq(cont["pressed"], true, "continue endless emits signal")
	ending.free()
