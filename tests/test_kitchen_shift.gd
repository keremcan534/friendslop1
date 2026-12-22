extends RefCounted
## The orchestrator: views, lockouts, queue, rack, leaks and Milestone 1 anomalies working together.

const STEP := 0.05

func _shift(day: int = 20, upgrades: Array = [], seed_value: int = 5) -> KitchenShiftController:
	var shift := KitchenShiftController.new()
	shift.setup(ShiftTuning.build(day, 1, upgrades, {}), seed_value)
	shift.begin()
	return shift

func _quiet(shift: KitchenShiftController) -> KitchenShiftController:
	shift.vent.enabled = false
	shift.door.enabled = false
	shift.pressure.enabled = false
	shift.shutter.silenced = true
	return shift

func _run(shift: KitchenShiftController, seconds: float) -> void:
	var left := seconds
	while left > 0.0001:
		shift.advance(minf(STEP, left))
		left -= STEP

func run(t) -> void:
	_test_views_and_lockout(t)
	_test_noise_from_actions(t)
	_test_darkness(t)
	_test_floor_leak(t)
	_test_rack_and_counters(t)
	_test_anomalies(t)
	_test_fairness(t)
	_test_lifetime(t)

func _test_views_and_lockout(t) -> void:
	var shift := _quiet(_shift())
	t.assert_eq(shift.view, "CENTER", "Shift starts at the centre wall")
	t.assert_true(shift.pan(-1) and shift.view == "LEFT", "Pan left")
	t.assert_eq(shift.pan(-1), false, "Cannot pan past the left wall")
	t.assert_true(shift.pan(1) and shift.pan(1) and shift.view == "RIGHT", "Pan across to the right wall")
	t.assert_eq(shift.request_view("CEILING"), false, "Unknown views are rejected")
	t.assert_eq(shift.toggle_light(), false, "The light switch is out of reach from the right wall")
	shift.request_view("LEFT")
	t.assert_true(shift.swing_broom() == false and shift.set_valve_held(true) == false, "Right wall tools are out of reach from the left wall")

	shift.request_view("CENTER")
	shift.complete_dish(6)
	var earned := shift.get_total_earned()
	var fired: Array = []
	shift.jumpscare_triggered.connect(func(a: String): fired.append(a))
	shift.trigger_jumpscare("vent_monster")
	shift.trigger_jumpscare("door_monster")
	t.assert_eq(fired, ["vent_monster"], "Only the first jumpscare counts")
	t.assert_true(shift.pan(1) == false and shift.view == "CENTER", "Jumpscare locks the view")
	t.assert_eq(shift.scrub(100.0, 0.1), false, "Jumpscare locks scrubbing")
	t.assert_eq(shift.press_tool("service_bell"), "blocked", "Jumpscare locks the counter tools")
	t.assert_eq(shift.set_peeking(true), false, "Jumpscare locks the peephole")
	t.assert_eq(shift.pull_drain(), false, "Jumpscare locks the drain")
	shift.view = "RIGHT"
	t.assert_true(shift.bank_rack() == 0 and not shift.swing_broom() and not shift.set_valve_held(true), "Jumpscare locks the right wall")
	shift.view = "LEFT"
	t.assert_eq(shift.toggle_light(), false, "Jumpscare locks the light switch")
	shift.complete_dish(6)
	shift.resolve_anomaly({"anomaly_id": "magic_lamp", "success": true, "reward": 45})
	t.assert_eq(shift.get_total_earned(), earned, "Nothing is earned after a jumpscare")
	t.assert_eq(shift.get_dirty_count(), 0, "The sink is cleared on a jumpscare")
	var clock := shift.time_remaining
	_run(shift, 1.0)
	t.assert_eq(shift.time_remaining, clock, "The clock stops on a jumpscare")

func _test_noise_from_actions(t) -> void:
	var gentle := _quiet(_shift())
	var rough := _quiet(_shift())
	gentle.scrub(400.0, 1.0)
	rough.scrub(400.0, 0.12)
	t.assert_true(gentle.noise.level > 0.0 and rough.noise.level > gentle.noise.level * 3.0, "Fast scrubbing is much louder than gentle scrubbing")
	var broom := _quiet(_shift())
	var wrapped := _quiet(_shift(20, ["wrapped_broom"]))
	for s in [broom, wrapped]:
		s.request_view("RIGHT")
		s.swing_broom()
	t.assert_true(broom.noise.level > 0.0 and wrapped.noise.level < broom.noise.level * 0.5, "Wrapped Broom makes a real swing quieter")

