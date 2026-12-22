class_name ThreatController
extends RefCounted

signal stage_changed(stage: int)
signal jumpscare_triggered()

const CAPPED_ARCHETYPES := ["combat", "genie"]
const CAP_VALUE := 90.0
const COUNTERMEASURE_DROP := 28.0
const COUNTERMEASURE_COOLDOWN := 3.5

var threat: float = 0.0
var active_archetype: String = ""
var frozen_for_shift: bool = false
var rate_multiplier: float = 1.0
var slow_buff_timer: float = 0.0
var countermeasure_cooldown: float = 0.0

var _last_stage: int = 0
var _jumpscare_fired: bool = false

func reset() -> void:
	threat = 0.0
	active_archetype = ""
	frozen_for_shift = false
	slow_buff_timer = 0.0
	countermeasure_cooldown = 0.0
	_last_stage = 0
	_jumpscare_fired = false

func get_stage() -> int:
	if threat >= 100.0:
		return 3
	if threat >= 70.0:
		return 2
	if threat >= 35.0:
		return 1
	return 0

func tick(delta: float, dirty_pile_count: int, pile_threshold: int = 4) -> void:
	if countermeasure_cooldown > 0.0:
		countermeasure_cooldown = maxf(0.0, countermeasure_cooldown - delta)
	if slow_buff_timer > 0.0:
		slow_buff_timer = maxf(0.0, slow_buff_timer - delta)
	if frozen_for_shift or _jumpscare_fired:
		return

	var base_rate := 1.15
	if dirty_pile_count > pile_threshold:
		base_rate += float(dirty_pile_count - pile_threshold) * 2.1
	if active_archetype in ["chat", "riddle", "puzzle"]:
		base_rate += 1.65

	var slow_mult := 0.45 if slow_buff_timer > 0.0 else 1.0
	add_threat(base_rate * rate_multiplier * slow_mult * delta)

func add_threat(amount: float) -> void:
	if frozen_for_shift and amount > 0.0:
		return
	if _jumpscare_fired:
		return
	var next_val := threat + amount
	if active_archetype in CAPPED_ARCHETYPES and next_val > CAP_VALUE:
		next_val = CAP_VALUE
	threat = clampf(next_val, 0.0, 100.0)
	_check_stage_and_trigger()

func activate_countermeasure() -> bool:
	if countermeasure_cooldown > 0.0 or _jumpscare_fired:
		return false
	threat = maxf(0.0, threat - COUNTERMEASURE_DROP)
	countermeasure_cooldown = COUNTERMEASURE_COOLDOWN
	_check_stage_and_trigger()
	return true

func apply_slow_buff(seconds: float) -> void:
	slow_buff_timer = maxf(slow_buff_timer, seconds)

func _check_stage_and_trigger() -> void:
	var st := get_stage()
	if st != _last_stage:
		_last_stage = st
		stage_changed.emit(st)
	if threat >= 100.0 and not _jumpscare_fired:
		_jumpscare_fired = true
		jumpscare_triggered.emit()
