class_name VentDefenseController
extends RefCounted
## Right wall: something scratches behind the vent grate until the broom drives it off.

signal cue_started()
signal cue_pulsed()
signal struck(hits_left: int)
signal repelled()
signal noise_requested(source_id: String)
signal jumpscare_triggered(attribution: String)

enum State { IDLE, SCRATCHING }

var state: State = State.IDLE
var enabled: bool = true
var hits_left: int = 0

var _cfg: Dictionary = {}
var _rng: RandomNumberGenerator
var _spawn_left: float = 0.0
var _grace_left: float = 0.0
var _swing_cooldown: float = 0.0
var _pulse_left: float = 0.0
var _fired: bool = false

func configure(cfg: Dictionary, rng: RandomNumberGenerator) -> void:
	_cfg = cfg
	_rng = rng
	enabled = bool(cfg["enabled"])
	state = State.IDLE
	hits_left = 0
	_swing_cooldown = 0.0
	_fired = false
	_spawn_left = _rng.randf_range(float(cfg["first_delay_min"]), float(cfg["first_delay_max"]))

## aggression 0 freezes the monster (used while an unfair double kill is possible).
func advance(delta: float, aggression: float = 1.0) -> void:
	_swing_cooldown = maxf(0.0, _swing_cooldown - delta)
	if not enabled or _fired:
		return
	if state == State.IDLE:
		_spawn_left -= delta * aggression
		if _spawn_left <= 0.0:
			start_cue()
		return
	_pulse_left -= delta
	if _pulse_left <= 0.0:
		_pulse_left = float(_cfg["cue_repeat_seconds"])
		cue_pulsed.emit()
	_grace_left -= delta * _grace_rate(aggression)
	if _grace_left <= 0.0:
		_fired = true
		jumpscare_triggered.emit(str(_cfg["attribution"]))

func start_cue() -> void:
	if state == State.SCRATCHING or _fired:
		return
	state = State.SCRATCHING
	hits_left = _rng.randi_range(int(_cfg["hits_min"]), int(_cfg["hits_max"]))
	_grace_left = float(_cfg["grace_seconds"])
	_pulse_left = float(_cfg["cue_repeat_seconds"])
	cue_started.emit()

## Swings the broom. Always makes noise, even against an empty vent. False while recovering.
func strike() -> bool:
	if _fired or _swing_cooldown > 0.0:
		return false
	_swing_cooldown = float(_cfg["swing_cooldown"])
	noise_requested.emit("broom_hit")
	if state == State.SCRATCHING:
		hits_left -= 1
		struck.emit(hits_left)
		if hits_left <= 0:
			_go_idle()
			repelled.emit()
	return true

func push_closer() -> void:
	if not enabled:
		return
	var push := float(_cfg["slam_push_seconds"])
	if state == State.IDLE:
		_spawn_left = maxf(minf(_spawn_left, float(_cfg["min_delay_after_push"])), _spawn_left - push)
	else:
		_grace_left = maxf(minf(_grace_left, float(_cfg["min_grace_after_push"])), _grace_left - push)

func delay_spawn(min_seconds: float) -> void:
	if state == State.IDLE:
		_spawn_left = maxf(_spawn_left, min_seconds)

func ensure_response_time(min_seconds: float) -> void:
	if state == State.SCRATCHING:
		_grace_left = maxf(_grace_left, min_seconds)

func is_active() -> bool:
	return state == State.SCRATCHING

func get_spawn_left() -> float:
	return _spawn_left

func get_grace_left() -> float:
	return _grace_left

## 0 when idle, rising to 1 as the grace window runs out.
func get_danger_ratio() -> float:
	if state == State.IDLE:
		return 0.0
	return clampf(1.0 - _grace_left / float(_cfg["grace_seconds"]), 0.0, 1.0)

func _go_idle() -> void:
	state = State.IDLE
	hits_left = 0
	_spawn_left = _rng.randf_range(float(_cfg["interval_min"]), float(_cfg["interval_max"]))

func _grace_rate(aggression: float) -> float:
	if aggression <= 0.0:
		return 0.0
	return 1.0 + (aggression - 1.0) * float(_cfg["grace_noise_share"])
