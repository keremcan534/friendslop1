extends RefCounted
## Sub-controllers in isolation, driven only by advance(delta).

const STEP := 0.05

func _tuning(day: int = 20, year: int = 1, upgrades: Array = [], effects: Dictionary = {}) -> Dictionary:
	return ShiftTuning.build(day, year, upgrades, effects)

func _rng(seed_value: int = 7) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng

func _run(controller, seconds: float, args: Array = []) -> void:
	var left := seconds
	while left > 0.0001:
		controller.callv("advance", [minf(STEP, left)] + args)
		left -= STEP

func run(t) -> void:
	_test_tuning(t)
	_test_noise(t)
	_test_vent(t)
	_test_door(t)
	_test_short_circuit(t)
	_test_pressure(t)
	_test_water(t)
	_test_rack(t)

func _test_tuning(t) -> void:
	var base := _tuning(1)
	t.assert_eq(base["shutter"]["threats"].size(), 1, "Day 1 only introduces one shutter monster")
	t.assert_eq(str(base["shutter"]["threats"][0]["id"]), "bell_watcher", "Day 1 shutter monster is the bell watcher")
	t.assert_eq(bool(base["vent"]["enabled"]), true, "Vent is active from Day 1")
	t.assert_eq(bool(base["door"]["enabled"]), false, "Door monster waits until Day 2")
	t.assert_eq(bool(_tuning(2)["door"]["enabled"]), true, "Door monster arrives on Day 2")
	t.assert_eq(_tuning(7)["shutter"]["threats"].size(), 5, "All five shutter monsters are active by Day 7")
	t.assert_eq(_tuning(1, 2)["shutter"]["threats"].size(), 5, "Endless spring skips the onboarding ramp")
	t.assert_eq(ShiftTuning.get_new_threats_today(1, 2).size(), 0, "Endless years announce no new threats")
	t.assert_true("fast_lunger" in ShiftTuning.get_new_threats_today(7, 1), "Day 7 announces the fast lunger")

	var y1 := _tuning(20, 1)
	var y3 := _tuning(20, 3)
	t.assert_true(y3["pressure"]["climb_per_second"] > y1["pressure"]["climb_per_second"], "Endless compounds pressure climb")
	t.assert_true(y3["aggression_mult"] > y1["aggression_mult"], "Endless compounds monster aggression")
	t.assert_true(y3["noise"]["gain_mult"] > y1["noise"]["gain_mult"], "Endless compounds noise sensitivity")
	t.assert_true(y3["vent"]["grace_seconds"] < y1["vent"]["grace_seconds"], "Endless shortens grace windows")
	t.assert_true(y3["anomaly_batches"]["chance"] > y1["anomaly_batches"]["chance"], "Endless raises anomaly injection")
	t.assert_eq(int(y3["anomaly_batches"]["max_per_batch"]), 2, "Endless year 3 allows two anomalies in a batch")

	var autumn := _tuning(35)
	t.assert_true(autumn["vent"]["interval_min"] < y1["vent"]["interval_min"], "Autumn draft rattles the vent more often")
	t.assert_true(autumn["vent"]["grace_seconds"] < y1["vent"]["grace_seconds"], "Autumn draft shortens the vent grace window")
	t.assert_true(_tuning(5, 1, [], {"extreme_weather": "spring_flood"})["water"]["rise_per_second"] > _tuning(5)["water"]["rise_per_second"], "Spring flood backs the sink up faster")
	t.assert_true(_tuning(5, 1, [], {"haunted_today": true})["kitchen_threat"]["start_threat"] > 0.0, "Haunted day starts with kitchen threat")
	t.assert_approx(float(_tuning(5, 1, ["fast_sponge"])["scrub"]["speed_mult"]), 1.45, 0.001, "Fast sponge multiplies scrub strength")
	t.assert_eq(ContentDB.get_shift_config()["noise"]["sources"]["broom_hit"], 18.0, "Building tuning never mutates the shared config")

