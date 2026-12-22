extends Node

signal locale_changed(new_locale: String)

const SUPPORTED_LOCALES := ["tr", "en"]
const DOMAINS := ["ui", "anomalies", "story"]

var _current_locale: String = "tr"
var _bundles: Dictionary = {}

func _ready() -> void:
	_load_all_locales()

func _load_all_locales() -> void:
	_bundles.clear()
	for loc in SUPPORTED_LOCALES:
		_bundles[loc] = {}
		for domain in DOMAINS:
			var path := "res://data/locales/%s/%s.json" % [loc, domain]
			_bundles[loc][domain] = _read_json(path)

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("Localization file missing: " + path)
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_error("Invalid JSON in localization file: " + path)
	return {}

func get_locale() -> String:
	return _current_locale

func set_locale(locale: String) -> void:
	var target := locale if locale in SUPPORTED_LOCALES else "tr"
	if target == _current_locale:
		return
	_current_locale = target
	locale_changed.emit(_current_locale)

func toggle_locale() -> void:
	set_locale("en" if _current_locale == "tr" else "tr")

func get_locale_bundle(domain: String, locale: String = "") -> Dictionary:
	var loc := locale if locale in SUPPORTED_LOCALES else _current_locale
	if not _bundles.has(loc):
		_load_all_locales()
	return _bundles.get(loc, {}).get(domain, {})

func tr_key(key: String, vars: Dictionary = {}) -> String:
	if _bundles.is_empty():
		_load_all_locales()
	var ui_curr: Dictionary = _bundles.get(_current_locale, {}).get("ui", {})
	var raw = ui_curr.get(key, null)
	if raw == null:
		var alt := "tr" if _current_locale != "tr" else "en"
		var ui_alt: Dictionary = _bundles.get(alt, {}).get("ui", {})
		raw = ui_alt.get(key, null)
	if raw == null:
		return key
	var result := str(raw)
	for k in vars.keys():
		result = result.replace("{" + str(k) + "}", str(vars[k]))
	return result
