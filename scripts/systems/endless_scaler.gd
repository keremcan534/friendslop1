class_name EndlessScaler
extends RefCounted

static func get_inflation_multiplier(year: int) -> float:
	return 1.0 + maxf(0.0, float(year - 1)) * 0.25

static func get_seasonal_bill_cost(base_cost: int, year: int, weather_id: String, owned_upgrades: Array) -> int:
	var cost := float(base_cost) * get_inflation_multiplier(year)
	if weather_id == "great_freeze":
		cost *= 2.0
	if "home_insulation" in owned_upgrades and (weather_id == "great_freeze" or base_cost >= 30):
		cost *= 0.75
	if "ac_efficiency" in owned_upgrades and (weather_id == "blackout_summer" or base_cost == 22):
		cost *= 0.75
	return int(round(cost))

static func get_seasonal_bill_cost_for_season(base_cost: int, season_id: String, year: int, weather_id: String, owned_upgrades: Array) -> int:
	var cost := float(base_cost) * get_inflation_multiplier(year)
	if weather_id == "great_freeze" and season_id == "winter":
		cost *= 2.0
	if season_id == "winter" and "home_insulation" in owned_upgrades:
		cost *= 0.75
	if season_id == "summer" and "ac_efficiency" in owned_upgrades:
		cost *= 0.75
	return int(round(cost))

static func roll_day_modifiers(year: int, season_id: String, day_in_year: int, rng_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed + year * 1009 + day_in_year * 37
	var enable_dual := year >= 2
	var chef_mod := ""
	var weather := ""

	var chef_pool := ["no_hot_water", "vip_anomaly_night", "strict_inspection", "broken_light"]
	if year >= 2 or (day_in_year >= 10 and rng.randf() < 0.25):
		chef_mod = chef_pool[rng.randi() % chef_pool.size()]

	if year >= 2 and rng.randf() < 0.55:
		match season_id:
			"winter": weather = "great_freeze"
			"summer": weather = "blackout_summer"
			"autumn": weather = "autumn_flu"
			"spring": weather = "spring_flood"
	elif year == 1 and day_in_year in [25, 42, 55, 58, 60]:
		match season_id:
			"winter": weather = "great_freeze"
			"summer": weather = "blackout_summer"
			"autumn": weather = "autumn_flu"
			"spring": weather = "spring_flood"

	return {
		"chef_modifier": chef_mod,
		"extreme_weather": weather,
		"enable_dual_anomaly": enable_dual
	}

## How much harder the kitchen itself gets each endless year. Rates live in data/seasons/seasons.json.
static func get_survival_scaling(year: int) -> Dictionary:
	var cfg := ContentDB.get_endless_survival()
	var extra_years := clampi(year - 1, 0, int(cfg["max_scaled_years"]))
	return {
		"pressure_climb_mult": 1.0 + extra_years * float(cfg["pressure_climb_per_year"]),
		"aggression_mult": 1.0 + extra_years * float(cfg["aggression_per_year"]),
		"noise_sensitivity_mult": 1.0 + extra_years * float(cfg["noise_sensitivity_per_year"]),
		"grace_mult": maxf(float(cfg["min_grace_mult"]), 1.0 - extra_years * float(cfg["grace_loss_per_year"])),
		"anomaly_chance_bonus": extra_years * float(cfg["anomaly_chance_per_year"]),
		"extra_anomalies": 1 if year >= int(cfg["extra_anomaly_from_year"]) else 0
	}