func _test_noise(t) -> void:
	var noise := NoiseController.new()
	noise.configure(_tuning()["noise"])
	t.assert_approx(noise.get_aggression(), 1.0, 0.001, "Silent kitchen has neutral aggression")
	var broom := noise.emit_noise("broom_hit")
	t.assert_approx(noise.level, broom, 0.001, "Broom hit spikes the meter by its configured amount")
	noise.emit_noise("harmonica", 1.6)
	var before_slam := noise.level
	var slam := noise.emit_noise("shutter_slam")
	t.assert_true(noise.level > before_slam and slam > broom, "Shutter slam is louder than a broom hit")
	t.assert_true(noise.get_aggression() > 1.0, "Noise raises aggression")
	var peak := noise.level
	_run(noise, 2.0)
	t.assert_approx(noise.level, peak - 2.0 * float(_tuning()["noise"]["decay_per_second"]), 0.01, "Noise decays at the configured rate")
	_run(noise, 60.0)
	t.assert_eq(noise.level, 0.0, "Noise decays to zero and stops there")
	for _i in range(10):
		noise.emit_noise("shutter_slam")
	t.assert_eq(noise.level, 100.0, "Noise is capped at 100")

	var quiet := NoiseController.new()
	quiet.configure(_tuning(20, 1, ["wrapped_broom", "oiled_shutter"])["noise"])
	t.assert_true(quiet.emit_noise("broom_hit") < broom * 0.5, "Wrapped broom cuts broom noise")
	noise.level = 0.0
	t.assert_true(quiet.emit_noise("shutter_pull") < noise.emit_noise("shutter_pull"), "Oiled shutter cuts pull noise")
	var plain := noise.emit_noise("service_bell")
	noise.apply_quiet_buff(5.0, 0.6)
	t.assert_approx(noise.emit_noise("service_bell"), plain * 0.6, 0.01, "Friendly chat buff softens new noise")

func _test_vent(t) -> void:
	var cfg: Dictionary = _tuning()["vent"]
	var vent := VentDefenseController.new()
	vent.configure(cfg, _rng())
	var log := {"cue": 0, "repelled": 0, "noise": 0, "scare": ""}
	vent.cue_started.connect(func(): log["cue"] += 1)
	vent.repelled.connect(func(): log["repelled"] += 1)
	vent.noise_requested.connect(func(_s: String): log["noise"] += 1)
	vent.jumpscare_triggered.connect(func(a: String): log["scare"] = a)

	_run(vent, float(cfg["first_delay_max"]) + 0.1)
	t.assert_eq(log["cue"], 1, "Vent cue spawns within its first delay window")
	t.assert_true(vent.is_active() and vent.hits_left >= 1 and vent.hits_left <= 3, "Vent needs one to three broom hits")
	var needed := vent.hits_left
	t.assert_eq(vent.strike(), true, "First swing lands")
	t.assert_eq(vent.strike(), false, "Broom has to recover between swings")
	for _i in range(needed - 1):
		_run(vent, float(cfg["swing_cooldown"]) + STEP)
		vent.strike()
	t.assert_eq(log["repelled"], 1, "Enough broom hits repel the vent monster")
	t.assert_eq(log["noise"], needed, "Every swing asks for broom noise")
	t.assert_true(vent.get_spawn_left() >= float(cfg["interval_min"]), "Repelling resets the vent cooldown")

	vent.push_closer()
	t.assert_true(vent.get_spawn_left() < float(cfg["interval_max"]) - float(cfg["slam_push_seconds"]) + 0.01, "A loud slam pushes the vent monster closer")
	vent.start_cue()
	_run(vent, 30.0, [0.0])
	t.assert_eq(log["scare"], "", "A frozen vent never times out")
	_run(vent, float(cfg["grace_seconds"]) + 0.1)
	t.assert_eq(log["scare"], "vent_monster", "Ignoring the vent triggers vent_monster")
	t.assert_eq(vent.strike(), false, "No broom swing after the jumpscare")

	var calm := VentDefenseController.new()
	calm.configure(cfg, _rng())
	var loud := VentDefenseController.new()
	loud.configure(cfg, _rng())
	_run(calm, 5.0, [1.0])
	_run(loud, 5.0, [1.9])
	t.assert_true(loud.get_spawn_left() < calm.get_spawn_left(), "Noise brings the vent monster sooner")

func _make_door(day: int = 20, upgrades: Array = []) -> DoorDefenseController:
	var door := DoorDefenseController.new()
	door.configure(_tuning(day, 1, upgrades)["door"], _rng())
	return door

