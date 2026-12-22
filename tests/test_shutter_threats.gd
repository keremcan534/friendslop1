extends RefCounted
## Peephole, fog, and all five data-driven shutter monsters.

const STEP := 0.05
const TOOLS := ["service_bell", "harmonica", "dirty_rag", "shutter_slam"]
const REQUIRED_FIELDS := [
	"id", "required_tool", "counter_duration", "noise_level", "requires_stillness",
	"departure_delay", "wrong_tool_result", "tell_audio", "tell_visual", "jumpscare_attribution"
]

func _shift(day: int = 20, upgrades: Array = [], seed_value: int = 11) -> KitchenShiftController:
	var shift := KitchenShiftController.new()
	shift.setup(ShiftTuning.build(day, 1, upgrades, {}), seed_value)
	shift.begin()
	# Only the shutter is under test here.
	shift.vent.enabled = false
	shift.door.enabled = false
	shift.pressure.enabled = false
	return shift

func _run(shift: KitchenShiftController, seconds: float) -> void:
	var left := seconds
	while left > 0.0001:
		shift.advance(minf(STEP, left))
		left -= STEP

func _counter(shift: KitchenShiftController, tool_id: String) -> String:
	var result := shift.press_tool(tool_id)
	if result == "holding":
		_run(shift, 2.0)
	return result

func run(t) -> void:
	_test_data(t)
	_test_peephole(t)
	_test_fog(t)
	_test_arrivals(t)
	_test_counters(t)
	_test_wrong_tools_and_blind_open(t)
	_test_blind_mimic(t)
	_test_fast_lunger(t)
	_test_batches(t)

func _test_data(t) -> void:
	var ids: Array = []
	for def in ContentDB.get_shutter_threats():
		ids.append(def["id"])
		for field in REQUIRED_FIELDS:
			t.assert_true(def.has(field), "%s defines %s" % [def["id"], field])
		t.assert_eq(def["jumpscare_attribution"], "shutter_" + str(def["id"]), "%s uses its exact attribution key" % def["id"])
	ids.sort()
	t.assert_eq(ids, ["bell_watcher", "blind_mimic", "fast_lunger", "grease_gremlin", "melody_fiend"], "All five shutter monsters load from data")

func _test_peephole(t) -> void:
	var shift := _shift()
	var limit := shift.shutter.get_stare_limit()
	t.assert_true(limit >= 2.5 and limit <= 3.5, "Base stare limit stays inside 2.5–3.5 s")
	t.assert_true(shift.set_peeking(true), "Peephole opens from the centre view")
	_run(shift, limit - 0.2)
	t.assert_eq(shift.jumpscared, false, "Staring just under the limit is safe")
	shift.set_peeking(false)
	var peak := shift.shutter.stare_time
	_run(shift, 1.0)
	t.assert_true(shift.shutter.stare_time < peak and shift.shutter.stare_time > 0.0, "Stare exposure decays slowly, not instantly")
	shift.set_peeking(true)
	_run(shift, limit)
	t.assert_eq(shift.jumpscare_attribution, "peephole_stare", "Exceeding the stare limit triggers peephole_stare")

	var upgraded := _shift(20, ["clear_brass_peephole"])
	t.assert_approx(upgraded.shutter.get_stare_limit(), limit + 1.0, 0.001, "Clear Brass Peephole adds one second")
	upgraded.set_peeking(true)
	_run(upgraded, limit + 0.5)
	t.assert_eq(upgraded.jumpscared, false, "Upgraded peephole survives past the base limit")

	var side := _shift()
	side.request_view("LEFT")
	t.assert_eq(side.set_peeking(true), false, "Peephole is only reachable from the centre view")
	side.request_view("CENTER")
	side.set_peeking(true)
	side.request_view("RIGHT")
	t.assert_eq(side.shutter.is_peeking(), false, "Turning away stops peeking")

