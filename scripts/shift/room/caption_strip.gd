class_name CaptionStrip
extends PanelContainer
## Silent-film style strip with directional cue captions, e.g. "[RIGHT] Vent scratching...".
## Hidden entirely when captions are switched off in the settings.

const MAX_LINES := 2

var _label: Label
## Newest last: {"id", "text", "left", "urgent"}.
var _lines: Array[Dictionary] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.04, 0.035, 0.92)
	style.border_color = Ink.CREAM
	style.set_border_width_all(3)
	style.set_content_margin_all(10)
	style.content_margin_left = 26
	style.content_margin_right = 26
	add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 25)
	_label.add_theme_color_override("font_color", Ink.CREAM)
	add_child(_label)
	visible = false

func show_cue(cue_id: String, wall: String, text: String, seconds: float, urgent: bool) -> void:
	if not SettingsService.are_captions_enabled():
		return
	for line in _lines:
		if line["id"] == cue_id:
			_lines.erase(line)
			break
	_lines.append({"id": cue_id, "left": seconds, "urgent": urgent,
		"text": "[%s] %s" % [LocalizationService.tr_key("caption.side." + wall), text]})
	while _lines.size() > MAX_LINES:
		_drop_least_important()
	_rebuild()

func clear() -> void:
	_lines.clear()
	_rebuild()

func get_text() -> String:
	return _label.text if visible else ""

func advance(delta: float) -> void:
	if _lines.is_empty():
		return
	if not SettingsService.are_captions_enabled():
		clear()
		return
	var before := _lines.size()
	for line in _lines:
		line["left"] = float(line["left"]) - delta
	_lines = _lines.filter(_is_alive)
	if _lines.size() != before:
		_rebuild()

func _is_alive(line: Dictionary) -> bool:
	return float(line["left"]) > 0.0

func _drop_least_important() -> void:
	# The line just added always stays; an older calm line goes before an older urgent one.
	for i in range(_lines.size() - 1):
		if not bool(_lines[i]["urgent"]):
			_lines.remove_at(i)
			return
	_lines.remove_at(0)

func _rebuild() -> void:
	visible = not _lines.is_empty()
	var parts: Array[String] = []
	for line in _lines:
		parts.append(str(line["text"]))
	_label.text = "\n".join(parts)
	reset_size()
	position.x = (1920.0 - size.x) * 0.5
