extends RefCounted

func run(t) -> void:
	var root: Window = t.root

	# 1. DishPlate scrubbing coverage >= 0.95 emits cleaned(wage) once
	var plate_scene := load("res://scenes/shift/dish_plate.tscn")
	t.assert_true(plate_scene != null, "dish_plate.tscn must exist")
	if plate_scene == null:
		return
	var plate = plate_scene.instantiate()
	root.add_child(plate)
	plate.setup(6, 1.0)
	var clean_hits := {"count": 0, "wage": 0}
	plate.cleaned.connect(func(w: int):
		clean_hits["count"] += 1
		clean_hits["wage"] = w
	)
	var cov := 0.0
	for _pass in range(3):
		for gy in range(4):
			for gx in range(4):
				cov = plate.scrub_at_local_pos(Vector2(-75 + gx * 50, -75 + gy * 50), 60.0)
	t.assert_true(cov >= 0.95, "scrubbing all cells reaches >= 0.95 coverage")
	t.assert_eq(clean_hits["count"], 1, "cleaned emitted exactly once")
	t.assert_eq(clean_hits["wage"], 6, "cleaned emits exact base wage")
	# Extra scrub does not double-emit
	plate.scrub_at_local_pos(Vector2.ZERO, 80.0)
	t.assert_eq(clean_hits["count"], 1, "extra scrub after clean must not re-emit")
	plate.free()

	# 2. ThreatController stages, countermeasure & cooldown
	var tc := ThreatController.new()
	var stages_seen: Array[int] = []
	var scared := {"fired": false}
	tc.stage_changed.connect(func(s: int): stages_seen.append(s))
	tc.jumpscare_triggered.connect(func(): scared["fired"] = true)

	t.assert_eq(tc.get_stage(), 0, "starts at stage 0")
	tc.add_threat(40.0)
	t.assert_eq(tc.get_stage(), 1, "40 threat is stage 1 (35..69)")
	tc.add_threat(35.0)
	t.assert_eq(tc.get_stage(), 2, "75 threat is stage 2 (70..99)")

	t.assert_eq(tc.activate_countermeasure(), true, "first countermeasure succeeds")
	t.assert_approx(tc.threat, 47.0, 0.01, "countermeasure drops threat by 28.0")
	t.assert_eq(tc.activate_countermeasure(), false, "immediate repeat blocked by cooldown")

	# 3. Review Focus #5: combat/genie caps threat at 90.0 even with huge stack overflow
	tc.reset()
	tc.active_archetype = "combat"
	for _i in range(60):
		tc.tick(1.0, 12, 4)
	t.assert_true(tc.threat <= 90.01, "threat capped at <=90 during combat")
	t.assert_eq(scared["fired"], false, "jumpscare must NOT fire during combat cap")

	tc.reset()
	tc.active_archetype = "genie"
	for _i in range(60):
		tc.tick(1.0, 12, 4)
	t.assert_true(tc.threat <= 90.01, "threat capped at <=90 during genie")
	t.assert_eq(scared["fired"], false, "jumpscare must NOT fire during genie cap")

	# Clearing archetype lets threat cross 100 and trigger jumpscare
	tc.active_archetype = ""
	for _i in range(15):
		tc.tick(1.0, 12, 4)
	t.assert_eq(scared["fired"], true, "clearing combat/genie lets threat reach 100 and jumpscare")
	t.assert_eq(tc.get_stage(), 3, "stage 3 at 100 threat")

	# Chat/riddle/puzzle allows ticking AND countermeasure
	tc.reset()
	tc.active_archetype = "chat"
	tc.add_threat(50.0)
	var before_chat := tc.threat
	tc.tick(2.0, 8, 4)
	t.assert_true(tc.threat > before_chat, "threat continues ticking during chat")
	t.assert_eq(tc.activate_countermeasure(), true, "countermeasure remains usable during chat")

	# 4. ShiftScene jumpscare ends shift with mandatory penalty
	var shift_scene_res := load("res://scenes/shift/shift_scene.tscn")
	t.assert_true(shift_scene_res != null, "shift_scene.tscn must exist")
	if shift_scene_res == null:
		return
	var shift = shift_scene_res.instantiate()
	root.add_child(shift)
	var finished_summary := {}
	shift.shift_finished.connect(func(sum: Dictionary): finished_summary.merge(sum, true))
	GameState.start_new_game(1, 1, false)
	shift.start_shift()
	shift.trigger_jumpscare("kitchen_shadow", true)
	t.assert_eq(finished_summary.get("jumpscared", false), true, "jumpscare marks shift summary jumpscared=true")
	t.assert_true(int(finished_summary.get("hospital_fine", 0)) > 0, "jumpscare writes mandatory hospital_fine > 0")
	shift.free()
