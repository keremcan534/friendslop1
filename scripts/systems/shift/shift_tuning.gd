class_name ShiftTuning
extends RefCounted
## Folds the base shift config, season, upgrades, chef rule, weather and endless year into the
## final numbers each controller receives. Pure function of its inputs: no GameState access.

static func build(day_in_year: int, year: int, owned_upgrades: Array, day_effects: Dictionary = {}) -> Dictionary:
	var t: Dictionary = ContentDB.get_shift_config().duplicate(true)
	var season := ContentDB.get_season_for_day(day_in_year)
	var survival: Dictionary = season["survival"]
	var endless := EndlessScaler.get_survival_scaling(year)
	var chef := ContentDB.get_chef_modifier_def(str(day_effects.get("chef_modifier", "")))
	var weather: Dictionary = t["weather_effects"].get(str(day_effects.get("extreme_weather", "")), {})
	var haunted := bool(day_effects.get("haunted_today", false))

	var aggression := float(endless["aggression_mult"]) * float(chef.get("threat_rate_mult", 1.0))
	var grace := float(endless["grace_mult"])
	var interval := _onboarding_interval_mult(survival, day_in_year, year)

	t["aggression_mult"] = aggression
	# Beginners are told which tool answers a monster; later they have to know it.
	t["show_counter_hints"] = year == 1 and day_in_year <= int(t["shift"]["counter_hint_last_day"])
	t["wage"] = int(season["base_dish_wage"]) + int(chef.get("wage_bonus", 0))
	t["scrub"]["speed_mult"] = _upgrade_mult(owned_upgrades, "scrub_speed_mult") * float(chef.get("scrub_speed_mult", 1.0))

	var noise: Dictionary = t["noise"]
	noise["gain_mult"] = float(endless["noise_sensitivity_mult"])
	noise["sources"]["broom_hit"] *= _upgrade_mult(owned_upgrades, "broom_noise_mult")
	noise["sources"]["shutter_pull"] *= _upgrade_mult(owned_upgrades, "shutter_noise_mult")

	var vent: Dictionary = t["vent"]
	vent["enabled"] = _is_introduced("vent_monster", survival, day_in_year, year)
	_scale(vent, ["first_delay_min", "first_delay_max", "interval_min", "interval_max"], float(survival["vent_interval_mult"]) * interval)
	_scale(vent, ["grace_seconds"], float(survival["vent_grace_mult"]) * grace)

	var door: Dictionary = t["door"]
	door["enabled"] = _is_introduced("door_monster", survival, day_in_year, year)
	_scale(door, ["first_delay_min", "first_delay_max", "interval_min", "interval_max"], float(survival["door_interval_mult"]) * interval)
	_scale(door, ["grace_seconds"], float(survival["door_grace_mult"]) * grace)
	door["heater_cut_linger_multiplier"] = float(survival["heater_cut_linger_multiplier"]) * float(weather.get("heater_cut_linger_multiplier", 1.0))

	var pressure: Dictionary = t["pressure"]
	pressure["enabled"] = _is_introduced("heat_valve", survival, day_in_year, year)
	_scale(pressure, ["climb_per_second"], float(survival["pressure_climb_mult"]) * float(endless["pressure_climb_mult"]) * float(weather.get("pressure_climb_mult", 1.0)) * _upgrade_mult(owned_upgrades, "pressure_climb_mult"))
	_scale(pressure, ["release_per_second"], _upgrade_mult(owned_upgrades, "pressure_release_mult"))

	var shutter: Dictionary = t["shutter"]
	_scale(shutter, ["first_arrival_min", "first_arrival_max", "arrival_min", "arrival_max"], float(survival["shutter_arrival_mult"]) * interval)
	_scale(shutter, ["pull_seconds"], _upgrade_mult(owned_upgrades, "shutter_pull_time_mult"))
	_scale(shutter, ["fog_decay_per_second", "fog_wipe_amount"], _upgrade_mult(owned_upgrades, "fog_decay_mult"))
	_scale(shutter, ["fog_decay_per_second"], float(survival["fog_decay_mult"]))
	shutter["stare_limit_seconds"] += _upgrade_bonus(owned_upgrades, "peephole_stare_bonus")
	shutter["fog_gain_mult"] = float(survival["fog_gain_mult"]) * float(weather.get("fog_gain_mult", 1.0))
	shutter["threats"] = _active_threats(survival, day_in_year, year, grace)

	_scale(t["water"], ["rise_per_second", "rise_per_extra_dish"], float(survival["water_rise_mult"]) * float(weather.get("water_rise_mult", 1.0)))

	var batches: Dictionary = t["anomaly_batches"]
	var extra_dishes := int(weather.get("extra_batch_dishes", 0))
	batches["starting_dishes"] = int(survival["starting_dishes"])
	batches["size_min"] = int(survival["batch_size_min"]) + extra_dishes
	batches["size_max"] = int(survival["batch_size_max"]) + extra_dishes
	batches["max_per_batch"] = int(batches["max_per_batch"]) + int(endless["extra_anomalies"])
	batches["chance"] = clampf(
		float(season["anomaly_chance"]) + float(chef.get("anomaly_chance_delta", 0.0)) + float(endless["anomaly_chance_bonus"])
			+ (float(t["haunted_day"]["anomaly_chance_bonus"]) if haunted else 0.0),
		float(batches["chance_min"]), float(batches["chance_max"]))
	batches["anomaly_weights"] = _anomaly_weights(survival["anomaly_weights"], day_in_year, year)

	var kitchen: Dictionary = t["kitchen_threat"]
	kitchen["rate_mult"] = float(season["threat_rate_mult"]) * _upgrade_mult(owned_upgrades, "threat_rate_mult") * float(chef.get("threat_rate_mult", 1.0)) * (float(t["haunted_day"]["threat_rate_mult"]) if haunted else 1.0)
	kitchen["start_threat"] = float(t["haunted_day"]["threat_bonus"]) if haunted else 0.0
	return t

