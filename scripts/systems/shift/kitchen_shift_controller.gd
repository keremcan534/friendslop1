class_name KitchenShiftController
extends RefCounted
## Runs one kitchen shift without any nodes. Owns the clock, active view, dirty queue, rack and
## jumpscare state, routes advance(delta) to every sub-controller, and gates all player actions.
##
## Sub-controller signals are connected to methods, never lambdas: a lambda would hold this
## RefCounted object alive and leak the whole shift.

signal view_changed(view: String)
signal sink_item_changed(item: Dictionary)
signal batch_pulled(items: Array)
signal plate_banked(count: int, payout: int)
signal cue(cue_id: String, monster_id: String)
signal light_changed(is_on: bool)
signal jumpscare_triggered(attribution: String)
signal time_expired()

var noise := NoiseController.new()
var vent := VentDefenseController.new()
var door := DoorDefenseController.new()
var pressure := PressureValveController.new()
var shutter := ShutterController.new()
var water := SinkWaterController.new()
var rack := CleanRackBank.new()
## Milestone 1 background threat, still the source of "kitchen_shadow".
var threat := ThreatController.new()
var rng := RandomNumberGenerator.new()

var tuning: Dictionary = {}
var running: bool = false
var time_remaining: float = 0.0
var view: String = "CENTER"
var jumpscared: bool = false
var jumpscare_attribution: String = ""

var dirty_queue: Array = []
## {} when the sink is empty, otherwise {"type": "normal"} or {"type": "anomaly", "id", "archetype"}.
var current_item: Dictionary = {}
var last_item_was_anomaly: bool = false

var dishes_washed: int = 0
var anomalies_resolved: int = 0
var dish_earnings: int = 0
var anomaly_tips: int = 0
var rack_bonus: int = 0

var _views: Array = []
var _scrub_age: float = 0.0
var _silence_mult: float = 1.0
var _expired: bool = false

func _init() -> void:
	vent.cue_started.connect(_on_vent_cue_started)
	vent.cue_pulsed.connect(_emit_cue.bind("vent_scratch"))
	vent.repelled.connect(_emit_cue.bind("vent_repelled"))
	vent.noise_requested.connect(_on_plain_noise)
	vent.jumpscare_triggered.connect(trigger_jumpscare)

	door.cue_started.connect(_on_door_cue_started)
	door.cue_pulsed.connect(_on_door_pulsed)
	door.departure_started.connect(_emit_cue.bind("door_leaving"))
	door.departed.connect(_emit_cue.bind("door_departed"))
	door.light_changed.connect(_on_light_changed)
	door.light_shorted.connect(_on_light_shorted)
	door.power_restored.connect(_on_power_restored)
	door.jumpscare_triggered.connect(trigger_jumpscare)

	pressure.steam_released.connect(shutter.add_fog)
	pressure.warning_raised.connect(_on_pressure_warning)
	pressure.cue_pulsed.connect(_on_pressure_warning)
	pressure.jumpscare_triggered.connect(trigger_jumpscare)

	shutter.monster_arrived.connect(_on_monster_arrived)
	shutter.monster_pulsed.connect(_on_monster_cue.bind("shutter_rattle"))
	shutter.monster_revealed.connect(_on_monster_cue.bind("shutter_tell"))
	shutter.monster_departing.connect(_on_monster_cue.bind("shutter_leaving"))
	shutter.listen_warning.connect(_on_monster_cue.bind("mimic_listening"))
	shutter.listen_started.connect(_on_listen_started)
	shutter.wrong_tool_backlash.connect(_on_backlash)
	shutter.tool_used.connect(_on_tool_used)
	shutter.batch_ready.connect(_on_batch_ready)
	shutter.stare_warning.connect(_emit_cue.bind("stare_warning"))
	shutter.noise_requested.connect(_on_shutter_noise)
	shutter.jumpscare_triggered.connect(trigger_jumpscare)

	water.warning_raised.connect(_emit_cue.bind("water_warning"))
	water.leak_started.connect(_emit_cue.bind("floor_leak"))
	water.leak_cleared.connect(_on_leak_cleared)
	water.short_requested.connect(door.short_light)

	rack.banked.connect(_on_rack_banked)
	threat.jumpscare_triggered.connect(trigger_jumpscare.bind("kitchen_shadow"))

