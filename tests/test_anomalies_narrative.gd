extends RefCounted

func run(t) -> void:
	var root: Window = t.root
	var riddle_res := load("res://scenes/anomalies/riddle_anomaly.tscn")
	var chat_res := load("res://scenes/anomalies/chat_anomaly.tscn")
	var genie_res := load("res://scenes/anomalies/genie_anomaly.tscn")
	var side_res := load("res://scenes/shift/side_interrupt_banner.tscn")
	t.assert_true(riddle_res != null, "riddle_anomaly.tscn must exist")
	t.assert_true(chat_res != null, "chat_anomaly.tscn must exist")
	t.assert_true(genie_res != null, "genie_anomaly.tscn must exist")
	t.assert_true(side_res != null, "side_interrupt_banner.tscn must exist")
	if riddle_res == null or chat_res == null or genie_res == null or side_res == null:
		return

	# 1. RiddleAnomaly: correct wins; 1st wrong -> threat_pulse; 2nd wrong -> jumpscare
	var r1 = riddle_res.instantiate()
	root.add_child(r1)
	r1.setup(ContentDB.get_anomaly_def("whispering_kettle"), {})
	var r1_out := {}
	r1.resolved.connect(func(res: Dictionary): r1_out.merge(res, true))
	var correct_idx: int = r1.get_correct_index()
	r1.submit_answer(correct_idx)
	t.assert_eq(r1_out.get("success", false), true, "correct riddle answer succeeds")
	t.assert_true(int(r1_out.get("reward", 0)) > 0, "correct riddle awards bonus")
	r1.free()

	var r2 = riddle_res.instantiate()
	root.add_child(r2)
	r2.setup(ContentDB.get_anomaly_def("whispering_kettle"), {})
	var r2_out := {}
	var r2_pulse := {"count": 0, "total": 0.0}
	r2.resolved.connect(func(res: Dictionary): r2_out.merge(res, true))
	r2.threat_pulse.connect(func(d: float):
		r2_pulse["count"] += 1
		r2_pulse["total"] += d
	)
	var wrong_idx: int = (r2.get_correct_index() + 1) % 3
	r2.submit_answer(wrong_idx)
	t.assert_eq(r2_pulse["count"], 1, "1st wrong riddle emits threat_pulse")
	t.assert_eq(r2_out.is_empty(), true, "1st wrong does not immediately end riddle")
	r2.submit_answer(wrong_idx)
	t.assert_eq(r2_out.get("trigger_jumpscare", false), true, "2nd wrong riddle triggers jumpscare")
	r2.free()

	# 2. ChatAnomaly: empathetic path grants positive affinity + threat_slow buff; rude path penalizes
	var c1 = chat_res.instantiate()
	root.add_child(c1)
	c1.setup(ContentDB.get_anomaly_def("cracked_mug"), {"affinity": 1})
	var c1_out := {}
	c1.resolved.connect(func(res: Dictionary): c1_out.merge(res, true))
	c1.choose_reply(0)
	c1.choose_reply(0)
	t.assert_eq(c1_out.get("success", false), true, "empathetic chat succeeds")
	t.assert_true(int(c1_out.get("affinity_delta", 0)) > 0, "empathetic chat raises affinity")
	t.assert_true(c1_out.get("special_effect", {}).has("threat_slow_seconds"), "empathetic chat gives threat_slow buff")
	c1.free()

	var c2 = chat_res.instantiate()
	root.add_child(c2)
	c2.setup(ContentDB.get_anomaly_def("cracked_mug"), {"affinity": 0})
	var c2_out := {}
	c2.resolved.connect(func(res: Dictionary): c2_out.merge(res, true))
	c2.choose_reply(1)
	c2.choose_reply(1)
	t.assert_true(int(c2_out.get("affinity_delta", 0)) < 0, "rude chat lowers affinity")
	t.assert_true(float(c2_out.get("threat_delta", 0.0)) > 0.0, "rude chat raises threat")
	c2.free()

	# 3. GenieAnomaly: rub-before-wish gate + accepted / refused / monkey_paw
	var g1 = genie_res.instantiate()
	root.add_child(g1)
	g1.setup(ContentDB.get_anomaly_def("magic_lamp"), {})
	var g1_out := {}
	g1.resolved.connect(func(res: Dictionary): g1_out.merge(res, true))
	g1.select_wish("erase_seasonal_bill", "accepted")
	t.assert_eq(g1_out.is_empty(), true, "wish ignored before lamp is rubbed to 1.0")
	g1.rub_lamp(0.5)
	g1.rub_lamp(0.6)
	t.assert_eq(g1.is_genie_emerged(), true, "rubbing lamp >= 1.0 summons genie")
	g1.select_wish("erase_seasonal_bill", "accepted")
	g1.confirm_outcome()
	t.assert_eq(g1_out.get("special_effect", {}).get("erase_seasonal_bill", false), true, "accepted erase_seasonal_bill sets effect")
	g1.free()

	var g2 = genie_res.instantiate()
	root.add_child(g2)
	g2.setup(ContentDB.get_anomaly_def("magic_lamp"), {})
	var g2_out := {}
	g2.resolved.connect(func(res: Dictionary): g2_out.merge(res, true))
	g2.rub_lamp(1.0)
	g2.select_wish("fill_register", "refused")
	g2.confirm_outcome()
	t.assert_eq(g2_out.get("special_effect", {}).is_empty(), true, "refused wish grants no effect")
	t.assert_eq(int(g2_out.get("reward", -1)), 0, "refused wish grants 0 bonus")
	g2.free()

	var g3 = genie_res.instantiate()
	root.add_child(g3)
	g3.setup(ContentDB.get_anomaly_def("magic_lamp"), {})
	var g3_out := {}
	g3.resolved.connect(func(res: Dictionary): g3_out.merge(res, true))
	g3.rub_lamp(1.0)
	g3.select_wish("silence_kitchen", "monkey_paw")
	g3.confirm_outcome()
	t.assert_eq(g3_out.get("special_effect", {}).get("freeze_threat", false), true, "monkey_paw still grants freeze_threat")
	t.assert_eq(g3_out.get("special_effect", {}).get("next_day_haunted", false), true, "monkey_paw curses next_day_haunted")
	g3.free()

	# 4. ShiftScene applies special effects & SideInterruptBanner works non-blocking
	var shift = load("res://scenes/shift/shift_scene.tscn").instantiate()
	root.add_child(shift)
	GameState.start_new_game(2, 1, true)
	shift.start_shift()
	shift.apply_special_effect({"erase_seasonal_bill": true, "freeze_threat": true, "next_day_haunted": true})
	t.assert_eq(GameState.active_day_effects.get("erase_seasonal_bill", false), true, "ShiftScene stores erase_seasonal_bill")
	t.assert_eq(GameState.active_day_effects.get("next_day_haunted", false), true, "ShiftScene stores next_day_haunted")
	t.assert_eq(shift.threat_controller.frozen_for_shift, true, "ShiftScene freezes ThreatController")
	shift.free()

	var banner = side_res.instantiate()
	root.add_child(banner)
	var b_state := {"dismissed": false}
	banner.dismissed.connect(func(): b_state["dismissed"] = true)
	banner.trigger_interrupt()
	t.assert_eq(banner.visible, true, "SideInterruptBanner visible when triggered")
	banner.dismiss_interrupt()
	t.assert_eq(b_state["dismissed"], true, "SideInterruptBanner emits dismissed")
	banner.free()
