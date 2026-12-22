extends RefCounted

func run(t) -> void:
	var root: Window = t.root
	var combat_res := load("res://scenes/anomalies/combat_anomaly.tscn")
	var puzzle_res := load("res://scenes/anomalies/puzzle_anomaly.tscn")
	t.assert_true(combat_res != null, "combat_anomaly.tscn must exist")
	t.assert_true(puzzle_res != null, "puzzle_anomaly.tscn must exist")
	if combat_res == null or puzzle_res == null:
		return

	# 1. CombatAnomaly win: parry during telegraph -> scrub while stunned -> resolved success
	var combat = combat_res.instantiate()
	root.add_child(combat)
	var combat_def: Dictionary = ContentDB.get_anomaly_def("chomping_pot")
	combat.setup(combat_def, {})
	var win_res := {}
	combat.resolved.connect(func(r: Dictionary): win_res.merge(r, true))

	combat.force_telegraph_for_test()
	t.assert_eq(combat.attempt_parry(), true, "parry succeeds during telegraph window")
	t.assert_eq(combat.get_phase(), "stunned", "parry transitions combat to stunned")
	combat.scrub_stunned(0.6)
	t.assert_eq(win_res.is_empty(), true, "partial scrub does not resolve yet")
	combat.scrub_stunned(0.6)
	t.assert_eq(win_res.get("success", false), true, "full scrub resolves combat successfully")
	t.assert_true(int(win_res.get("reward", 0)) > 0, "combat success grants positive reward")
	t.assert_eq(win_res.get("trigger_jumpscare", true), false, "combat win does not trigger jumpscare")
	t.assert_true(combat.size.y <= 760.0, "combat panel fits inside sink slot without covering top service window")
	combat.free()

	# 2. CombatAnomaly loss: 3 missed telegraphed bites -> trigger_jumpscare = true
	var combat2 = combat_res.instantiate()
	root.add_child(combat2)
	combat2.setup(combat_def, {})
	var loss_res := {}
	combat2.resolved.connect(func(r: Dictionary): loss_res.merge(r, true))
	combat2.trigger_bite_for_test()
	combat2.trigger_bite_for_test()
	t.assert_eq(combat2.get_bites_taken(), 2, "2 bites tracked before death")
	t.assert_eq(loss_res.is_empty(), true, "not dead after 2 bites")
	combat2.trigger_bite_for_test()
	t.assert_eq(combat2.get_bites_taken(), 3, "3rd bite recorded")
	t.assert_eq(loss_res.get("trigger_jumpscare", false), true, "3 bites triggers jumpscare")
	combat2.free()

	# 3. PuzzleAnomaly wrong step -> threat_pulse; exact order -> resolved success
	var puzzle = puzzle_res.instantiate()
	root.add_child(puzzle)
	var puzzle_def: Dictionary = ContentDB.get_anomaly_def("sealed_eye_plate")
	puzzle.setup(puzzle_def, {})
	var p_res := {}
	var pulses := {"total": 0.0, "count": 0}
	puzzle.resolved.connect(func(r: Dictionary): p_res.merge(r, true))
	puzzle.threat_pulse.connect(func(d: float):
		pulses["total"] += d
		pulses["count"] += 1
	)
	var order: Array[int] = puzzle.get_expected_order()
	t.assert_true(order.size() >= 3, "puzzle has >=3 symbols in order")
	var wrong_idx := (order[0] + 1) % 4
	t.assert_eq(puzzle.interact_symbol(wrong_idx), false, "wrong first symbol rejected")
	t.assert_eq(pulses["count"], 1, "wrong symbol emits threat_pulse")
	t.assert_true(pulses["total"] > 0.0, "wrong symbol threat_pulse is positive")
	t.assert_eq(p_res.is_empty(), true, "wrong symbol does not resolve puzzle")

	for step_idx in order:
		t.assert_eq(puzzle.interact_symbol(step_idx), true, "correct symbol accepted")
	t.assert_eq(p_res.get("success", false), true, "completing sequence solves puzzle")
	t.assert_true(int(p_res.get("reward", 0)) > 0, "puzzle solve gives reward")
	t.assert_true(puzzle.size.y <= 760.0, "puzzle panel fits inside sink slot without covering top service window")
	puzzle.free()