## Resets everything for a new shift. Pass a seed for a repeatable one. Call begin() to start time.
func setup(new_tuning: Dictionary, rng_seed: int = -1) -> void:
	tuning = new_tuning
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	noise.configure(tuning["noise"])
	vent.configure(tuning["vent"], rng)
	door.configure(tuning["door"], rng)
	pressure.configure(tuning["pressure"])
	shutter.configure(tuning["shutter"], tuning["anomaly_batches"], rng)
	water.configure(tuning["water"])
	rack.configure(tuning["rack"])
	threat.reset()
	threat.rate_multiplier = float(tuning["kitchen_threat"]["rate_mult"]) * float(tuning["kitchen_threat"]["rate_scale"])
	threat.add_threat(float(tuning["kitchen_threat"]["start_threat"]))

	_views = tuning["shift"]["views"]
	view = str(tuning["shift"]["default_view"])
	time_remaining = float(tuning["shift"]["duration_seconds"])
	running = false
	jumpscared = false
	jumpscare_attribution = ""
	last_item_was_anomaly = false
	dishes_washed = 0
	anomalies_resolved = 0
	dish_earnings = 0
	anomaly_tips = 0
	rack_bonus = 0
	_scrub_age = 0.0
	_silence_mult = 1.0
	_expired = false
	current_item = {}
	dirty_queue = []
	for _i in range(int(tuning["anomaly_batches"]["starting_dishes"])):
		dirty_queue.append({"type": "normal"})

func begin() -> void:
	if running or jumpscared:
		return
	running = true
	_take_next_item()

func stop() -> void:
	running = false
	pressure.set_venting(false)
	shutter.set_peeking(false)
	shutter.release_tool()

func advance(delta: float) -> void:
	if not running or jumpscared:
		return
	time_remaining = maxf(0.0, time_remaining - delta)
	_scrub_age += delta
	noise.advance(delta)

	var safety: Dictionary = tuning["anomaly_safety"]
	var protected := is_protected_encounter()
	var holding_still := shutter.is_listening() and bool(safety["stillness_freezes_other_threats"])
	var aggression := 0.0
	if not protected and not holding_still:
		aggression = noise.get_aggression() * float(tuning["aggression_mult"]) * _silence_mult

	vent.advance(delta, aggression)
	if not jumpscared:
		door.advance(delta, aggression)
	if not jumpscared:
		pressure.advance(delta, 0.0 if holding_still else 1.0, float(safety["pressure_ceiling"]) if protected else PressureValveController.MAX_PRESSURE)
	if not jumpscared:
		shutter.advance(delta, 0.0 if protected else noise.get_aggression() * float(tuning["aggression_mult"]), noise.level)
	if not jumpscared:
		water.advance(delta, get_dirty_count(), _scrub_age, 0.0 if protected or holding_still else 1.0)
	if not jumpscared and not holding_still:
		threat.active_archetype = str(current_item.get("archetype", ""))
		threat.tick(delta, get_dirty_count(), int(tuning["kitchen_threat"]["pile_threshold"]))
	if jumpscared or _expired:
		return
	if time_remaining <= 0.0 and not is_anomaly_active():
		_expired = true
		running = false
		time_expired.emit()

# --- State queries ---------------------------------------------------------------------------

func get_dirty_count() -> int:
	return dirty_queue.size() + (0 if current_item.is_empty() else 1)

func is_anomaly_active() -> bool:
	return str(current_item.get("type", "")) == "anomaly"

## Combat and genie need full attention, so the background may not finish the player off meanwhile.
func is_protected_encounter() -> bool:
	return str(current_item.get("archetype", "")) in tuning["anomaly_safety"]["protected_archetypes"]

func is_light_on() -> bool:
	return door.is_light_on()

func get_scrub_multiplier() -> float:
	return float(tuning["scrub"]["speed_mult"]) * (1.0 if is_light_on() else float(tuning["scrub"]["dark_multiplier"]))

func get_total_earned() -> int:
	return dish_earnings + anomaly_tips + rack_bonus

# --- Player actions --------------------------------------------------------------------------
# Every action goes through _act(): it rejects input outside a live shift and tells a listening
# blind mimic that the player moved.

func request_view(next: String) -> bool:
	if next == view or not (next in _views) or not _act():
		return false
	_release_held_controls()
	view = next
	view_changed.emit(view)
	return true

func pan(direction: int) -> bool:
	var index := _views.find(view) + direction
	if index < 0 or index >= _views.size():
		notify_stray_input()
		return false
	return request_view(str(_views[index]))

## A click or key press that hits nothing. Harmless unless something is listening.
func notify_stray_input() -> void:
	_act()

