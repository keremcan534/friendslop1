extends Node

var year: int = 1
var day_in_year: int = 1
var total_days: int = 1
var cash: int = 35
var debt: int = 0
var consecutive_failed_shifts: int = 0
var endless_mode_unlocked: bool = false
var is_endless_run: bool = false

var family: Dictionary = {}
var anomaly_affinity: Dictionary = {}
var story_flags: Dictionary = {}
var owned_upgrades: Array[String] = []
var active_day_effects: Dictionary = {}
var last_shift_summary: Dictionary = {}
var run_seed: int = 1933

func _ready() -> void:
	if family.is_empty():
		start_new_game(1, 1, false)

func start_new_game(start_year: int = 1, start_day: int = 1, endless: bool = false) -> void:
	year = maxi(1, start_year)
	day_in_year = clampi(start_day, 1, 60)
	total_days = (year - 1) * 60 + day_in_year
	cash = 40 if year == 1 else 75
	debt = 0
	consecutive_failed_shifts = 0
	is_endless_run = endless or (year >= 2)
	if year >= 2:
		endless_mode_unlocked = true
	anomaly_affinity = {}
	story_flags = {}
	owned_upgrades = []
	last_shift_summary = {}
	run_seed = 1933 + year * 17 + day_in_year
	_init_family()
	_refresh_day_modifiers(false)

func _init_family() -> void:
	family = {}
	for prof in ContentDB.get_family_profiles():
		var mid := str(prof.get("id", ""))
		family[mid] = {
			"health": int(prof.get("initial_health", 85)),
			"hunger": 0,
			"morale": int(prof.get("initial_morale", 80)),
			"status": "ok"
		}

func _refresh_day_modifiers(carry_haunted: bool) -> void:
	var season_id := get_current_season_id()
	var rolled := EndlessScaler.roll_day_modifiers(year, season_id, day_in_year, run_seed)
	active_day_effects = {
		"erase_seasonal_bill": false,
		"next_day_haunted": false,
		"haunted_today": carry_haunted,
		"chef_modifier": str(rolled.get("chef_modifier", "")),
		"extreme_weather": str(rolled.get("extreme_weather", "")),
		"enable_dual_anomaly": bool(rolled.get("enable_dual_anomaly", false))
	}

func get_current_season_id() -> String:
	return str(ContentDB.get_season_for_day(day_in_year).get("id", "spring"))

func is_season_end_day() -> bool:
	return day_in_year in [15, 30, 45, 60]

func is_year_end_day() -> bool:
	return day_in_year == 60

func advance_to_next_day() -> void:
	var carry_haunted := bool(active_day_effects.get("next_day_haunted", false))
	if day_in_year >= 60:
		year += 1
		day_in_year = 1
		endless_mode_unlocked = true
		is_endless_run = true
		PlatformService.unlock_achievement("survive_year_" + str(year - 1))
	else:
		day_in_year += 1
	total_days += 1
	PlatformService.submit_endless_record(total_days)
	last_shift_summary = {}
	_refresh_day_modifiers(carry_haunted)

func apply_upgrade(upgrade_id: String, cost: int) -> bool:
	if upgrade_id in owned_upgrades:
		return false
	if cash < cost:
		return false
	cash -= cost
	owned_upgrades.append(upgrade_id)
	return true

func has_upgrade(upgrade_id: String) -> bool:
	return upgrade_id in owned_upgrades

func add_affinity(anomaly_id: String, delta: int) -> void:
	anomaly_affinity[anomaly_id] = int(anomaly_affinity.get(anomaly_id, 0)) + delta

func get_affinity(anomaly_id: String) -> int:
	return int(anomaly_affinity.get(anomaly_id, 0))

func to_dict() -> Dictionary:
	return {
		"schema_version": 1,
		"year": year,
		"day_in_year": day_in_year,
		"total_days": total_days,
		"cash": cash,
		"debt": debt,
		"consecutive_failed_shifts": consecutive_failed_shifts,
		"endless_mode_unlocked": endless_mode_unlocked,
		"is_endless_run": is_endless_run,
		"run_seed": run_seed,
		"family": family.duplicate(true),
		"anomaly_affinity": anomaly_affinity.duplicate(true),
		"story_flags": story_flags.duplicate(true),
		"owned_upgrades": owned_upgrades.duplicate(),
		"active_day_effects": active_day_effects.duplicate(true),
		"last_shift_summary": last_shift_summary.duplicate(true)
	}

func from_dict(data: Dictionary) -> void:
	year = int(data.get("year", 1))
	day_in_year = int(data.get("day_in_year", 1))
	total_days = int(data.get("total_days", 1))
	cash = int(data.get("cash", 35))
	debt = int(data.get("debt", 0))
	consecutive_failed_shifts = int(data.get("consecutive_failed_shifts", 0))
	endless_mode_unlocked = bool(data.get("endless_mode_unlocked", false))
	is_endless_run = bool(data.get("is_endless_run", false))
	run_seed = int(data.get("run_seed", 1933))

	family = {}
	var raw_fam = data.get("family", {})
	if raw_fam is Dictionary:
		for k in raw_fam.keys():
			if raw_fam[k] is Dictionary:
				family[str(k)] = (raw_fam[k] as Dictionary).duplicate(true)
	if family.is_empty():
		_init_family()

	anomaly_affinity = data.get("anomaly_affinity", {}).duplicate(true) if data.get("anomaly_affinity") is Dictionary else {}
	story_flags = data.get("story_flags", {}).duplicate(true) if data.get("story_flags") is Dictionary else {}

	owned_upgrades = []
	var raw_upg = data.get("owned_upgrades", [])
	if raw_upg is Array:
		for u in raw_upg:
			owned_upgrades.append(str(u))

	active_day_effects = data.get("active_day_effects", {}).duplicate(true) if data.get("active_day_effects") is Dictionary else {}
	last_shift_summary = data.get("last_shift_summary", {}).duplicate(true) if data.get("last_shift_summary") is Dictionary else {}