func _test_fog(t) -> void:
	var shift := _shift()
	shift.pressure.enabled = true
	shift.pressure.pressure = 80.0
	shift.request_view("RIGHT")
	shift.set_valve_held(true)
	_run(shift, 1.5)
	shift.set_valve_held(false)
	var fogged := shift.shutter.fog
	t.assert_true(fogged > 0.4 and shift.pressure.pressure < 40.0, "Venting pressure fogs the peephole")
	_run(shift, 2.0)
	t.assert_true(shift.shutter.fog < fogged, "Fog clears by itself over time")

	shift.request_view("CENTER")
	shift.shutter.place_monster("bell_watcher")
	shift.shutter.fog = 1.0
	shift.set_peeking(true)
	_run(shift, 0.6)
	t.assert_eq(shift.shutter.is_revealed(), false, "Thick fog hides the silhouette")
	shift.set_peeking(false)
	shift.wipe_glass()
	t.assert_eq(shift.wipe_glass(), false, "Wiping takes a moment")
	_run(shift, 0.6)
	t.assert_true(shift.shutter.fog < 0.55, "Wiping the glass clears fog quickly")
	shift.set_peeking(true)
	_run(shift, 0.6)
	t.assert_eq(shift.shutter.is_revealed(), true, "Silhouette is readable through clear glass")

	var base := _shift()
	var clear := _shift(20, ["clear_brass_peephole"])
	for s in [base, clear]:
		s.shutter.fog = 1.0
		_run(s, 3.0)
	t.assert_true(clear.shutter.fog < base.shutter.fog, "Clear Brass Peephole clears fog faster")
	for s in [base, clear]:
		s.shutter.fog = 1.0
		s.wipe_glass()
		_run(s, 0.6)
	t.assert_true(clear.shutter.fog < base.shutter.fog, "Clear Brass Peephole wipes better too")
	var spring := _shift(5)
	var summer := _shift(20)
	spring.shutter.add_fog(0.4)
	summer.shutter.add_fog(0.4)
	t.assert_true(summer.shutter.fog > spring.shutter.fog, "Summer steam is thicker")

	var dark := _shift()
	dark.shutter.place_monster("bell_watcher")
	dark.request_view("LEFT")
	dark.toggle_light()
	dark.request_view("CENTER")
	dark.set_peeking(true)
	_run(dark, 0.8)
	t.assert_eq(dark.shutter.is_revealed(), false, "A dark room hides the silhouette")

func _test_arrivals(t) -> void:
	var shift := _shift()
	t.assert_eq(shift.shutter.get_occupant(), "clear", "The shutter starts clear")
	_run(shift, float(shift.tuning["shutter"]["first_arrival_max"]) + 0.2)
	t.assert_true(shift.shutter.is_occupied(), "A monster arrives inside the first arrival window")
	var calm := _shift()
	var loud := _shift()
	for _i in range(100):
		loud.noise.level = 100.0
		loud.advance(STEP)
		calm.advance(STEP)
	t.assert_true(loud.shutter._arrival_left < calm.shutter._arrival_left, "Noise brings shutter monsters sooner")