## Threats that first appear today in the year-one spring ramp, so the shift can warn about them.
static func get_new_threats_today(day_in_year: int, year: int) -> Array[String]:
	var out: Array[String] = []
	if year != 1:
		return out
	var introductions: Dictionary = ContentDB.get_season_for_day(day_in_year)["survival"].get("introductions", {})
	for id in introductions:
		if int(introductions[id]) == day_in_year:
			out.append(str(id))
	return out

static func _is_introduced(id: String, survival: Dictionary, day_in_year: int, year: int) -> bool:
	return year > 1 or day_in_year >= int(survival.get("introductions", {}).get(id, 1))

static func _onboarding_interval_mult(survival: Dictionary, day_in_year: int, year: int) -> float:
	var ramp: Dictionary = survival.get("onboarding", {})
	if year > 1 or ramp.is_empty() or day_in_year > int(ramp["last_day"]):
		return 1.0
	var progress := float(day_in_year - 1) / float(ramp["last_day"])
	return lerpf(float(ramp["first_day_interval_mult"]), 1.0, progress)

static func _active_threats(survival: Dictionary, day_in_year: int, year: int, grace_mult: float) -> Array:
	var out: Array = []
	for def in ContentDB.get_shutter_threats():
		if not _is_introduced(str(def["id"]), survival, day_in_year, year):
			continue
		var copy: Dictionary = def.duplicate(true)
		if copy.has("lunge_seconds"):
			copy["lunge_seconds"] = float(copy["lunge_seconds"]) * grace_mult
		out.append(copy)
	return out

static func _anomaly_weights(season_weights: Dictionary, day_in_year: int, year: int) -> Dictionary:
	var out := {}
	for def in ContentDB.get_all_anomalies():
		var id := str(def["id"])
		if year > 1 or day_in_year >= int(def.get("min_day", 1)):
			out[id] = float(def.get("weight", 1.0)) * float(season_weights.get(id, 0.0))
	return out

static func _upgrade_mult(owned: Array, key: String) -> float:
	var mult := 1.0
	for id in owned:
		mult *= float(ContentDB.get_upgrade_effects(str(id)).get(key, 1.0))
	return mult

static func _upgrade_bonus(owned: Array, key: String) -> float:
	var bonus := 0.0
	for id in owned:
		bonus += float(ContentDB.get_upgrade_effects(str(id)).get(key, 0.0))
	return bonus

static func _scale(section: Dictionary, keys: Array, mult: float) -> void:
	for key in keys:
		section[key] = float(section[key]) * mult