## Reports sponge movement over the dish. Fast strokes are louder than gentle ones.
func scrub(distance_px: float, seconds: float) -> bool:
	if view != "CENTER" or current_item.is_empty() or distance_px <= 0.0 or not _act():
		return false
	var cfg: Dictionary = tuning["scrub"]
	var speed := distance_px / maxf(seconds, 0.001)
	var hurry := clampf(inverse_lerp(float(cfg["gentle_speed"]), float(cfg["aggressive_speed"]), speed), 0.0, 1.0)
	noise.emit_noise("scrub_100px", distance_px / 100.0 * lerpf(float(cfg["gentle_noise_factor"]), float(cfg["aggressive_noise_factor"]), hurry))
	_scrub_age = 0.0
	return true

func toggle_light() -> bool:
	if view != "LEFT" or not _act():
		return false
	door.toggle_light()
	return true

func swing_broom() -> bool:
	if view != "RIGHT" or not _act():
		return false
	return vent.strike()

func set_valve_held(held: bool) -> bool:
	if not held:
		pressure.set_venting(false)
		return true
	if view != "RIGHT" or not _act():
		return false
	pressure.set_venting(true)
	return true

func bank_rack() -> int:
	if view != "RIGHT" or not _act():
		return 0
	return rack.bank_bundle()

func set_peeking(held: bool) -> bool:
	if not held:
		shutter.set_peeking(false)
		return true
	if view != "CENTER" or not _act():
		return false
	shutter.set_peeking(true)
	return true

func wipe_glass() -> bool:
	if view != "CENTER" or not _act():
		return false
	return shutter.wipe_glass()

## "opening", "busy", "full", "blocked" or "jumpscare".
func pull_shutter() -> String:
	if view != "CENTER" or not _act():
		return "blocked"
	if get_dirty_count() + int(tuning["anomaly_batches"]["size_max"]) > int(tuning["shift"]["max_dirty_dishes"]):
		return "full"
	return shutter.pull()

func press_tool(tool_id: String) -> String:
	if view != "CENTER" or not _act():
		return "blocked"
	return shutter.press_tool(tool_id)

func release_tool() -> void:
	shutter.release_tool()

func pull_drain() -> bool:
	if view != "CENTER" or not _act():
		return false
	if not water.pull_drain():
		return false
	noise.emit_noise("drain_pull")
	return true

# --- Dishes and anomalies --------------------------------------------------------------------

func complete_dish(wage: int) -> void:
	if jumpscared:
		return
	dishes_washed += 1
	last_item_was_anomaly = false
	dish_earnings += rack.add_plate(wage)
	if rack.has_full_bundle():
		_emit_cue("rack_ready")
	_finish_item()

func resolve_anomaly(result: Dictionary) -> void:
	if jumpscared:
		return
	if bool(result.get("trigger_jumpscare", false)):
		var source := str(result.get("anomaly_id", ""))
		trigger_jumpscare(source if source != "" else "kitchen_shadow")
		return
	add_anomaly_threat(float(result.get("threat_delta", 0.0)))
	if jumpscared:
		return
	last_item_was_anomaly = true
	if bool(result.get("success", false)):
		anomalies_resolved += 1
		anomaly_tips += int(result.get("reward", 0))
	apply_special_effect(result.get("special_effect", {}))
	var breathing_room := float(tuning["anomaly_safety"]["min_response_seconds"])
	vent.ensure_response_time(breathing_room)
	door.ensure_response_time(breathing_room)
	shutter.ensure_response_time(breathing_room)
	_finish_item()

## Anomaly mistakes feed the kitchen shadow and are loud; kind words calm both.
func add_anomaly_threat(delta: float) -> void:
	threat.add_threat(delta)
	noise.add_noise(delta * float(tuning["anomaly_effects"]["noise_per_threat_point"]), "anomaly")

func apply_special_effect(effect: Dictionary) -> void:
	var cfg: Dictionary = tuning["anomaly_effects"]
	if effect.has("bonus_cash"):
		anomaly_tips += int(effect["bonus_cash"])
	if bool(effect.get("freeze_threat", false)):
		threat.frozen_for_shift = true
		_silence_mult = float(cfg["silence_aggression_mult"])
		if bool(cfg["silence_clears_shutter"]):
			shutter.silence_for_shift()
	if effect.has("threat_slow_seconds"):
		var seconds := float(effect["threat_slow_seconds"])
		threat.apply_slow_buff(seconds)
		noise.apply_quiet_buff(seconds, float(cfg["slow_buff_noise_gain_mult"]))