func _test_darkness(t) -> void:
	var shift := _quiet(_shift())
	var lit := shift.get_scrub_multiplier()
	var changes: Array = []
	shift.light_changed.connect(func(on: bool): changes.append(on))
	shift.request_view("LEFT")
	shift.toggle_light()
	t.assert_true(not shift.is_light_on() and shift.get_scrub_multiplier() < lit * 0.5, "Scrubbing is heavily slowed in the dark")
	shift.toggle_light()
	t.assert_true(changes == [false, true] and is_equal_approx(shift.get_scrub_multiplier(), lit), "Light and scrub speed come back")
	t.assert_true(_shift(20, ["fast_sponge"]).get_scrub_multiplier() > lit, "Fast Sponge speeds up the 3-wall sink")

func _test_floor_leak(t) -> void:
	var cues: Array = []
	var shift := _quiet(_shift())
	shift.cue.connect(func(id: String, _m: String): cues.append(id))
	# The fresh sink drains for the short grace period first, then rises past the leak level.
	shift.water.level = 79.0
	_run(shift, 6.0)
	t.assert_true("floor_leak" in cues and shift.water.leaking, "A backed-up sink leaks onto the floor")
	_run(shift, float(shift.tuning["water"]["short_delay_seconds"]) + 0.1)
	t.assert_true("light_shorted" in cues and not shift.is_light_on(), "The leak shorts the left light")
	t.assert_true(shift.pull_drain(), "The drain works during the blackout")
	_run(shift, 1.5)
	t.assert_true(shift.is_light_on() and "power_restored" in cues, "Draining the sink restores power early")
	t.assert_eq(shift.jumpscared, false, "A leak on its own is never fatal")

	var waited := _quiet(_shift())
	waited.water.level = 95.0
	_run(waited, 3.0)
	t.assert_eq(waited.is_light_on(), false, "Short is active")
	_run(waited, float(waited.tuning["water"]["short_seconds"]))
	t.assert_true(waited.is_light_on() and not waited.water.leaking, "Waiting out the short also restores power")
	_run(waited, 3.0)
	t.assert_true(waited.is_light_on(), "The leak does not restart straight away")

	# A blackout that lands on a breathing monster stays fair
	var fair := _quiet(_shift())
	fair.door.enabled = true
	fair.door.start_cue()
	fair.water.level = 95.0
	_run(fair, 3.0)
	t.assert_eq(fair.door.state, DoorDefenseController.State.HOLDING, "The forced blackout hides the player")
	fair.pull_drain()
	_run(fair, 1.6)
	fair.pull_drain()
	_run(fair, 1.0)
	t.assert_true(fair.is_light_on() and not fair.jumpscared, "Power returning on a breathing monster is not an instant kill")

func _test_rack_and_counters(t) -> void:
	var shift := _quiet(_shift())
	for _i in range(5):
		if shift.dirty_queue.is_empty() and shift.current_item.is_empty():
			shift._on_batch_ready([{"type": "normal"}, {"type": "normal"}])
		shift.complete_dish(6)
	t.assert_true(shift.dishes_washed == 5 and shift.dish_earnings == 30, "Washing pays the full wage at once")
	t.assert_eq(shift.rack.plates.size(), 5, "Washed plates appear on the right rack")
	t.assert_eq(shift.bank_rack(), 0, "The rack is only reachable from the right wall")
	shift.request_view("RIGHT")
	var payout := shift.bank_rack()
	t.assert_true(payout > 0 and shift.rack_bonus == payout, "Banking credits the bundle payout")
	t.assert_true(shift.dishes_washed == 5 and shift.anomalies_resolved == 0 and shift.dish_earnings == 30, "Banking never touches the dish or anomaly counters")
	t.assert_eq(shift.get_total_earned(), 30 + payout, "Shift total adds wage and rack bonus")

	shift.request_view("CENTER")
	shift.complete_dish(6)
	shift.trigger_jumpscare("heat_valve")
	shift.settle_rack()
	t.assert_eq(shift.rack_bonus, payout, "A jumpscare keeps banked cash and forfeits the rest")

	var end := _quiet(_shift())
	var log := {"expired": 0}
	end.time_expired.connect(func(): log["expired"] += 1)
	end.time_remaining = 0.5
	_run(end, 2.0)
	t.assert_true(log["expired"] == 1 and not end.running, "The shift ends once when time runs out")

