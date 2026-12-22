class_name RoomProp
extends Control
## One prop on a kitchen wall. Position, action and key come from data/shift/wall_layout.json;
## the look comes from art/sprites/<id>/ when it exists, otherwise from PropPainter.

signal pressed(action: String)
signal released(action: String)

const TAG_FONT_SIZE := 21

var prop_id: String = ""
var wall: String = ""
var action: String = ""
var is_hold: bool = false
var key: String = ""
var tag_text: String = ""

var _state: Dictionary = {}
var _time: float = 0.0
var _animated: bool = false
var _down: bool = false
var _hover: bool = false
var _sprite: VisualActor

func setup(def: Dictionary, wall_x: float) -> void:
	prop_id = str(def["id"])
	wall = str(def["wall"])
	action = str(def.get("action", ""))
	is_hold = bool(def.get("hold", false))
	key = _key_label(def.get("key", ""))
	name = "%s_%s" % [wall, prop_id]
	var rect: Array = def["rect"]
	position = Vector2(wall_x + float(rect[0]), float(rect[1]))
	size = Vector2(float(rect[2]), float(rect[3]))
	focus_mode = Control.FOCUS_NONE
	if action == "":
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_set_hover.bind(true))
		mouse_exited.connect(_set_hover.bind(false))
	_try_sprite()

func is_interactive() -> bool:
	return action != ""

## Redraws only when something visible changed, or every frame while the prop is animated.
func update_state(state: Dictionary, animated: bool, time: float) -> void:
	var changed := animated or _animated != animated or state != _state
	_state = state
	_animated = animated
	_time = time
	if changed:
		queue_redraw()

func set_tag(value: String) -> void:
	if tag_text != value:
		tag_text = value
		queue_redraw()

func _try_sprite() -> void:
	if not VisualActor.has_art(prop_id):
		return
	_sprite = preload("res://scenes/actors/visual_actor.tscn").instantiate()
	_sprite.idle_bounce_enabled = false
	_sprite.target_display_size = size
	_sprite.position = size * 0.5
	add_child(_sprite)
	_sprite.set_entity(prop_id)

func _set_hover(on: bool) -> void:
	_hover = on
	self_modulate = Color(1.16, 1.13, 1.06) if on else Color.WHITE

func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton) or event.button_index != MOUSE_BUTTON_LEFT:
		return
	if event.pressed:
		_down = true
		pressed.emit(action)
	elif _down:
		_down = false
		released.emit(action)
	accept_event()

func _draw() -> void:
	if _sprite == null:
		PropPainter.paint(self, prop_id, size, _state, _time)
	# Whatever hangs on the shutter has slid away with it.
	if tag_text != "" and float(_state.get("open", 0.0)) <= 0.05:
		_draw_tag()

func _draw_tag() -> void:
	var font := ThemeDB.fallback_font
	var value := "[%s] %s" % [key, tag_text] if key != "" else tag_text
	var extent := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE)
	var rect := Rect2(size.x * 0.5 - extent.x * 0.5 - 11.0, size.y - 32.0, extent.x + 22.0, 32.0)
	draw_rect(rect, Color(Ink.DARK, 0.88))
	draw_rect(rect, Ink.CREAM if _hover else Ink.BRASS, false, 2.5)
	draw_string(font, rect.position + Vector2(11, 23), value, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, Ink.CREAM)

static func _key_label(value: Variant) -> String:
	return str(int(value)) if value is float or value is int else str(value)
