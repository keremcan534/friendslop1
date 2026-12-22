class_name ShutterController
extends RefCounted
## Centre wall: service shutter, peephole, glass fog, and the monsters that lurk behind the slats.
## Monsters are pure data (data/shutter_threats/*.json); this class only knows their fields.

signal monster_arrived(monster_id: String)
signal monster_pulsed(monster_id: String)
signal monster_revealed(monster_id: String)
signal monster_departing(monster_id: String)
signal monster_cleared(monster_id: String)
signal listen_warning(monster_id: String)
signal listen_started(monster_id: String)
signal wrong_tool_backlash(monster_id: String, backlash: Dictionary)
signal tool_used(tool_id: String, countered: bool)
signal shutter_state_changed(state: ShutterState)
signal batch_ready(items: Array)
signal stare_warning()
## amount < 0 means "use the source's own configured noise, times scale".
signal noise_requested(source_id: String, amount: float, scale: float)
signal jumpscare_triggered(attribution: String)

enum ShutterState { CLOSED, OPENING, OPEN, SLAMMING }
enum PeepholeState { IDLE, PEEKING }
enum ListenState { NONE, WARNING, LISTENING }

const CLEAR := "clear"
const TOOL_STAY_STILL := "stay_still"
const TOOL_SLAM := "shutter_slam"

var shutter_state: ShutterState = ShutterState.CLOSED
var peephole_state: PeepholeState = PeepholeState.IDLE
var listen_state: ListenState = ListenState.NONE
var fog: float = 0.0
var stare_time: float = 0.0
## Set by the genie's silence wish: nothing comes to the shutter for the rest of the shift.
var silenced: bool = false

var _cfg: Dictionary = {}
var _tools: Dictionary = {}
var _batch: Dictionary = {}
var _threats: Dictionary = {}
var _rng: RandomNumberGenerator

var _occupant: String = ""
var _occupant_age: float = 0.0
var _departing_left: float = 0.0
var _arrival_left: float = 0.0
var _pulse_left: float = 0.0
var _peek_age: float = 0.0
var _revealed: bool = false
var _lunge_left: float = -1.0
var _listen_left: float = 0.0
var _listen_noise_limit: float = 0.0
var _phase_left: float = 0.0
var _wipe_left: float = 0.0
var _tool_cooldown: float = 0.0
var _held_tool: String = ""
var _held_time: float = 0.0
var _room_lit: bool = true
var _last_noise: float = 0.0
var _stare_warned: bool = false
var _fired: bool = false

var _batches_without_anomaly: int = 0
var _anomaly_bag: Array[String] = []