func _test_door(t) -> void:
	var cfg: Dictionary = _tuning()["door"]
	var log := {"cue": 0, "leaving": 0, "gone": 0, "scare": ""}
	var door := _make_door()
	door.cue_started.connect(func(): log["cue"] += 1)
	door.departure_started.connect(func(): log["leaving"] += 1)
	door.departed.connect(func(): log["gone"] += 1)
	door.jumpscare_triggered.connect(func(a: String): log["scare"] = a)
	_run(door, float(cfg["first_delay_max"]) + 0.1)
	t.assert_eq(log["cue"], 1, "Breathing starts within the first delay window")
	door.set_light(false)
	t.assert_eq(door.state, DoorDefenseController.State.HOLDING, "Switching the light off starts the hold")
	_run(door, door.get_hold_total() + STEP)
	t.assert_eq(log["leaving"], 1, "Full hold plays the departure cue")
	t.assert_eq(log["gone"], 0, "Departure cue is not finished yet")
	_run(door, float(cfg["departure_seconds"]) + STEP)
	t.assert_eq(log["gone"], 1, "Monster is gone after the departure cue")
	door.set_light(true)
	t.assert_eq(log["scare"], "", "Light is safe again after the departure cue")

	# Leaving the light on
	var lit := _make_door()
	var lit_log := {"scare": ""}
	lit.jumpscare_triggered.connect(func(a: String): lit_log["scare"] = a)
	lit.start_cue()
	_run(lit, float(cfg["grace_seconds"]) + 0.1)
	t.assert_eq(lit_log["scare"], "door_monster", "Leaving the light on past grace triggers door_monster")

	# Switching it back on too early, both during the hold and during the departure cue
	for wait_ratio in [0.5, 1.05]:
		var early := _make_door()
		var early_log := {"scare": ""}
		early.jumpscare_triggered.connect(func(a: String): early_log["scare"] = a)
		early.start_cue()
		early.set_light(false)
		_run(early, early.get_hold_total() * wait_ratio)
		t.assert_eq(early_log["scare"], "", "Waiting in the dark is safe")
		early.set_light(true)
		t.assert_eq(early_log["scare"], "door_monster", "Light back on before the departure cue ends triggers door_monster")

	# Winter: the heater goes out with the light
	var winter := _make_door(50)
	t.assert_true(winter.get_hold_total() > _make_door().get_hold_total() * 1.5, "Winter heater cut makes the monster linger")
	winter.start_cue()
	winter.set_light(false)
	_run(winter, float(cfg["hold_seconds"]) + STEP)
	t.assert_eq(winter.state, DoorDefenseController.State.HOLDING, "Winter monster is still there after a normal hold")
	_run(winter, winter.get_hold_total() + float(cfg["departure_seconds"]))
	t.assert_eq(winter.state, DoorDefenseController.State.IDLE, "Winter monster leaves after the longer hold")

func _test_short_circuit(t) -> void:
	var door := _make_door()
	var log := {"scare": "", "restored": 0}
	door.jumpscare_triggered.connect(func(a: String): log["scare"] = a)
	door.power_restored.connect(func(): log["restored"] += 1)
	door.start_cue()
	door.short_light(4.0)
	t.assert_true(not door.is_light_on() and door.switch_on and door.is_shorted(), "A short darkens the room without moving the switch")
	t.assert_eq(door.state, DoorDefenseController.State.HOLDING, "A forced blackout also hides the player")
	_run(door, 4.1)
	t.assert_eq(log["restored"], 1, "Power returns when the short times out")
	t.assert_eq(log["scare"], "", "Returning power never kills the player by itself")
	t.assert_eq(door.state, DoorDefenseController.State.BREATHING, "The monster is back to waiting on the light")
	t.assert_true(door.get_grace_left() >= float(_tuning()["door"]["short_recovery_grace_seconds"]) - 0.2, "Player gets a fresh response window after the short")
	door.set_light(false)
	_run(door, door.get_hold_total() + 2.0)
	t.assert_eq(log["scare"], "", "The threat stays beatable after a short")

	var idle := _make_door()
	idle.short_light(8.0)
	idle.toggle_light()
	idle.toggle_light()
	t.assert_true(not idle.is_light_on(), "The switch does nothing while shorted")
	idle.clear_short()
	t.assert_true(idle.is_light_on(), "Clearing the short brings the lamp back")

