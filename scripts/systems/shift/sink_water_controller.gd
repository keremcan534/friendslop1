class_name SinkWaterController
extends RefCounted
## Centre sink: a neglected dirty pile backs the water up. Past the leak level it runs across the
## floor and, unless it is drained in time, shorts the left light switch.

signal warning_raised()
signal leak_started()
signal leak_cleared()
signal short_requested(seconds: float)

const MAX_LEVEL := 100.0

var level: float = 0.0
## Size of the puddle on the left floor, 0–1. Visual only.
var puddle: float = 0.0
var leaking: bool = false

var _cfg: Dictionary = {}
var _drain_left: float = 0.0
var _short_delay_left: float = 0.0
var _short_sent: bool = false
var _warned: bool = false

func configure(cfg: Dictionary) -> void:
	_cfg = cfg
	level = 0.0
	puddle = 0.0
	leaking = false
	_drain_left = 0.0
	_short_sent = false
	_warned = false

func advance(delta: float, dirty_count: int, seconds_since_scrub: float, rise_scale: float = 1.0) -> void:
	if _drain_left > 0.0:
		var step := minf(delta, _drain_left)
		_drain_left -= step
		level -= float(_cfg["drain_per_second"]) * step
	elif dirty_count <= 0:
		level -= float(_cfg["empty_drain_per_second"]) * delta
	elif seconds_since_scrub < float(_cfg["neglect_delay_seconds"]):
		level -= float(_cfg["active_drain_per_second"]) * delta
	else:
		level += get_rise_rate(dirty_count) * rise_scale * delta
	level = clampf(level, 0.0, MAX_LEVEL)

	if level >= float(_cfg["warning_level"]):
		if not _warned:
			_warned = true
			warning_raised.emit()
	else:
		_warned = false
	_update_leak(delta)

func get_rise_rate(dirty_count: int) -> float:
	var extra := maxi(0, dirty_count - int(_cfg["extra_dish_from"]))
	return float(_cfg["rise_per_second"]) + float(extra) * float(_cfg["rise_per_extra_dish"])

func pull_drain() -> bool:
	if _drain_left > 0.0:
		return false
	_drain_left = float(_cfg["drain_seconds"])
	return true

func is_draining() -> bool:
	return _drain_left > 0.0

func use_water(amount: float) -> void:
	level = maxf(0.0, level - amount)

func get_ratio() -> float:
	return level / MAX_LEVEL

## The short ran its course: the overflow is on the floor now, so the sink is lower.
func on_power_restored() -> void:
	level = minf(level, float(_cfg["post_short_level"]))
	_stop_leak()

func _update_leak(delta: float) -> void:
	if not leaking:
		puddle = maxf(0.0, puddle - float(_cfg["puddle_dry_per_second"]) * delta)
		if level >= float(_cfg["leak_level"]):
			leaking = true
			_short_sent = false
			_short_delay_left = float(_cfg["short_delay_seconds"])
			leak_started.emit()
		return
	puddle = minf(1.0, puddle + float(_cfg["puddle_grow_per_second"]) * delta)
	if level < float(_cfg["recover_level"]):
		_stop_leak()
		return
	if not _short_sent:
		_short_delay_left -= delta
		if _short_delay_left <= 0.0:
			_short_sent = true
			short_requested.emit(float(_cfg["short_seconds"]))

func _stop_leak() -> void:
	if not leaking:
		return
	leaking = false
	leak_cleared.emit()