func _test_counters(t) -> void:
	for monster_id in {"bell_watcher": "service_bell", "melody_fiend": "harmonica", "grease_gremlin": "dirty_rag", "fast_lunger": "shutter_slam"}:
		var tool_id: String = ContentDB.get_shutter_threat_def(monster_id)["required_tool"]
		var shift := _shift()
		var log := {"cleared": ""}
		shift.shutter.monster_cleared.connect(func(id: String): log["cleared"] = id)
		shift.shutter.place_monster(monster_id)
		shift.water.level = 30.0
		var result := _counter(shift, tool_id)
		t.assert_true(result in ["countered", "holding"], "%s is countered by %s" % [monster_id, tool_id])
		t.assert_true(shift.noise.level > 0.0, "%s makes noise" % tool_id)
		_run(shift, 1.5)
		t.assert_eq(shift.jumpscared, false, "Correct tool against %s is safe" % monster_id)
		t.assert_eq(log["cleared"], monster_id, "%s leaves after its departure delay" % monster_id)
		t.assert_eq(shift.shutter.get_occupant(), "clear", "Peephole reads clear after %s leaves" % monster_id)
		t.assert_eq(shift.pull_shutter(), "opening", "Shutter opens safely after %s leaves" % monster_id)

	# A riff cut short changes nothing
	var riff := _shift()
	riff.shutter.place_monster("melody_fiend")
	riff.press_tool("harmonica")
	_run(riff, 0.8)
	riff.release_tool()
	_run(riff, 2.0)
	t.assert_eq(riff.shutter.get_occupant(), "melody_fiend", "An unfinished riff does not calm the melody fiend")
	t.assert_true(not riff.jumpscared, "An unfinished correct riff is not punished")

	# Relative loudness
	var levels := {}
	for tool_id in TOOLS:
		var s := _shift()
		s.press_tool(tool_id)
		_run(s, 1.6)
		levels[tool_id] = s.noise.level
	var slam := _shift()
	slam.press_tool("shutter_slam")
	t.assert_true(slam.noise.level > 40.0, "Shutter slam is a very high spike")
	t.assert_true(levels["shutter_slam"] > levels["harmonica"] and levels["harmonica"] > levels["dirty_rag"], "Slam > harmonica > rag in loudness")

	var pushed := _shift()
	pushed.vent.enabled = true
	pushed.door.enabled = true
	var vent_before := pushed.vent.get_spawn_left()
	var door_before := pushed.door.get_spawn_left()
	pushed.press_tool("shutter_slam")
	t.assert_true(pushed.vent.get_spawn_left() < vent_before and pushed.door.get_spawn_left() < door_before, "The clang pushes the vent and door monsters closer")

	var rag := _shift()
	rag.water.level = 30.0
	rag.press_tool("dirty_rag")
	t.assert_true(rag.water.level < 30.0, "The rag splash uses a little sink water")

	var dread := _shift()
	dread.threat.add_threat(60.0)
	dread.press_tool("service_bell")
	t.assert_approx(dread.threat.threat, 32.0, 0.01, "The bell still drops the kitchen threat by 28")

func _test_wrong_tools_and_blind_open(t) -> void:
	for def in ContentDB.get_shutter_threats():
		var id := str(def["id"])
		var expected := "shutter_" + id
		var open := _shift()
		open.shutter.place_monster(id)
		t.assert_eq(open.pull_shutter(), "jumpscare", "Opening on %s is fatal" % id)
		t.assert_eq(open.jumpscare_attribution, expected, "Blind open reports " + expected)
		t.assert_eq(open.pull_shutter(), "blocked", "No second pull after the jumpscare")
		for tool_id in TOOLS:
			if tool_id == str(def["required_tool"]):
				continue
			var wrong := _shift()
			wrong.shutter.place_monster(id)
			_counter(wrong, tool_id)
			t.assert_eq(wrong.jumpscare_attribution, expected, "%s against %s reports %s" % [tool_id, id, expected])

	# Schema option: backlash instead of a jumpscare
	var soft := _shift()
	var def_copy: Dictionary = soft.shutter.get_threat_def("bell_watcher")
	def_copy["wrong_tool_result"] = "backlash"
	def_copy["backlash"] = {"noise": 30.0, "kitchen_threat": 20.0}
	soft.shutter.place_monster("bell_watcher")
	soft.press_tool("dirty_rag")
	t.assert_true(not soft.jumpscared and soft.noise.level > 30.0 and soft.threat.threat >= 20.0, "Backlash result punishes without a jumpscare")
	t.assert_eq(soft.shutter.get_occupant(), "bell_watcher", "Backlash leaves the monster in place")

	# Holding your breath is never a wrong tool
	var breath := _shift()
	breath.shutter.place_monster("bell_watcher")
	t.assert_eq(breath.press_tool("stay_still"), "no_target", "Holding still does nothing against other monsters")
	t.assert_eq(breath.jumpscared, false, "Holding still is never punished")