func _test_pressure(t) -> void:
	var cfg: Dictionary = _tuning(5)["pressure"]
	var valve := PressureValveController.new()
	valve.configure(cfg)
	var log := {"steam": 0.0, "warn": [], "scare": ""}
	valve.steam_released.connect(func(a: float): log["steam"] += a)
	valve.warning_raised.connect(func(l: int): log["warn"].append(l))
	valve.jumpscare_triggered.connect(func(a: String): log["scare"] = a)
	var start := valve.pressure
	_run(valve, 10.0)
	t.assert_approx(valve.pressure, start + 10.0 * float(cfg["climb_per_second"]), 0.05, "Pressure climbs continuously")
	valve.pressure = 90.0
	_run(valve, STEP)
	t.assert_eq(log["warn"], [2], "Jumping past 85 raises the critical warning")
	valve.set_venting(true)
	_run(valve, 1.0)
	valve.set_venting(false)
	t.assert_true(valve.pressure < 62.0 and log["steam"] > 0.2, "Holding the valve lowers pressure and releases steam")
	valve.pressure = 60.0
	_run(valve, 6.0)
	t.assert_true(1 in log["warn"], "Crossing 65 raises the first warning")
	_run(valve, 60.0, [1.0, 90.0])
	t.assert_true(valve.pressure <= 90.01 and log["scare"] == "", "A protected encounter holds pressure at its ceiling")
	_run(valve, 12.0)
	t.assert_eq(log["scare"], "heat_valve", "100% pressure triggers heat_valve")

	var spring := float(_tuning(5)["pressure"]["climb_per_second"])
	t.assert_true(float(_tuning(20)["pressure"]["climb_per_second"]) > spring, "Summer pressure climbs faster")
	t.assert_true(float(_tuning(5, 2)["pressure"]["climb_per_second"]) > spring, "Endless pressure climbs faster")
	t.assert_true(float(_tuning(5, 1, ["brass_pressure_valve"])["pressure"]["climb_per_second"]) < spring, "Brass pressure valve slows the climb")
	t.assert_true(float(_tuning(5, 1, ["brass_pressure_valve"])["pressure"]["release_per_second"]) > float(cfg["release_per_second"]), "Brass pressure valve vents faster")

func _test_water(t) -> void:
	var cfg: Dictionary = _tuning()["water"]
	var water := SinkWaterController.new()
	water.configure(cfg)
	var log := {"warn": 0, "leak": 0, "clear": 0, "short": 0.0}
	water.warning_raised.connect(func(): log["warn"] += 1)
	water.leak_started.connect(func(): log["leak"] += 1)
	water.leak_cleared.connect(func(): log["clear"] += 1)
	water.short_requested.connect(func(s: float): log["short"] = s)
	_run(water, 10.0, [5, 99.0])
	var neglected := water.level
	t.assert_true(neglected > 10.0, "A neglected pile backs the water up")
	_run(water, 2.0, [5, 0.0])
	t.assert_true(water.level < neglected, "Scrubbing keeps the water moving")
	_run(water, 60.0, [5, 99.0])
	t.assert_true(log["warn"] == 1 and log["leak"] == 1, "High water warns once and then leaks")
	t.assert_true(log["short"] > 0.0, "An ignored leak asks to short the light")
	t.assert_true(water.puddle > 0.5, "The puddle spreads while leaking")
	t.assert_eq(water.pull_drain(), true, "Drain plug can be pulled")
	t.assert_eq(water.pull_drain(), false, "Drain plug is busy while draining")
	_run(water, 6.0, [0, 0.0])
	water.pull_drain()
	_run(water, 2.0, [0, 0.0])
	t.assert_true(log["clear"] == 1 and not water.leaking, "Draining clears the leak")

	var waited := SinkWaterController.new()
	waited.configure(cfg)
	waited.level = 95.0
	_run(waited, 4.0, [5, 99.0])
	waited.on_power_restored()
	t.assert_true(not waited.leaking and waited.level <= float(cfg["post_short_level"]), "Waiting out the short also ends the leak")

func _test_rack(t) -> void:
	var cfg: Dictionary = _tuning()["rack"]
	var rack := CleanRackBank.new()
	rack.configure(cfg)
	t.assert_eq(rack.add_plate(6), 6, "Default mode pays the full wage at the sink")
	for _i in range(5):
		rack.add_plate(6)
	t.assert_eq(rack.plates.size(), 6, "Washed plates wait on the rack")
	var payout := rack.bank_bundle()
	t.assert_eq(payout, roundi(30.0 * 0.35) + int(cfg["full_bundle_bonus"]), "A full bundle pays its share plus the bundle bonus")
	t.assert_eq(rack.plates.size(), 1, "One click stacks one bundle")
	t.assert_eq(rack.settle_unbanked(), 0, "Default mode forfeits the bonus on unstacked plates")
	t.assert_eq(rack.bank_bundle(), 0, "An empty rack pays nothing")

	for mode in ["split", "full_wage"]:
		var alt := cfg.duplicate(true)
		alt["rack_banking_mode"] = mode
		var other := CleanRackBank.new()
		other.configure(alt)
		var safe := other.add_plate(10)
		t.assert_eq(safe, roundi(10.0 * float(alt["modes"][mode]["wage_share_on_wash"])), "Mode %s pays its safe share" % mode)
		t.assert_eq(other.settle_unbanked(), roundi(10.0 * float(alt["modes"][mode]["unbanked_share"])), "Mode %s pays its unbanked share" % mode)
