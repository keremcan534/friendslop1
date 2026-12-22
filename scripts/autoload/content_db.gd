extends Node

var _seasons_data: Dictionary = {}
var _anomalies_data: Dictionary = {}
var _family_data: Dictionary = {}
var _modifiers_data: Dictionary = {}
var _shift_config: Dictionary = {}
var _shift_cues: Dictionary = {}
var _wall_layout: Dictionary = {}
var _shutter_threats: Array[Dictionary] = []

const SHUTTER_THREAT_DIR := "res://data/shutter_threats"

func _ready() -> void:
	reload_all()

func reload_all() -> void:
	_seasons_data = _load_json("res://data/seasons/seasons.json")
	_anomalies_data = _load_json("res://data/anomalies/anomalies.json")
	_family_data = _load_json("res://data/family/family.json")
	_modifiers_data = _load_json("res://data/modifiers/modifiers.json")
	_shift_config = _load_json("res://data/shift/shift_config.json")
	_shift_cues = _load_json("res://data/shift/cues.json")
	_wall_layout = _load_json("res://data/shift/wall_layout.json")
	_shutter_threats = _load_json_folder(SHUTTER_THREAT_DIR)

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("ContentDB missing file: " + path)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("ContentDB invalid JSON: " + path)
	return {}

## One definition per file, in file name order, so a new monster is just a new JSON file.
func _load_json_folder(folder: String) -> Array[Dictionary]:
	var names: Array[String] = []
	for entry in ResourceLoader.list_directory(folder):
		if str(entry).ends_with(".json"):
			names.append(str(entry))
	names.sort()
	var out: Array[Dictionary] = []
	for file_name in names:
		var def := _load_json(folder + "/" + file_name)
		if not def.is_empty():
			out.append(def)
	return out

func get_season_for_day(day_in_year: int) -> Dictionary:
	var clamped := clampi(day_in_year, 1, 60)
	var seasons: Array = _seasons_data.get("seasons", [])
	for s in seasons:
		if clamped >= int(s.get("start_day", 1)) and clamped <= int(s.get("end_day", 15)):
			return s
	return seasons[0] if not seasons.is_empty() else {}

func get_season_by_id(season_id: String) -> Dictionary:
	for s in _seasons_data.get("seasons", []):
		if str(s.get("id", "")) == season_id:
			return s
	return get_season_for_day(1)

func get_all_anomalies() -> Array:
	return _anomalies_data.get("anomalies", [])

func get_anomaly_def(anomaly_id: String) -> Dictionary:
	for a in get_all_anomalies():
		if str(a.get("id", "")) == anomaly_id:
			return a
	return {}

func _alt_locale(locale: String) -> String:
	var active := locale if locale != "" else LocalizationService.get_locale()
	return "en" if active == "tr" else "tr"

func get_riddle_pool(locale: String = "") -> Array:
	var bundle: Dictionary = LocalizationService.get_locale_bundle("anomalies", locale)
	var list = bundle.get("riddles", [])
	if list is Array and not list.is_empty():
		return list
	return LocalizationService.get_locale_bundle("anomalies", _alt_locale(locale)).get("riddles", [])

func get_chat_script(anomaly_id: String, locale: String = "") -> Dictionary:
	var bundle: Dictionary = LocalizationService.get_locale_bundle("anomalies", locale)
	var chats: Dictionary = bundle.get("chats", {})
	if chats.has(anomaly_id):
		return chats[anomaly_id]
	return LocalizationService.get_locale_bundle("anomalies", _alt_locale(locale)).get("chats", {}).get(anomaly_id, {})

func get_genie_data(locale: String = "") -> Dictionary:
	var bundle: Dictionary = LocalizationService.get_locale_bundle("anomalies", locale)
	var genie: Dictionary = bundle.get("genie", {})
	if not genie.is_empty():
		return genie
	return LocalizationService.get_locale_bundle("anomalies", _alt_locale(locale)).get("genie", {})

func get_genie_wishes(locale: String = "") -> Array:
	return get_genie_data(locale).get("wishes", [])

func get_anomaly_display_name(anomaly_id: String, locale: String = "") -> String:
	var names: Dictionary = LocalizationService.get_locale_bundle("anomalies", locale).get("names", {})
	if names.has(anomaly_id):
		return str(names[anomaly_id])
	var alt_names: Dictionary = LocalizationService.get_locale_bundle("anomalies", _alt_locale(locale)).get("names", {})
	if alt_names.has(anomaly_id):
		return str(alt_names[anomaly_id])
	return anomaly_id

func get_family_config() -> Dictionary:
	return _family_data

func get_family_profiles() -> Array:
	return _family_data.get("members", [])

func get_upgrades() -> Array:
	return _modifiers_data.get("upgrades", [])

func get_upgrade_def(upgrade_id: String) -> Dictionary:
	for u in get_upgrades():
		if str(u.get("id", "")) == upgrade_id:
			return u
	return {}

## Every gameplay number an upgrade changes, whether it uses the single or the multi-effect form.
func get_upgrade_effects(upgrade_id: String) -> Dictionary:
	var def := get_upgrade_def(upgrade_id)
	var effects: Dictionary = def.get("effects", {}).duplicate()
	if def.has("effect"):
		effects[str(def["effect"])] = def["value"]
	return effects

func get_shift_config() -> Dictionary:
	return _shift_config

func get_shift_cue(cue_id: String) -> Dictionary:
	return _shift_cues.get(cue_id, {})

func get_shift_cue_ids() -> Array:
	return _shift_cues.keys()

func get_wall_layout() -> Dictionary:
	return _wall_layout

func get_shutter_threats() -> Array[Dictionary]:
	return _shutter_threats

func get_shutter_threat_def(threat_id: String) -> Dictionary:
	for def in _shutter_threats:
		if str(def.get("id", "")) == threat_id:
			return def
	return {}

func get_endless_survival() -> Dictionary:
	return _seasons_data.get("endless_survival", {})

func get_chef_modifiers() -> Array:
	return _modifiers_data.get("chef_modifiers", [])

func get_chef_modifier_def(modifier_id: String) -> Dictionary:
	for m in get_chef_modifiers():
		if str(m.get("id", "")) == modifier_id:
			return m
	return {}

func get_evening_event(season_id: String, day: int, locale: String = "") -> Dictionary:
	var story: Dictionary = LocalizationService.get_locale_bundle("story", locale)
	var events: Array = story.get("evening_events", {}).get(season_id, [])
	if events.is_empty():
		events = LocalizationService.get_locale_bundle("story", _alt_locale(locale)).get("evening_events", {}).get(season_id, [])
	if events.is_empty():
		return {"id": "fallback_event", "speaker": "spouse", "text": ""}
	return events[(maxi(day, 1) - 1) % events.size()]

func get_shift_note(season_id: String, day: int, locale: String = "") -> Dictionary:
	var story: Dictionary = LocalizationService.get_locale_bundle("story", locale)
	var notes: Array = story.get("shift_notes", {}).get(season_id, [])
	if notes.is_empty():
		notes = LocalizationService.get_locale_bundle("story", _alt_locale(locale)).get("shift_notes", {}).get(season_id, [])
	if notes.is_empty():
		return {}
	for n in notes:
		if str(n.get("id", "")).ends_with("_" + str(day)):
			return n
	if day == 1 or day == 16 or day == 31 or day == 46:
		return notes[0]
	return {}
