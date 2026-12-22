extends Node

# Steamworks (GodotSteam) abstraction stub — swapped to real Steam SDK on store integration.
var unlocked_achievements: Array[String] = []
var best_endless_days: int = 0

func is_steam_active() -> bool:
	return false

func unlock_achievement(id: String) -> void:
	if id != "" and not (id in unlocked_achievements):
		unlocked_achievements.append(id)

func submit_endless_record(days: int) -> void:
	if days > best_endless_days:
		best_endless_days = days
