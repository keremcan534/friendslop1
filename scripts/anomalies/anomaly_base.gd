class_name AnomalyBase
extends Control

signal resolved(result: Dictionary)
signal threat_pulse(delta: float)

var anomaly_id: String = ""
var archetype: String = ""
var anomaly_def: Dictionary = {}
var _is_resolved: bool = false

func setup(def: Dictionary, _context: Dictionary = {}) -> void:
	anomaly_def = def
	anomaly_id = str(def.get("id", ""))
	archetype = str(def.get("archetype", ""))
	_is_resolved = false

func _emit_resolution(success: bool, reward: int = 0, threat_delta: float = 0.0, affinity_delta: int = 0, trigger_jumpscare: bool = false, special_effect: Dictionary = {}) -> void:
	if _is_resolved:
		return
	_is_resolved = true
	resolved.emit({
		"anomaly_id": anomaly_id,
		"archetype": archetype,
		"success": success,
		"reward": reward,
		"threat_delta": threat_delta,
		"affinity_delta": affinity_delta,
		"trigger_jumpscare": trigger_jumpscare,
		"special_effect": special_effect
	})
