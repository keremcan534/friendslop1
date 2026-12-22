extends Node
## Player preferences. Kept in their own file, apart from the run saves, so changing a setting
## can never touch a snapshot and clearing a save never resets the settings.

signal changed(key: String, value: Variant)

const DEFAULTS := {"captions_enabled": true, "reduced_motion": false}
const SECTION := "accessibility"

## Tests point this at their own file.
var settings_path: String = "user://settings.cfg"

var _values: Dictionary = DEFAULTS.duplicate()

func _ready() -> void:
	load_settings()

func load_settings() -> void:
	_values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(settings_path) != OK:
		return
	for key in DEFAULTS:
		var value = file.get_value(SECTION, key, DEFAULTS[key])
		if typeof(value) == typeof(DEFAULTS[key]):
			_values[key] = value

func get_value(key: String) -> Variant:
	return _values.get(key)

func set_value(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key) or typeof(value) != typeof(DEFAULTS[key]) or _values[key] == value:
		return
	_values[key] = value
	_save()
	changed.emit(key, value)

func toggle(key: String) -> void:
	set_value(key, not bool(get_value(key)))

func are_captions_enabled() -> bool:
	return bool(_values["captions_enabled"])

func is_motion_reduced() -> bool:
	return bool(_values["reduced_motion"])

func _save() -> void:
	var file := ConfigFile.new()
	for key in _values:
		file.set_value(SECTION, key, _values[key])
	var err := file.save(settings_path)
	if err != OK:
		push_warning("Could not write settings: %s" % error_string(err))
