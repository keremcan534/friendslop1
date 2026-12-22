class_name BrassDial
extends Control
## Small brass meter with a trembling needle, used for noise and the kitchen shadow.

@export var label_key: String = ""

var _ratio: float = 0.0
var _shown: float = 0.0
var _time: float = 0.0
var _warn_at: float = 0.4
var _critical_at: float = 0.7
var _label: String = ""
var _face: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face = WallArt.picture("right_room")
	refresh_text()

func refresh_text() -> void:
	_label = LocalizationService.tr_key(label_key)
	queue_redraw()

func get_label() -> String:
	return _label

func set_zones(warn_at: float, critical_at: float) -> void:
	_warn_at = warn_at
	_critical_at = critical_at

func set_ratio(value: float) -> void:
	_ratio = clampf(value, 0.0, 1.0)

func _process(delta: float) -> void:
	_time += delta
	var before := _shown
	_shown = lerpf(_shown, _ratio, minf(1.0, delta * 9.0))
	if absf(before - _shown) > 0.0005 or _shown >= _warn_at:
		queue_redraw()

func _draw() -> void:
	var tremble := 0.0 if SettingsService.is_motion_reduced() else sin(_time * 37.0) * 0.018 * _shown
	var center := Vector2(size.x * 0.5, size.x * 0.5)
	PropPainter.dial_face(self, center, size.x * 0.46, _face)
	PropPainter.needle(self, center, size.x * 0.40, _shown + tremble, _warn_at, _critical_at)
	var rect := Rect2(0, size.x * 0.88, size.x, 32)
	draw_rect(rect, Color(Ink.DARK, 0.9))
	draw_rect(rect, Ink.BRASS_DARK, false, 2.0)
	Ink.text(self, rect.get_center(), _label, 18, Ink.CREAM)
