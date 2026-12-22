class_name RoomProp
extends Control
## One prop on a kitchen wall. Position, action and key come from data/shift/wall_layout.json.
## Whatever never moves is part of the wall picture; PropPainter draws the rest on top of it.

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
var _wall_x: float = 0.0
## Top left corner on the wall itself.
var _corner: Vector2 = Vector2.ZERO
var _depth: float = 0.0
var _art: Dictionary = {}

func setup(def: Dictionary, wall_x: float) -> void:
	prop_id = str(def["id"])
	wall = str(def["wall"])
	action = str(def.get("action", ""))
	is_hold = bool(def.get("hold", false))
	key = _key_label(def.get("key", ""))
	name = "%s_%s" % [wall, prop_id]
	var rect: Array = def["rect"]
	_wall_x = wall_x
	_corner = Vector2(float(rect[0]), float(rect[1]))
	position = Vector2(wall_x, 0) + _corner
	size = Vector2(float(rect[2]), float(rect[3]))
	_depth = WallArt.depth(wall, prop_id)
	focus_mode = Control.FOCUS_NONE
	if action == "":
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(_set_hover.bind(true))
		mouse_exited.connect(_set_hover.bind(false))

func is_interactive() -> bool:
	return action != ""

## Keeps the prop on its place in the picture while the player turns.
func set_look(wall_index: int, look: float) -> void:
	position.x = _wall_x + _corner.x + WallBackdrop.slide(wall_index, look, _depth, WallArt.wall_depth(wall))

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

# --- For PropPainter -------------------------------------------------------------------------

## A point on the wall, seen from this prop's own corner.
func to_prop(wall_point: Vector2) -> Vector2:
	return wall_point - _corner

func position_on_wall(point: Vector2) -> Vector2:
	return point + _corner

func spot(spot_name: String) -> Vector2:
	return to_prop(WallArt.spot(wall, spot_name))

## Draws a rendered picture where it belongs, moved by offset and turned around pivot. Nothing
## above clip_top (on the wall) is drawn, so things can slide up behind the shutter housing.
func draw_art(picture_name: String, offset: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE, angle: float = 0.0, pivot: Vector2 = Vector2.ZERO, clip_top: float = -INF) -> void:
	var target := WallArt.rect(picture_name)
	target.position += offset
	var texture := get_art(picture_name)
	var source := Rect2(Vector2.ZERO, texture.get_size())
	var hidden := clip_top - target.position.y
	if hidden > 0.0:
		if hidden >= target.size.y:
			return
		var share := hidden / target.size.y
		source = Rect2(0, source.size.y * share, source.size.x, source.size.y * (1.0 - share))
		target = Rect2(target.position.x, clip_top, target.size.x, target.size.y - hidden)
	target.position = to_prop(target.position)
	if angle != 0.0:
		draw_set_transform(pivot + offset, angle)
		target.position -= pivot + offset
	draw_texture_rect_region(texture, target, source, tint)
	if angle != 0.0:
		draw_set_transform(Vector2.ZERO)

## Draws one cell of a picture that holds several copies, such as the plates on the rack.
func draw_art_cell(picture_name: String, cell: Rect2) -> void:
	var whole := WallArt.rect(picture_name)
	var visible_cell := cell.intersection(whole)
	var texture := get_art(picture_name)
	var scale_to_source := texture.get_size() / whole.size
	draw_texture_rect_region(texture, Rect2(to_prop(visible_cell.position), visible_cell.size),
		Rect2((visible_cell.position - whole.position) * scale_to_source, visible_cell.size * scale_to_source))

func get_art(picture_name: String) -> Texture2D:
	if not _art.has(picture_name):
		_art[picture_name] = WallArt.picture(picture_name)
	return _art[picture_name]

# --- Input -----------------------------------------------------------------------------------

func _set_hover(on: bool) -> void:
	_hover = on
	self_modulate = Color(1.25, 1.2, 1.1) if on else Color.WHITE
	queue_redraw()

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
	PropPainter.paint(self, _state, _time)
	# Whatever hangs on the shutter has slid away with it.
	if tag_text != "" and float(_state.get("open", 0.0)) <= 0.05:
		_draw_tag()

func _draw_tag() -> void:
	var font := ThemeDB.fallback_font
	var value := "[%s] %s" % [key, tag_text] if key != "" else tag_text
	var extent := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE)
	var rect := Rect2(size.x * 0.5 - extent.x * 0.5 - 11.0, size.y - 32.0, extent.x + 22.0, 32.0)
	draw_rect(rect, Color(Ink.DARK, 0.88))
	draw_rect(rect, Ink.CREAM if _hover else Ink.BRASS_DARK, false, 2.0)
	draw_string(font, rect.position + Vector2(11, 23), value, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT_SIZE, Ink.CREAM)

static func _key_label(value: Variant) -> String:
	return str(int(value)) if value is float or value is int else str(value)