func configure(cfg: Dictionary, batch_cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	_cfg = cfg
	_tools = cfg["tools"]
	_batch = batch_cfg
	_rng = rng
	_threats = {}
	for def in cfg["threats"]:
		_threats[str(def["id"])] = def
	shutter_state = ShutterState.CLOSED
	peephole_state = PeepholeState.IDLE
	fog = 0.0
	stare_time = 0.0
	silenced = false
	_tool_cooldown = 0.0
	_wipe_left = 0.0
	_held_tool = ""
	_room_lit = true
	_last_noise = 0.0
	_stare_warned = false
	_fired = false
	_batches_without_anomaly = 0
	_anomaly_bag.clear()
	_clear_occupant()
	_arrival_left = _rng.randf_range(float(cfg["first_arrival_min"]), float(cfg["first_arrival_max"]))

## aggression 0 freezes monsters. noise_level feeds the blind mimic's silence check.
func advance(delta: float, aggression: float = 1.0, noise_level: float = 0.0) -> void:
	if _fired:
		return
	_last_noise = noise_level
	_tool_cooldown = maxf(0.0, _tool_cooldown - delta)
	_advance_fog(delta)
	_advance_stare(delta)
	if _fired:
		return
	_advance_held_tool(delta)
	if _fired:
		return
	_advance_shutter(delta)
	_advance_occupant(delta, aggression, noise_level)

# --- Occupancy -----------------------------------------------------------------------------

func get_occupant() -> String:
	return _occupant if _occupant != "" else CLEAR

func is_occupied() -> bool:
	return _occupant != ""

func is_departing() -> bool:
	return _occupant != "" and _departing_left > 0.0

func is_revealed() -> bool:
	return _revealed

func get_threat_def(monster_id: String) -> Dictionary:
	return _threats.get(monster_id, {})

func get_known_threat_ids() -> Array:
	return _threats.keys()

func place_monster(monster_id: String) -> bool:
	if _fired or silenced or not _threats.has(monster_id):
		return false
	_clear_occupant()
	_occupant = monster_id
	_pulse_left = float(_cfg["cue_repeat_seconds"])
	monster_arrived.emit(monster_id)
	return true

func delay_arrival(min_seconds: float) -> void:
	if _occupant == "":
		_arrival_left = maxf(_arrival_left, min_seconds)

func ensure_response_time(min_seconds: float) -> void:
	if _lunge_left >= 0.0:
		_lunge_left = maxf(_lunge_left, min_seconds)

func silence_for_shift() -> void:
	silenced = true
	_clear_occupant()

# --- Peephole ------------------------------------------------------------------------------

func set_peeking(active: bool) -> void:
	if _fired:
		return
	peephole_state = PeepholeState.PEEKING if active else PeepholeState.IDLE
	if not active:
		_peek_age = 0.0

func is_peeking() -> bool:
	return peephole_state == PeepholeState.PEEKING

func get_stare_limit() -> float:
	return float(_cfg["stare_limit_seconds"])

func get_stare_ratio() -> float:
	return clampf(stare_time / get_stare_limit(), 0.0, 1.0)

## 0–1: how close the lunging monster is to breaking through.
func get_lunge_ratio() -> float:
	if _lunge_left < 0.0:
		return 0.0
	return clampf(1.0 - _lunge_left / float(get_threat_def(_occupant)["lunge_seconds"]), 0.0, 1.0)

func add_fog(amount: float) -> void:
	fog = clampf(fog + amount * float(_cfg["fog_gain_mult"]), 0.0, 1.0)

func wipe_glass() -> bool:
	if _fired or _wipe_left > 0.0:
		return false
	_wipe_left = float(_cfg["fog_wipe_seconds"])
	return true

func is_wiping() -> bool:
	return _wipe_left > 0.0

## With the lamp out there is nothing to see through the glass, so monsters stay unidentified.
func set_room_lit(lit: bool) -> void:
	_room_lit = lit

# --- Shutter -------------------------------------------------------------------------------

## Tries to open the shutter: "opening", "busy", or "jumpscare" when something is waiting.
func pull() -> String:
	if _fired or shutter_state != ShutterState.CLOSED:
		return "busy"
	if _occupant != "":
		_fire(str(get_threat_def(_occupant)["jumpscare_attribution"]))
		return "jumpscare"
	_set_shutter(ShutterState.OPENING, float(_cfg["pull_seconds"]))
	noise_requested.emit("shutter_pull", -1.0, 1.0)
	return "opening"

func get_pull_seconds() -> float:
	return float(_cfg["pull_seconds"])

## 0 closed, 1 fully open. For drawing the slats.
func get_open_ratio() -> float:
	match shutter_state:
		ShutterState.OPENING:
			return clampf(1.0 - _phase_left / float(_cfg["pull_seconds"]), 0.0, 1.0)
		ShutterState.OPEN:
			return 1.0
	return 0.0

func roll_batch() -> Array:
	var size := _rng.randi_range(int(_batch["size_min"]), int(_batch["size_max"]))
	var items: Array = []
	for _i in range(size):
		items.append({"type": "normal"})
	var forced := _batches_without_anomaly >= int(_batch["guarantee_after_batches"])
	var placed := 0
	# Slot 0 stays normal and anomalies are never neighbours, so plain dishes always separate them.
	var slot := 1
	while placed < int(_batch["max_per_batch"]) and slot < size:
		var last_slot := maxi(slot, size - 1 - 2 * (int(_batch["max_per_batch"]) - placed - 1))
		if not (forced and placed == 0) and _rng.randf() >= float(_batch["chance"]):
			break
		var anomaly_id := _draw_anomaly()
		if anomaly_id == "":
			break
		var index := _rng.randi_range(slot, last_slot)
		items[index] = {"type": "anomaly", "id": anomaly_id}
		placed += 1
		slot = index + 2
	_batches_without_anomaly = 0 if placed > 0 else _batches_without_anomaly + 1
	return items

# --- Counter tools -------------------------------------------------------------------------

## Returns "countered", "wrong", "no_target", "holding", "listening" or "busy".
func press_tool(tool_id: String) -> String:
	if _fired or not _tools.has(tool_id):
		return "busy"
	if tool_id == TOOL_STAY_STILL:
		return _hold_breath()
	if _tool_cooldown > 0.0 or shutter_state == ShutterState.SLAMMING:
		return "busy"
	if float(_tools[tool_id]["hold_seconds"]) > 0.0:
		_held_tool = tool_id
		_held_time = 0.0
		return "holding"
	return _resolve_tool(tool_id)

func release_tool() -> void:
	if _held_tool == "":
		return
	_held_tool = ""
	_tool_cooldown = float(_cfg["tool_cooldown"])

func get_held_tool() -> String:
	return _held_tool

func get_held_ratio() -> float:
	if _held_tool == "":
		return 0.0
	return clampf(_held_time / _held_duration(), 0.0, 1.0)

## Any deliberate input while the blind mimic listens gives the player away.
func register_player_action() -> void:
	if listen_state == ListenState.LISTENING:
		_fire(str(get_threat_def(_occupant)["jumpscare_attribution"]))

func is_listening() -> bool:
	return listen_state == ListenState.LISTENING

func get_listen_ratio() -> float:
	if listen_state != ListenState.LISTENING:
		return 0.0
	return clampf(1.0 - _listen_left / float(get_threat_def(_occupant)["counter_duration"]), 0.0, 1.0)

# --- Internals -----------------------------------------------------------------------------

func _advance_fog(delta: float) -> void:
	if _wipe_left > 0.0:
		var step := minf(delta, _wipe_left)
		_wipe_left -= step
		fog -= float(_cfg["fog_wipe_amount"]) * step / float(_cfg["fog_wipe_seconds"])
	fog = clampf(fog - float(_cfg["fog_decay_per_second"]) * delta, 0.0, 1.0)

func _advance_stare(delta: float) -> void:
	if peephole_state != PeepholeState.PEEKING:
		stare_time = maxf(0.0, stare_time - float(_cfg["stare_decay_per_second"]) * delta)
		_stare_warned = false
		return
	stare_time += delta
	if not _stare_warned and get_stare_ratio() >= float(_cfg["stare_warning_ratio"]):
		_stare_warned = true
		stare_warning.emit()
	if stare_time >= get_stare_limit():
		_fire(str(_cfg["stare_attribution"]))
		return
	if _occupant == "" or _departing_left > 0.0 or fog > float(_cfg["reveal_max_fog"]) or not _room_lit:
		_peek_age = 0.0
		return
	_peek_age += delta
	if not _revealed and _peek_age >= float(_cfg["reveal_seconds"]):
		_reveal()

func _reveal() -> void:
	_revealed = true
	var def := get_threat_def(_occupant)
	monster_revealed.emit(_occupant)
	if float(def.get("lunge_seconds", 0.0)) > 0.0:
		_lunge_left = float(def["lunge_seconds"])
	if bool(def["requires_stillness"]) and listen_state == ListenState.NONE:
		_warn_listening()

func _advance_shutter(delta: float) -> void:
	if shutter_state == ShutterState.CLOSED:
		return
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	match shutter_state:
		ShutterState.OPENING:
			_set_shutter(ShutterState.OPEN, float(_cfg["open_seconds"]))
			batch_ready.emit(roll_batch())
		_:
			_set_shutter(ShutterState.CLOSED, 0.0)

func _advance_occupant(delta: float, aggression: float, noise_level: float) -> void:
	if _occupant == "":
		if silenced or _threats.is_empty() or shutter_state != ShutterState.CLOSED:
			return
		_arrival_left -= delta * aggression
		if _arrival_left <= 0.0:
			place_monster(_pick_monster())
		return
	if _departing_left > 0.0:
		_departing_left -= delta
		if _departing_left <= 0.0:
			var gone := _occupant
			_clear_occupant()
			monster_cleared.emit(gone)
		return
	if listen_state == ListenState.LISTENING:
		_advance_listening(delta, noise_level)
		return
	_pulse_left -= delta
	if _pulse_left <= 0.0:
		_pulse_left = float(_cfg["cue_repeat_seconds"])
		monster_pulsed.emit(_occupant)
	if _lunge_left >= 0.0:
		_lunge_left -= delta * aggression
		if _lunge_left <= 0.0:
			_fire(str(get_threat_def(_occupant)["jumpscare_attribution"]))
		return
	if not bool(get_threat_def(_occupant)["requires_stillness"]) or aggression <= 0.0:
		return
	if listen_state == ListenState.WARNING:
		_listen_left -= delta
		if _listen_left <= 0.0:
			_start_listening(noise_level)
		return
	_occupant_age += delta * aggression
	if _occupant_age >= float(_cfg["auto_listen_seconds"]):
		_warn_listening()

func _advance_listening(delta: float, noise_level: float) -> void:
	if noise_level > _listen_noise_limit:
		_fire(str(get_threat_def(_occupant)["jumpscare_attribution"]))
		return
	_listen_left -= delta
	if _listen_left <= 0.0:
		tool_used.emit(TOOL_STAY_STILL, true)
		_begin_departure()

func _warn_listening() -> void:
	listen_state = ListenState.WARNING
	_listen_left = float(_cfg["listen_grace_seconds"])
	listen_warning.emit(_occupant)

func _start_listening(noise_level: float) -> void:
	var def := get_threat_def(_occupant)
	if is_peeking() or _held_tool != "":
		_fire(str(def["jumpscare_attribution"]))
		return
	listen_state = ListenState.LISTENING
	_listen_left = float(def["counter_duration"])
	# Noise that was already fading when it began listening is forgiven; new noise is not.
	_listen_noise_limit = maxf(float(def["noise_threshold"]), noise_level)
	listen_started.emit(_occupant)

func _hold_breath() -> String:
	if _occupant == "" or _departing_left > 0.0 or listen_state == ListenState.LISTENING:
		return "no_target"
	if not bool(get_threat_def(_occupant)["requires_stillness"]):
		return "no_target"
	set_peeking(false)
	release_tool()
	_start_listening(_last_noise)
	return "listening"

func _advance_held_tool(delta: float) -> void:
	if _held_tool == "":
		return
	_held_time += delta
	var matches := _tool_matches(_held_tool)
	if matches:
		var def := get_threat_def(_occupant)
		noise_requested.emit(str(_tools[_held_tool]["noise_source"]), float(def["noise_level"]) * delta / _held_duration(), 1.0)
	else:
		noise_requested.emit(str(_tools[_held_tool]["noise_source"]), -1.0, delta)
		if _has_target() and _held_time >= float(_cfg["wrong_tool_commit_seconds"]):
			var tool_id := _held_tool
			_held_tool = ""
			_apply_wrong_tool(tool_id)
			return
	if _held_time >= _held_duration():
		var finished := _held_tool
		_held_tool = ""
		_tool_cooldown = float(_cfg["tool_cooldown"])
		tool_used.emit(finished, matches)
		if matches:
			_begin_departure()

func _held_duration() -> float:
	if _tool_matches(_held_tool):
		return maxf(0.05, float(get_threat_def(_occupant)["counter_duration"]))
	return float(_tools[_held_tool]["hold_seconds"])

func _resolve_tool(tool_id: String) -> String:
	_tool_cooldown = float(_cfg["tool_cooldown"])
	var matches := _tool_matches(tool_id)
	var amount := float(get_threat_def(_occupant)["noise_level"]) if matches else -1.0
	noise_requested.emit(str(_tools[tool_id]["noise_source"]), amount, 1.0)
	if tool_id == TOOL_SLAM:
		_set_shutter(ShutterState.SLAMMING, float(_cfg["slam_seconds"]))
	tool_used.emit(tool_id, matches)
	if matches:
		_begin_departure()
		return "countered"
	if not _has_target():
		return "no_target"
	return _apply_wrong_tool(tool_id)

func _apply_wrong_tool(_tool_id: String) -> String:
	var def := get_threat_def(_occupant)
	if str(def["wrong_tool_result"]) == "backlash":
		wrong_tool_backlash.emit(_occupant, def.get("backlash", {}))
	else:
		_fire(str(def["jumpscare_attribution"]))
	return "wrong"

func _has_target() -> bool:
	return _occupant != "" and _departing_left <= 0.0

func _tool_matches(tool_id: String) -> bool:
	return _has_target() and str(get_threat_def(_occupant)["required_tool"]) == tool_id

func _begin_departure() -> void:
	listen_state = ListenState.NONE
	_lunge_left = -1.0
	_departing_left = maxf(0.01, float(get_threat_def(_occupant)["departure_delay"]))
	monster_departing.emit(_occupant)

func _clear_occupant() -> void:
	_occupant = ""
	_occupant_age = 0.0
	_departing_left = 0.0
	_revealed = false
	_peek_age = 0.0
	_lunge_left = -1.0
	listen_state = ListenState.NONE
	if _rng != null:
		_arrival_left = _rng.randf_range(float(_cfg["arrival_min"]), float(_cfg["arrival_max"]))

func _pick_monster() -> String:
	var total := 0.0
	for id in _threats:
		total += float(_threats[id]["weight"])
	var roll := _rng.randf() * total
	for id in _threats:
		roll -= float(_threats[id]["weight"])
		if roll <= 0.0:
			return id
	return _threats.keys()[0]

## Weighted draw without repeats, so one shift tours every archetype before any returns.
func _draw_anomaly() -> String:
	var weights: Dictionary = _batch["anomaly_weights"]
	if _anomaly_bag.is_empty():
		for id in weights:
			if float(weights[id]) > 0.0:
				_anomaly_bag.append(str(id))
	var total := 0.0
	for id in _anomaly_bag:
		total += float(weights[id])
	if total <= 0.0:
		return ""
	var roll := _rng.randf() * total
	for id in _anomaly_bag:
		roll -= float(weights[id])
		if roll <= 0.0:
			_anomaly_bag.erase(id)
			return id
	return _anomaly_bag.pop_back()

func _set_shutter(next: ShutterState, seconds: float) -> void:
	shutter_state = next
	_phase_left = seconds
	shutter_state_changed.emit(next)

func _fire(attribution: String) -> void:
	if _fired:
		return
	_fired = true
	_held_tool = ""
	peephole_state = PeepholeState.IDLE
	jumpscare_triggered.emit(attribution)