func _test_anomalies(t) -> void:
	for def in ContentDB.get_all_anomalies():
		var id := str(def["id"])
		var shift := _quiet(_shift())
		shift.dirty_queue = [{"type": "anomaly", "id": id}, {"type": "normal"}]
		shift.complete_dish(6)
		t.assert_true(shift.is_anomaly_active() and str(shift.current_item["archetype"]) == str(def["archetype"]), "%s arrives from the queue as %s" % [id, def["archetype"]])
		shift.resolve_anomaly({"anomaly_id": id, "archetype": def["archetype"], "success": true, "reward": 20, "threat_delta": -4.0, "special_effect": {}})
		t.assert_true(shift.anomalies_resolved == 1 and shift.dishes_washed == 1, "%s counts apart from normal dishes" % id)
		t.assert_true(shift.anomaly_tips == 20 and not shift.is_anomaly_active(), "%s pays its tip and leaves the sink" % id)
		t.assert_eq(str(shift.current_item["type"]), "normal", "A normal dish follows %s" % id)

	var kettle := _quiet(_shift())
	kettle.threat.threat = 85.0
	kettle.current_item = {"type": "anomaly", "id": "whispering_kettle", "archetype": "riddle"}
	kettle.resolve_anomaly({"anomaly_id": "whispering_kettle", "archetype": "riddle", "success": false, "threat_delta": 22.0, "trigger_jumpscare": true})
	t.assert_eq(kettle.jumpscare_attribution, "whispering_kettle", "Kettle jumpscare keeps its own attribution")

	var chat := _quiet(_shift())
	chat.noise.level = 40.0
	chat.current_item = {"type": "anomaly", "id": "cracked_mug", "archetype": "chat"}
	chat.resolve_anomaly({"anomaly_id": "cracked_mug", "success": true, "reward": 27, "threat_delta": -8.0, "special_effect": {"threat_slow_seconds": 25.0}})
	t.assert_true(chat.noise.level < 40.0 and chat.threat.slow_buff_timer > 0.0, "A friendly chat calms noise and the kitchen threat")

	var wish := _shift()
	wish.shutter.place_monster("bell_watcher")
	wish.apply_special_effect({"freeze_threat": true})
	t.assert_true(wish.threat.frozen_for_shift and not wish.shutter.is_occupied() and not wish.shutter.place_monster("bell_watcher"), "The silence wish keeps the shutter clear")

func _test_fairness(t) -> void:
	for archetype in ["combat", "genie"]:
		var shift := _shift()
		shift.current_item = {"type": "anomaly", "id": "chomping_pot", "archetype": archetype}
		shift.vent.start_cue()
		shift.door.start_cue()
		shift.shutter.place_monster("fast_lunger")
		shift.pressure.pressure = 88.0
		shift.threat.threat = 88.0
		_run(shift, 60.0)
		t.assert_eq(shift.jumpscared, false, "Background threats cannot kill during %s" % archetype)
		t.assert_true(shift.pressure.pressure <= 90.01 and shift.threat.threat <= 90.01, "Meters hold at their ceiling during %s" % archetype)
		shift.resolve_anomaly({"anomaly_id": "chomping_pot", "success": true, "reward": 10})
		t.assert_true(shift.vent.get_grace_left() >= 4.0, "There is time to respond after %s" % archetype)
	var riddle := _shift()
	riddle.current_item = {"type": "anomaly", "id": "whispering_kettle", "archetype": "riddle"}
	riddle.vent.start_cue()
	_run(riddle, 15.0)
	t.assert_eq(riddle.jumpscare_attribution, "vent_monster", "Background threats keep running during a riddle")

	var spaced := _shift()
	spaced.door._spawn_left = 0.5
	spaced.shutter._arrival_left = 0.5
	spaced.vent.start_cue()
	t.assert_true(spaced.door.get_spawn_left() >= 5.0 and spaced.shutter._arrival_left >= 5.0, "Alarms never start at the same moment")

	var ghost := _quiet(_shift())
	ghost.threat.threat = 99.5
	_run(ghost, 3.0)
	t.assert_eq(ghost.jumpscare_attribution, "kitchen_shadow", "The Milestone 1 kitchen threat still ends in kitchen_shadow")

	# A full idle shift never crashes and always reports a known attribution
	for seed_value in range(6):
		var idle := _shift(50, [], seed_value)
		_run(idle, 160.0)
		t.assert_true(idle.jumpscared and idle.jumpscare_attribution != "", "Ignoring everything in winter ends in a jumpscare")

func _test_lifetime(t) -> void:
	var shift := _shift()
	var ref: WeakRef = weakref(shift)
	_run(shift, 2.0)
	shift = null
	t.assert_true(ref.get_ref() == null, "A finished shift controller is freed (no reference cycle)")