func _test_blind_mimic(t) -> void:
	var shift := _shift()
	var log := {"warn": 0, "listen": 0}
	shift.shutter.listen_warning.connect(func(_id: String): log["warn"] += 1)
	shift.shutter.listen_started.connect(func(_id: String): log["listen"] += 1)
	shift.shutter.place_monster("blind_mimic")
	shift.set_peeking(true)
	_run(shift, 0.6)
	t.assert_eq(log["warn"], 1, "Seeing the mimic warns the player to hold still")
	shift.set_peeking(false)
	shift.scrub(100.0, 0.2)
	t.assert_eq(shift.jumpscared, false, "Moving during the warning is still allowed")
	_run(shift, float(shift.tuning["shutter"]["listen_grace_seconds"]))
	t.assert_true(log["listen"] == 1 and shift.shutter.is_listening(), "The mimic starts listening after the warning")
	_run(shift, float(ContentDB.get_shutter_threat_def("blind_mimic")["counter_duration"]) + 1.2)
	t.assert_true(not shift.jumpscared and shift.shutter.get_occupant() == "clear", "Staying dead still clears the mimic")

	var actions := {
		"scrubbing": func(s): s.scrub(80.0, 0.1),
		"panning": func(s): s.pan(1),
		"panning into the edge": func(s):
			s.view = "LEFT"
			s.pan(-1),
		"a stray click": func(s): s.notify_stray_input(),
		"peeking": func(s): s.set_peeking(true),
		"another tool": func(s): s.press_tool("service_bell"),
		"the drain": func(s): s.pull_drain(),
		"pulling the shutter": func(s): s.pull_shutter()
	}
	for label in actions:
		var moved := _shift()
		moved.shutter.place_monster("blind_mimic")
		t.assert_eq(moved.press_tool("stay_still"), "listening", "Hold Breath starts the listening check")
		_run(moved, 0.5)
		var view_before := moved.view
		actions[label].call(moved)
		t.assert_eq(moved.jumpscare_attribution, "shutter_blind_mimic", "%s breaks the silence" % label)
		if label == "panning":
			t.assert_eq(moved.view, view_before, "The view does not change on a failed stillness check")

	var noisy := _shift()
	noisy.shutter.place_monster("blind_mimic")
	noisy.press_tool("stay_still")
	_run(noisy, 0.3)
	noisy.noise.add_noise(60.0, "test")
	_run(noisy, 0.1)
	t.assert_eq(noisy.jumpscare_attribution, "shutter_blind_mimic", "Noise over the threshold fails the check")

	var fading := _shift()
	fading.noise.level = 70.0
	fading.advance(STEP)
	fading.shutter.place_monster("blind_mimic")
	fading.press_tool("stay_still")
	_run(fading, 4.5)
	t.assert_eq(fading.jumpscared, false, "Noise that was already fading is not held against a still player")

	var held := _shift()
	held.pressure.enabled = true
	held.shutter.place_monster("blind_mimic")
	held.request_view("RIGHT")
	held.set_valve_held(true)
	_run(held, float(held.tuning["shutter"]["auto_listen_seconds"]) + 2.0)
	t.assert_eq(held.jumpscare_attribution, "shutter_blind_mimic", "Leaning on the valve when it starts listening counts as moving")

	var ignored := _shift()
	ignored.shutter.place_monster("blind_mimic")
	_run(ignored, 20.0)
	t.assert_true(not ignored.jumpscared and ignored.shutter.get_occupant() != "blind_mimic", "An idle player survives an unprompted listen")