func trigger_jumpscare(attribution: String) -> void:
	if jumpscared:
		return
	jumpscared = true
	jumpscare_attribution = attribution
	stop()
	current_item = {}
	dirty_queue.clear()
	jumpscare_triggered.emit(attribution)

## Closes the books. A jumpscare forfeits every plate still on the rack.
func settle_rack() -> void:
	if jumpscared:
		rack.plates.clear()
	else:
		rack_bonus += rack.settle_unbanked()

# --- Internals -------------------------------------------------------------------------------

func _act() -> bool:
	if not running or jumpscared:
		return false
	shutter.register_player_action()
	return not jumpscared

func _release_held_controls() -> void:
	pressure.set_venting(false)
	shutter.set_peeking(false)
	shutter.release_tool()

func _finish_item() -> void:
	current_item = {}
	_take_next_item()

func _take_next_item() -> void:
	if not running or jumpscared or not current_item.is_empty():
		return
	if not dirty_queue.is_empty():
		current_item = dirty_queue.pop_front()
		_scrub_age = 0.0
		if is_anomaly_active():
			current_item["archetype"] = str(ContentDB.get_anomaly_def(str(current_item["id"])).get("archetype", ""))
	else:
		_emit_cue("sink_empty")
	sink_item_changed.emit(current_item)

func _on_batch_ready(items: Array) -> void:
	dirty_queue.append_array(items)
	batch_pulled.emit(items)
	_take_next_item()

func _emit_cue(cue_id: String) -> void:
	cue.emit(cue_id, "")

func _on_monster_cue(monster_id: String, cue_id: String) -> void:
	cue.emit(cue_id, monster_id)

func _on_monster_arrived(monster_id: String) -> void:
	_space_out_cues()
	cue.emit("shutter_arrival", monster_id)

func _on_listen_started(_monster_id: String) -> void:
	# Still leaning on the valve counts as moving.
	if pressure.venting:
		shutter.register_player_action()

func _on_vent_cue_started() -> void:
	_space_out_cues()
	_emit_cue("vent_scratch")

func _on_door_cue_started() -> void:
	_space_out_cues()
	_emit_cue("door_breathing")

func _on_door_pulsed() -> void:
	_emit_cue("door_breathing")

## Two alarms never start in the same breath, so there is always time to answer the first.
func _space_out_cues() -> void:
	var gap := float(tuning["shift"]["cue_spacing_seconds"])
	vent.delay_spawn(gap)
	door.delay_spawn(gap)
	shutter.delay_arrival(gap)

func _on_plain_noise(source_id: String) -> void:
	noise.emit_noise(source_id)

func _on_shutter_noise(source_id: String, amount: float, scale: float) -> void:
	if amount < 0.0:
		noise.emit_noise(source_id, scale)
	elif amount > 0.0:
		noise.add_noise(amount * scale, source_id)

func _on_tool_used(tool_id: String, _countered: bool) -> void:
	if bool(tuning["shutter"]["tools"][tool_id]["scares_kitchen_shadow"]):
		threat.activate_countermeasure()
	if tool_id == "dirty_rag":
		water.use_water(float(tuning["water"]["rag_water_cost"]))
	elif tool_id == ShutterController.TOOL_SLAM:
		vent.push_closer()
		door.push_closer()

func _on_backlash(_monster_id: String, backlash: Dictionary) -> void:
	noise.add_noise(float(backlash.get("noise", 0.0)), "backlash")
	threat.add_threat(float(backlash.get("kitchen_threat", 0.0)))

func _on_light_changed(is_on: bool) -> void:
	shutter.set_room_lit(is_on)
	if not is_on and not door.is_shorted():
		_emit_cue("heater_cut" if float(tuning["door"]["heater_cut_linger_multiplier"]) > 1.0 else "light_off")
	light_changed.emit(is_on)

func _on_light_shorted(_seconds: float) -> void:
	_emit_cue("light_shorted")

func _on_power_restored() -> void:
	water.on_power_restored()
	_emit_cue("power_restored")

func _on_leak_cleared() -> void:
	door.clear_short()

func _on_pressure_warning(level: int) -> void:
	_emit_cue("pressure_critical" if level >= 2 else "pressure_warning")

func _on_rack_banked(count: int, payout: int) -> void:
	rack_bonus += payout
	plate_banked.emit(count, payout)
