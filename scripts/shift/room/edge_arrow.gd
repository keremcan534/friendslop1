class_name EdgeArrow
extends Button
## Screen-edge button that turns the view. Pulses when a cue comes from that side and carries
## the count of plates waiting on the rack.

@export var direction: int = 1

var _pulse: float = 0.0
var _urgent: bool = false
var _badge: int = 0
var _glint: bool = false
var _time: float = 0.0

func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	flat = true
	text = ""

func pulse(urgent: bool) -> void:
	_pulse = 1.0
	_urgent = urgent
	queue_redraw()

func set_badge(count: int, glint: bool) -> void:
	if count != _badge or glint != _glint:
		_badge = count
		_glint = glint
		queue_redraw()

func set_target(wall_name: String) -> void:
	tooltip_text = wall_name
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 0.42)
		queue_redraw()
	elif _glint:
		queue_redraw()

func _draw() -> void:
	var beat := 0.0
	if _pulse > 0.0:
		beat = _pulse if SettingsService.is_motion_reduced() else _pulse * (0.55 + 0.45 * sin(_time * 11.0))
	var alarm := Ink.WARN if _urgent else Ink.BRASS
	var body := Rect2(Vector2.ZERO, size)
	Ink.box(self, body, Color(Ink.DARK, 0.62).lerp(Color(alarm, 0.95), beat), 0.0, 20.0)
	var outline := Ink.rounded(body.grow(-2), 20.0)
	outline.append(outline[0])
	draw_polyline(outline, Ink.CREAM if is_hovered() else Ink.BRASS, 3.0, true)
	var center := size * Vector2(0.5, 0.42)
	var reach := 24.0 * float(direction)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(reach, 0), center + Vector2(-reach * 0.6, -36), center + Vector2(-reach * 0.6, 36)
	]), Ink.CREAM)
	Ink.text(self, size * Vector2(0.5, 0.80), "A" if direction < 0 else "D", 24, Ink.CREAM)
	if beat > 0.02:
		# A soft glow at the screen edge, readable without sound.
		var edge := 0.0 if direction < 0 else size.x
		draw_circle(Vector2(edge, size.y * 0.42), 130.0, Color(alarm, 0.28 * beat))
	if _badge > 0:
		var at := size * Vector2(0.5, 0.12)
		var radius := 24.0 + (2.5 * sin(_time * 5.0) if _glint else 0.0)
		Ink.oval(self, at, radius, radius, Ink.GLOW if _glint else Ink.CREAM, 3.5)
		Ink.text(self, at, str(_badge), 24, Ink.LINE)
