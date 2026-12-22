class_name PeepholeView
extends Control
## Full-screen look through the shutter peephole. The view narrows, creaks closer and reddens as
## the safe stare time runs out.

const RADIUS_WIDE := 430.0
const RADIUS_NARROW := 235.0
const WINDOW_ART := Rect2(606, 176, 706, 330)

var _controller: KitchenShiftController
var _time: float = 0.0
var _art: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if ResourceLoader.exists(WallBackdrop.KITCHEN_ART):
		_art = load(WallBackdrop.KITCHEN_ART)

func bind(controller: KitchenShiftController) -> void:
	_controller = controller

func refresh(delta: float) -> void:
	_time += delta
	visible = _controller != null and _controller.shutter.is_peeking()
	if visible:
		queue_redraw()

func _draw() -> void:
	var shutter := _controller.shutter
	var stare := shutter.get_stare_ratio()
	var center := size * Vector2(0.5, 0.46)
	if not SettingsService.is_motion_reduced():
		center += Vector2(sin(_time * 41.0), cos(_time * 37.0)) * 9.0 * maxf(0.0, stare - 0.5)
	var radius := lerpf(RADIUS_WIDE, RADIUS_NARROW, stare)
	var lit := _controller.is_light_on()

	draw_circle(center, radius, Color(0.10, 0.085, 0.075))
	if _art != null:
		var window := Rect2(center - Vector2(RADIUS_WIDE * 1.75, RADIUS_WIDE), Vector2(RADIUS_WIDE * 3.5, RADIUS_WIDE * 2.0))
		draw_texture_rect_region(_art, window, WINDOW_ART, Color(1.9, 1.8, 1.6) if lit else Color(0.16, 0.15, 0.16))
	# A pale back wall keeps black silhouettes readable.
	draw_circle(center + Vector2(0, -40), radius * 0.86, Color(Ink.GLOW, 0.17 if lit else 0.0))

	var occupant := shutter.get_occupant()
	# In the dark there is nothing to see, only the sounds tell.
	if occupant != ShutterController.CLEAR and lit:
		var fade := 1.0
		var approach := 1.0 + stare * 0.35 + shutter.get_lunge_ratio() * 0.7
		var at := center + Vector2(0, RADIUS_WIDE * 0.72)
		if shutter.is_departing():
			fade *= 0.45
			approach *= 0.72
		MonsterPainter.silhouette(self, occupant, at, 1.42 * approach, fade, _time)
	# Sill under the hole.
	draw_rect(Rect2(center.x - RADIUS_WIDE, center.y + RADIUS_WIDE * 0.70, RADIUS_WIDE * 2.0, RADIUS_WIDE * 0.4), Color(0.12, 0.09, 0.07))
	draw_circle(center, radius, Color(Ink.STEAM, 0.94 * shutter.fog))
	draw_circle(center, radius, Color(Ink.WARN, 0.30 * maxf(0.0, stare - 0.45)))

	# Everything outside the hole: one very thick ring.
	draw_arc(center, radius + 800.0, 0.0, TAU, 72, Color(0.015, 0.012, 0.012), 1600.0)
	draw_arc(center, radius + 11.0, 0.0, TAU, 72, Ink.BRASS_DARK, 24.0, true)
	draw_arc(center, radius + 2.0, 0.0, TAU, 72, Ink.LINE, 8.0, true)
	draw_arc(center, radius + 34.0, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - stare), 72, Ink.WARN if stare > 0.6 else Ink.CREAM, 9.0, true)

	Ink.text(self, Vector2(size.x * 0.5, size.y - 74.0), _status_text(), 32, Ink.CREAM)

func _status_text() -> String:
	var shutter := _controller.shutter
	if not _controller.is_light_on():
		return LocalizationService.tr_key("peephole.dark")
	if shutter.fog > float(_controller.tuning["shutter"]["reveal_max_fog"]):
		return LocalizationService.tr_key("peephole.fogged")
	if shutter.get_occupant() == ShutterController.CLEAR:
		return LocalizationService.tr_key("peephole.clear")
	if shutter.is_departing():
		return LocalizationService.tr_key("peephole.leaving")
	if not shutter.is_revealed():
		return LocalizationService.tr_key("peephole.looking")
	var id := shutter.get_occupant()
	var text := LocalizationService.tr_key("monster." + id)
	if _controller.tuning["show_counter_hints"]:
		text += " — " + LocalizationService.tr_key("counter_hint." + id)
	return text
