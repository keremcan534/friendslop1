class_name DoorDefenseController
extends RefCounted
## Left wall: a breathing monster in the doorway that only leaves once the room has stayed dark.
## Also owns the light switch and the temporary short caused by a floor leak.

signal cue_started()
signal cue_pulsed()
signal hold_started()
signal departure_started()
signal departed()
signal light_changed(is_on: bool)
signal light_shorted(seconds: float)
signal power_restored()
signal jumpscare_triggered(attribution: String)

enum State { IDLE, BREATHING, HOLDING, DEPARTING }

var state: State = State.IDLE
var enabled: bool = true
## Position of the switch itself. The lamp can still be dark while the circuit is shorted.
var switch_on: bool = true

var _cfg: Dictionary = {}
var _rng: RandomNumberGenerator
var _spawn_left: float = 0.0
var _grace_left: float = 0.0
var _grace_total: float = 1.0
var _hold_left: float = 0.0
var _hold_total: float = 1.0
var _departure_left: float = 0.0
var _short_left: float = 0.0
var _pulse_left: float = 0.0
var _fired: bool = false

func configure(cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	_cfg = cfg
	_rng = rng
	enabled = bool(cfg["enabled"])
	state = State.IDLE
	switch_on = true
	_short_left = 0.0
	_fired = false
	_spawn_left = _rng.randf_range(float(cfg["first_delay_min"]), float(cfg["first_delay_max"]))

func advance(delta: float, aggression: float = 1.0) -> void:
	if _fired:
		return
	if _short_left > 0.0:
		_short_left -= delta
		if _short_left <= 0.0:
			clear_short()
	if not enabled:
		return
	match state:
		State.IDLE:
			_spawn_left -= delta * aggression
			if _spawn_left <= 0.0:
				start_cue()
		State.BREATHING:
			_tick_pulse(delta)
			_grace_left -= delta * _grace_rate(aggression)
			if _grace_left <= 0.0:
				_fire()
		State.HOLDING:
			# Waiting in the dark always counts, even while other threats are frozen.
			_tick_pulse(delta)
			_hold_left -= delta
			if _hold_left <= 0.0:
				state = State.DEPARTING
				_departure_left = float(_cfg["departure_seconds"])
				departure_started.emit()
		State.DEPARTING:
			_departure_left -= delta
			if _departure_left <= 0.0:
				state = State.IDLE
				_spawn_left = _rng.randf_range(float(_cfg["interval_min"]), float(_cfg["interval_max"]))
				departed.emit()

func start_cue() -> void:
	if state != State.IDLE or _fired:
		return
	_begin_breathing(float(_cfg["grace_seconds"]))
	if not is_light_on():
		_begin_hold()

func set_light(on: bool) -> void:
	if _fired or switch_on == on:
		return
	var was_on := is_light_on()
	switch_on = on
	if is_light_on() != was_on:
		_on_power_changed(false)

func toggle_light() -> void:
	set_light(not switch_on)

func is_light_on() -> bool:
	return switch_on and _short_left <= 0.0

func is_shorted() -> bool:
	return _short_left > 0.0

func short_light(seconds: float) -> void:
	if _fired or seconds <= 0.0:
		return
	var was_on := is_light_on()
	_short_left = maxf(_short_left, seconds)
	light_shorted.emit(_short_left)
	if was_on:
		_on_power_changed(false)

func clear_short() -> void:
	if _short_left == 0.0:
		return
	_short_left = 0.0
	power_restored.emit()
	if switch_on:
		_on_power_changed(true)

func push_closer() -> void:
	if not enabled:
		return
	var push := float(_cfg["slam_push_seconds"])
	if state == State.IDLE:
		_spawn_left = maxf(minf(_spawn_left, float(_cfg["min_delay_after_push"])), _spawn_left - push)
	elif state == State.BREATHING:
		_grace_left = maxf(minf(_grace_left, float(_cfg["min_grace_after_push"])), _grace_left - push)

func delay_spawn(min_seconds: float) -> void:
	if state == State.IDLE:
		_spawn_left = maxf(_spawn_left, min_seconds)

func ensure_response_time(min_seconds: float) -> void:
	if state == State.BREATHING:
		_grace_left = maxf(_grace_left, min_seconds)

func is_active() -> bool:
	return state != State.IDLE

func get_spawn_left() -> float:
	return _spawn_left

func get_grace_left() -> float:
	return _grace_left

func get_hold_left() -> float:
	return _hold_left

func get_hold_total() -> float:
	return float(_cfg["hold_seconds"]) * float(_cfg["heater_cut_linger_multiplier"])

func get_danger_ratio() -> float:
	match state:
		State.BREATHING:
			return clampf(1.0 - _grace_left / _grace_total, 0.0, 1.0)
		State.HOLDING:
			return clampf(_hold_left / _hold_total, 0.0, 1.0)
		State.DEPARTING:
			return 0.15
	return 0.0

func _begin_breathing(grace: float) -> void:
	state = State.BREATHING
	_grace_left = grace
	_grace_total = grace
	_pulse_left = float(_cfg["cue_repeat_seconds"])
	cue_started.emit()

func _begin_hold() -> void:
	state = State.HOLDING
	# Cutting the light also cuts the heater, so in winter the monster lingers for the warmth.
	_hold_total = get_hold_total()
	_hold_left = _hold_total
	hold_started.emit()

func _on_power_changed(from_recovery: bool) -> void:
	light_changed.emit(is_light_on())
	if not is_light_on():
		if state == State.BREATHING:
			_begin_hold()
		return
	if state != State.HOLDING and state != State.DEPARTING:
		return
	if from_recovery:
		# The leak brought the light back, not the player: give a fresh window instead of a kill.
		_begin_breathing(float(_cfg["short_recovery_grace_seconds"]))
	else:
		_fire()

func _tick_pulse(delta: float) -> void:
	_pulse_left -= delta
	if _pulse_left <= 0.0:
		_pulse_left = float(_cfg["cue_repeat_seconds"])
		cue_pulsed.emit()

func _fire() -> void:
	_fired = true
	jumpscare_triggered.emit(str(_cfg["attribution"]))

func _grace_rate(aggression: float) -> float:
	if aggression <= 0.0:
		return 0.0
	return 1.0 + (aggression - 1.0) * float(_cfg["grace_noise_share"])
