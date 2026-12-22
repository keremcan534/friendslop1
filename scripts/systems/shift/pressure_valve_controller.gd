class_name PressureValveController
extends RefCounted
## Right wall: boiler pressure climbs until it is vented, and venting fogs the peephole.

signal steam_released(fog_amount: float)
signal warning_raised(level: int)
signal cue_pulsed(level: int)
signal jumpscare_triggered(attribution: String)

const MAX_PRESSURE := 100.0

var enabled: bool = true
var pressure: float = 0.0
var venting: bool = false

var _cfg: Dictionary = {}
var _warning_level: int = 0
var _pulse_left: float = 0.0
var _fired: bool = false

func configure(cfg: Dictionary) -> void:
	_cfg = cfg
	enabled = bool(cfg["enabled"])
	pressure = float(cfg["start_pressure"])
	venting = false
	_warning_level = 0
	_fired = false

## climb_scale 0 freezes the climb. ceiling caps it (used during combat and genie encounters).
func advance(delta: float, climb_scale: float = 1.0, ceiling: float = MAX_PRESSURE) -> void:
	if not enabled or _fired:
		return
	if venting:
		var released := minf(pressure, float(_cfg["release_per_second"]) * delta)
		pressure -= released
		if released > 0.0:
			steam_released.emit(released * float(_cfg["fog_per_point"]))
	else:
		var next := pressure + float(_cfg["climb_per_second"]) * climb_scale * delta
		pressure = clampf(next, 0.0, maxf(ceiling, pressure) if ceiling < MAX_PRESSURE else MAX_PRESSURE)
	_update_warnings(delta)
	if pressure >= MAX_PRESSURE:
		_fired = true
		venting = false
		jumpscare_triggered.emit(str(_cfg["attribution"]))

func set_venting(active: bool) -> void:
	venting = active and enabled and not _fired

func get_climb_rate() -> float:
	return float(_cfg["climb_per_second"])

func get_ratio() -> float:
	return pressure / MAX_PRESSURE

## 0 safe, 1 past the warning threshold, 2 past the critical one.
func get_warning_level() -> int:
	return _warning_level

func _update_warnings(delta: float) -> void:
	var next_level := 0
	if pressure >= float(_cfg["critical_threshold"]):
		next_level = 2
	elif pressure >= float(_cfg["warning_threshold"]):
		next_level = 1
	if next_level > _warning_level:
		_pulse_left = float(_cfg["cue_repeat_seconds"])
		_warning_level = next_level
		warning_raised.emit(next_level)
		return
	_warning_level = next_level
	if next_level > 0 and not venting:
		_pulse_left -= delta
		if _pulse_left <= 0.0:
			_pulse_left = float(_cfg["cue_repeat_seconds"])
			cue_pulsed.emit(next_level)