func _test_fast_lunger(t) -> void:
	var lunge := float(ContentDB.get_shutter_threat_def("fast_lunger")["lunge_seconds"])
	var shift := _shift()
	shift.shutter.place_monster("fast_lunger")
	_run(shift, lunge * 2.0)
	t.assert_eq(shift.jumpscared, false, "The lunger waits until it is seen")
	shift.set_peeking(true)
	_run(shift, 0.5)
	shift.set_peeking(false)
	t.assert_true(shift.shutter.is_revealed(), "Peeking identifies the lunger")
	_run(shift, lunge * 0.5)
	t.assert_true(shift.shutter.get_lunge_ratio() > 0.4, "The lunge builds after it is seen")
	t.assert_eq(shift.press_tool("shutter_slam"), "countered", "A slam stops the lunge in time")
	var slow := _shift()
	slow.shutter.place_monster("fast_lunger")
	slow.set_peeking(true)
	_run(slow, 0.5)
	slow.set_peeking(false)
	_run(slow, lunge + 0.2)
	t.assert_eq(slow.jumpscare_attribution, "shutter_fast_lunger", "Too slow against the lunger is fatal")

func _test_batches(t) -> void:
	var shift := _shift()
	var log := {"items": []}
	shift.batch_pulled.connect(func(items: Array): log["items"] = items)
	shift.dirty_queue.clear()
	shift.complete_dish(5)
	t.assert_eq(shift.get_dirty_count(), 0, "The queue is finite and runs dry")
	t.assert_eq(shift.pull_shutter(), "opening", "A clear shutter opens")
	t.assert_eq(shift.pull_shutter(), "busy", "It cannot be pulled twice at once")
	_run(shift, shift.shutter.get_pull_seconds() + 0.1)
	t.assert_true(log["items"].size() >= 4 and shift.get_dirty_count() == log["items"].size(), "The pull refills the dirty queue")
	t.assert_true(not shift.current_item.is_empty(), "The next dish lands in the empty sink")

	var fast := _shift(20, ["oiled_shutter"])
	t.assert_true(fast.shutter.get_pull_seconds() < shift.shutter.get_pull_seconds(), "Oiled Shutter pulls faster")
	fast.dirty_queue.clear()
	fast.pull_shutter()
	var normal := _shift()
	normal.dirty_queue.clear()
	normal.pull_shutter()
	t.assert_true(fast.noise.level < normal.noise.level, "Oiled Shutter pulls quieter")

	var full := _shift()
	for _i in range(8):
		full.dirty_queue.append({"type": "normal"})
	t.assert_eq(full.pull_shutter(), "full", "An overfull sink refuses another batch")

	# Injection rules over many rolls
	var tuning := ShiftTuning.build(20, 4, [], {})
	var roller := ShutterController.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	roller.configure(tuning["shutter"], tuning["anomaly_batches"], rng)
	var seen := {}
	var rule_ok := true
	for _i in range(200):
		var items := roller.roll_batch()
		if str(items[0]["type"]) != "normal":
			rule_ok = false
		for j in range(1, items.size()):
			if str(items[j]["type"]) == "anomaly":
				seen[items[j]["id"]] = true
				if str(items[j - 1]["type"]) == "anomaly":
					rule_ok = false
	t.assert_true(rule_ok, "Every batch opens with a normal dish and never stacks two anomalies")
	t.assert_eq(seen.size(), 5, "All five Milestone 1 anomalies can be injected")

	var none := tuning["anomaly_batches"].duplicate(true) as Dictionary
	none["chance"] = 0.0
	none["max_per_batch"] = 1
	roller.configure(tuning["shutter"], none, rng)
	var kinds: Array = []
	for _i in range(3):
		var has := false
		for item in roller.roll_batch():
			has = has or str(item["type"]) == "anomaly"
		kinds.append(has)
	t.assert_eq(kinds, [false, false, true], "An anomaly is guaranteed after two plain batches")
