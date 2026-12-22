class_name EconomyCalculator
extends RefCounted

const DEBT_FIRED_THRESHOLD := 120

static func _medicine_unit_cost(owned_upgrades: Array, base_cost: int) -> int:
	var cost := float(base_cost)
	if "medicine_kit" in owned_upgrades:
		cost *= 0.65
	return int(round(cost))

static func compute_night_bill(state_dict: Dictionary, season_def: Dictionary, selections: Dictionary) -> Dictionary:
	var year := int(state_dict.get("year", 1))
	var cash := int(state_dict.get("cash", 0))
	var season_id := str(season_def.get("id", "spring"))
	var owned_upgrades: Array = state_dict.get("owned_upgrades", [])
	var effects: Dictionary = state_dict.get("active_day_effects", {})
	var weather_id := str(effects.get("extreme_weather", ""))
	var infl := EndlessScaler.get_inflation_multiplier(year)

	var rent_cost := int(round(float(season_def.get("base_rent", 18)) * infl))
	var food_full_cost := int(round(float(season_def.get("base_food_full", 22)) * infl))
	var food_half_cost := int(round(float(season_def.get("base_food_half", 11)) * infl))
	var seasonal_cost := EndlessScaler.get_seasonal_bill_cost_for_season(
		int(season_def.get("base_seasonal_bill", 10)),
		season_id,
		year,
		weather_id,
		owned_upgrades
	)
	if bool(effects.get("erase_seasonal_bill", false)):
		seasonal_cost = 0

	var fam_cfg := ContentDB.get_family_config()
	var med_unit := _medicine_unit_cost(owned_upgrades, int(fam_cfg.get("medicine_cost", 16)))
	var hosp_daily := int(fam_cfg.get("hospitalized_daily_fee", 14))

	var shift_summary: Dictionary = state_dict.get("last_shift_summary", {})
	var hospital_fine := int(shift_summary.get("hospital_fine", 0)) if bool(shift_summary.get("jumpscared", false)) else 0

	var hospitalized_count := 0
	var family: Dictionary = state_dict.get("family", {})
	for member_id in family.keys():
		if str(family[member_id].get("status", "ok")) == "hospitalized":
			hospitalized_count += 1
	var hospital_upkeep := hospitalized_count * hosp_daily

	var chosen_cost := 0
	if bool(selections.get("pay_rent", false)):
		chosen_cost += rent_cost
	var food_tier := str(selections.get("food_tier", "none"))
	if food_tier == "full":
		chosen_cost += food_full_cost
	elif food_tier == "half":
		chosen_cost += food_half_cost
	if bool(selections.get("pay_seasonal", false)):
		chosen_cost += seasonal_cost

	var med_targets: Array = selections.get("medicine_targets", [])
	var med_cost := med_targets.size() * med_unit
	chosen_cost += med_cost

	var mandatory_deduction := hospital_fine + hospital_upkeep
	var available_for_choices := maxi(0, cash - mandatory_deduction)
	var debt_added := maxi(0, mandatory_deduction - cash)
	var can_afford := chosen_cost <= available_for_choices
	var net_cash_after := available_for_choices - chosen_cost

	return {
		"rent_cost": rent_cost,
		"food_full_cost": food_full_cost,
		"food_half_cost": food_half_cost,
		"seasonal_cost": seasonal_cost,
		"medicine_unit_cost": med_unit,
		"medicine_cost": med_cost,
		"hospital_fine": hospital_fine,
		"hospital_upkeep": hospital_upkeep,
		"total_cost": chosen_cost,
		"available_for_choices": available_for_choices,
		"net_cash_after": net_cash_after,
		"can_afford": can_afford,
		"debt_added": debt_added
	}

static func apply_evening_resolution(state: Node, selections: Dictionary) -> Dictionary:
	var season_def := ContentDB.get_season_for_day(state.day_in_year)
	var bill := compute_night_bill(state.to_dict(), season_def, selections)
	if not bool(bill["can_afford"]):
		return {"ok": false, "error": "cannot_afford", "bill": bill, "game_over_reason": ""}

	state.cash = maxi(0, int(bill["net_cash_after"]))
	state.debt += int(bill["debt_added"])
	if not bool(selections.get("pay_rent", false)):
		state.debt += int(bill["rent_cost"])

	var shift_summary: Dictionary = state.last_shift_summary
	if bool(shift_summary.get("jumpscared", false)):
		state.consecutive_failed_shifts += 1
	elif int(shift_summary.get("dishes_washed", 0)) + int(shift_summary.get("anomalies_resolved", 0)) >= 1:
		state.consecutive_failed_shifts = 0

	var food_tier := str(selections.get("food_tier", "none"))
	var pay_seasonal := bool(selections.get("pay_seasonal", false)) or bool(state.active_day_effects.get("erase_seasonal_bill", false))
	var med_targets: Array = selections.get("medicine_targets", [])
	var weather_id := str(state.active_day_effects.get("extreme_weather", ""))
	var season_id := str(season_def.get("id", "spring"))

	var critical_members := 0
	for member_id in state.family.keys():
		var m: Dictionary = state.family[member_id]
		var health := int(m.get("health", 80))
		var morale := int(m.get("morale", 75))
		var hunger := int(m.get("hunger", 0))
		var status := str(m.get("status", "ok"))

		# Food effects
		if food_tier == "full":
			hunger = maxi(0, hunger - 25)
			morale = mini(100, morale + 4)
		elif food_tier == "half":
			hunger = mini(100, hunger + 10)
			health -= 3
			morale -= 4
		else:
			hunger = mini(100, hunger + 30)
			health -= 16
			morale -= 14

		# Seasonal heating/AC neglect
		if not pay_seasonal:
			var env_hit := 10
			if season_id == "winter":
				env_hit = 20 if weather_id != "great_freeze" else 30
			elif season_id == "summer":
				env_hit = 14
			elif season_id == "autumn" and weather_id == "autumn_flu":
				env_hit = 18
			health -= env_hit
			morale -= 10

		# Individual medicine triage
		if member_id in med_targets:
			health = mini(100, health + 35)
			morale = mini(100, morale + 10)
			if status == "hospitalized" and health >= 30:
				status = "sick"

		health = clampi(health, 0, 100)
		morale = clampi(morale, 0, 100)

		# Zero graphic deaths: health 0 -> hospitalized
		if health <= 0:
			health = 0
			status = "hospitalized"
		elif status == "hospitalized":
			if health >= 30:
				status = "sick"
		elif health < 50:
			status = "sick"
		else:
			status = "ok"

		m["health"] = health
		m["morale"] = morale
		m["hunger"] = hunger
		m["status"] = status
		state.family[member_id] = m

		if status == "hospitalized" or status == "departed":
			critical_members += 1

	var game_over_reason := ""
	if critical_members >= 2:
		game_over_reason = "family_collapsed"
	elif state.consecutive_failed_shifts >= 3 or state.debt >= DEBT_FIRED_THRESHOLD:
		game_over_reason = "fired"

	return {
		"ok": true,
		"bill": bill,
		"game_over_reason": game_over_reason
	}
