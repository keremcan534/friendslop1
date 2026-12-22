class_name NoiseController
extends RefCounted
## Shared 0–100 noise meter. Tools and scrubbing add to it, time takes it away,
## and every monster reads get_aggression() to decide how fast it closes in.

signal spiked(source_id: String, amount: float)

const MAX_LEVEL := 100.0

var level: float = 0.0

var _sources: Dictionary = {}
var _decay: float = 0.0
var _max_bonus: float = 0.0
var _gain: float = 1.0
var _quiet_left: float = 0.0
var _quiet_mult: float = 1.0

func configure(cfg: Dictionary) -> void:
	_sources = cfg["sources"]
	_decay = float(cfg["decay_per_second"])
	_max_bonus = float(cfg["max_aggression_bonus"])
	_gain = float(cfg["gain_mult"])
	level = 0.0
	_quiet_left = 0.0

func advance(delta: float) -> void:
	_quiet_left = maxf(0.0, _quiet_left - delta)
	level = maxf(0.0, level - _decay * delta)

## Adds the configured amount for a noise source and returns what was actually added.
func emit_noise(source_id: String, scale: float = 1.0) -> float:
	if source_id == "":
		return 0.0
	if not _sources.has(source_id):
		push_warning("NoiseController has no source: " + source_id)
		return 0.0
	return add_noise(float(_sources[source_id]) * scale, source_id)

func add_noise(amount: float, source_id: String = "") -> float:
	if amount <= 0.0:
		level = clampf(level + amount, 0.0, MAX_LEVEL)
		return amount
	var applied := amount * _gain * (_quiet_mult if _quiet_left > 0.0 else 1.0)
	level = minf(MAX_LEVEL, level + applied)
	spiked.emit(source_id, applied)
	return applied

func apply_quiet_buff(seconds: float, gain_mult: float) -> void:
	_quiet_left = maxf(_quiet_left, seconds)
	_quiet_mult = gain_mult

func get_ratio() -> float:
	return level / MAX_LEVEL

## 1.0 when silent, up to 1.0 + max_aggression_bonus at full noise.
func get_aggression() -> float:
	return 1.0 + get_ratio() * _max_bonus
