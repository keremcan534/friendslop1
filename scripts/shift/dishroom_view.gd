class_name DishroomView
extends Control

## The 1933 dishroom, pre-rendered in Blender (tools/blender/build_dishroom.py) and shown
## as a room the player can look around in. It only draws the room and reports which prop
## was pressed; game rules belong to whoever owns this scene.

## A named prop from layout.json was clicked or tapped.
signal prop_pressed(prop_id: String)
## The shutter finished moving.
signal shutter_moved(closed: bool)

const ASSET_DIR := "res://art/backgrounds/dishroom/"
const EDGE_ZONE := 0.24
const PAN_SPEED := 2.4
const TAP_SLOP := 14.0

## Distance the player's head moves sideways at full look, in metres.
@export_range(0.0, 0.3) var head_shift: float = 0.11
## Part of the picture height that is visible. The rest is spare room for the sway.
@export_range(0.7, 1.0) var zoom: float = 0.93
## How restless the lamp is. 0 is steady.
@export_range(0.0, 1.0) var flicker: float = 0.25
## Turn off to drive the view only through look_to().
@export var player_can_look: bool = true

@onready var _room: ColorRect = $Room

var look: float = 0.0

var _look_target: float = 0.0
var _layout: Dictionary = {}
var _mat: ShaderMaterial
var _depth: Image
var _shutter: float = 1.0
var _shutter_closed: bool = true
var _shutter_tween: Tween
var _lamp_on: bool = true
var _lamp_level: float = 1.0
var _dip_left: float = 0.0
var _next_dip: float = 3.0
var _time: float = 0.0
var _shake: float = 0.0
var _mouse_inside: bool = false
var _press_pos: Vector2 = Vector2.INF
var _dragged: bool = false
var _view_center: Vector2 = Vector2(0.5, 0.5)
var _view_size: Vector2 = Vector2(0.72, 0.93)
var _eye_shift: Vector2 = Vector2.ZERO

func _ready() -> void:
	_layout = JSON.parse_string(FileAccess.get_file_as_string(ASSET_DIR + "layout.json"))
	_mat = _room.material as ShaderMaterial
	_depth = (_mat.get_shader_parameter("depth_tex") as Texture2D).get_image()
	if _depth.is_compressed():
		_depth.decompress()
	var h: Array = _layout["shutter"]
	_mat.set_shader_parameter("hatch", Vector4(h[0], h[1], h[2], h[3]))
	mouse_exited.connect(func(): _mouse_inside = false)
	_update_view()
	if get_tree().current_scene == self:
		prop_pressed.connect(_on_preview_prop_pressed)

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	_time += delta
	if player_can_look:
		_look_target = clampf(_look_target + _get_pan_input() * PAN_SPEED * delta, -1.0, 1.0)
	look = lerpf(look, _look_target, 1.0 - exp(-9.0 * delta))
	_shake = maxf(0.0, _shake - delta * 3.5)
	_advance_lamp(delta)
	_update_view()

# --- Control from the game ---------------------------------------------------

## -1 is the doorway, 0 the sink, 1 the shelves.
func look_to(value: float, instant: bool = false) -> void:
	_look_target = clampf(value, -1.0, 1.0)
	if instant:
		look = _look_target
		_update_view()

func get_look_target() -> float:
	return _look_target

func is_shutter_closed() -> bool:
	return _shutter_closed

func set_shutter(closed: bool, instant: bool = false) -> void:
	_shutter_closed = closed
	if _shutter_tween != null:
		_shutter_tween.kill()
		_shutter_tween = null
	var goal := 1.0 if closed else 0.0
	if instant or not is_inside_tree():
		_set_shutter_amount(goal)
		shutter_moved.emit(closed)
		return
	_shutter_tween = create_tween()
	if closed:
		# Drops under its own weight, hits the sill and rattles once
		_shutter_tween.tween_method(_set_shutter_amount, _shutter, 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_shutter_tween.tween_callback(func():
			_shake = 1.0
			_dip_left = 0.12)
		_shutter_tween.tween_method(_set_shutter_amount, 1.0, 0.965, 0.05)
		_shutter_tween.tween_method(_set_shutter_amount, 0.965, 1.0, 0.06)
	else:
		_shutter_tween.tween_method(_set_shutter_amount, _shutter, 0.0, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_shutter_tween.tween_callback(func(): shutter_moved.emit(closed))

func is_lamp_on() -> bool:
	return _lamp_on

func set_lamp(on: bool) -> void:
	_lamp_on = on

## Prop ids and their boxes in the picture (0..1).
func get_props() -> Dictionary:
	return _layout.get("props", {})

## The prop under a point of this control, or "" when there is none.
func prop_at(local_pos: Vector2) -> String:
	var p := screen_to_picture(local_pos)
	if _in_box(p, _layout["shutter"]):
		return "shutter"
	var best := ""
	var best_area := INF
	for id in get_props():
		var b: Array = get_props()[id]
		var area := (float(b[2]) - float(b[0])) * (float(b[3]) - float(b[1]))
		if _in_box(p, b) and area < best_area:
			best = id
			best_area = area
	return best

## Same mapping as the shader, so taps land on what the player sees.
func screen_to_picture(local_pos: Vector2) -> Vector2:
	var c := local_pos / size - Vector2(0.5, 0.5)
	c.y *= 1.0 - float(_mat.get_shader_parameter("curve")) * 4.0 * c.x * c.x
	var p := _view_center + c * _view_size
	var q := p
	for i in range(4):
		q = p + _eye_shift * (_depth_at(q) - float(_mat.get_shader_parameter("wall_depth")))
	return q

# --- Input --------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	# Touches also arrive as emulated mouse events, so drags and taps are handled once here.
	var from_touch := event.device == InputEvent.DEVICE_ID_EMULATION
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_pos = event.position
			_dragged = false
		elif _press_pos != Vector2.INF:
			var id := prop_at(event.position)
			if not _dragged and id != "":
				prop_pressed.emit(id)
			_press_pos = Vector2.INF
	elif event is InputEventMouseMotion:
		_mouse_inside = not from_touch
		if from_touch and _press_pos != Vector2.INF:
			if event.position.distance_to(_press_pos) > TAP_SLOP:
				_dragged = true
			if _dragged and player_can_look:
				_look_target = clampf(_look_target - event.relative.x / size.x * 2.6, -1.0, 1.0)

func _get_pan_input() -> float:
	var dir := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		dir -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		dir += 1.0
	if dir == 0.0 and _mouse_inside and size.x > 0.0:
		dir = edge_pan(get_local_mouse_position().x / size.x)
	return dir

## 0 in the middle of the screen, rising to -1 and 1 at the edges.
static func edge_pan(x: float) -> float:
	if x < EDGE_ZONE:
		return -clampf((EDGE_ZONE - x) / EDGE_ZONE, 0.0, 1.0)
	return clampf((x - 1.0 + EDGE_ZONE) / EDGE_ZONE, 0.0, 1.0)

# --- Drawing ------------------------------------------------------------------

func _update_view() -> void:
	if _mat == null or size.x <= 0.0 or size.y <= 0.0:
		return
	var pic: Array = _layout["size"]
	var fit := (size.x / size.y) / (float(pic[0]) / float(pic[1]))
	_view_size = Vector2(zoom * fit, zoom)
	if _view_size.x > zoom:
		# Screens wider than the picture lose some height instead of showing its edge
		_view_size *= zoom / _view_size.x
	# 0.4689 is the camera's focal length in picture widths
	_eye_shift = Vector2(look * head_shift * 0.4689, 0.0)
	var margin := Vector2(0.024, 0.004)
	var span := ((Vector2.ONE - _view_size) * 0.5 - margin).max(Vector2.ZERO)
	var sway := Vector2(sin(_time * 0.43) * 0.0010, sin(_time * 0.71) * 0.0022)
	sway.y += sin(_time * 71.0) * _shake * _shake * 0.006
	_view_center = Vector2(0.5 + look * span.x, 0.5) + sway.clamp(-Vector2.ONE * 0.012, Vector2.ONE * 0.012)
	_mat.set_shader_parameter("view_size", _view_size)
	_mat.set_shader_parameter("view_center", _view_center)
	_mat.set_shader_parameter("eye_shift", _eye_shift)
	_mat.set_shader_parameter("lamp", _lamp_level)

func _advance_lamp(delta: float) -> void:
	_next_dip -= delta
	if _next_dip <= 0.0:
		_dip_left = randf_range(0.04, 0.16)
		# Dips come in short bursts with long quiet gaps between them
		_next_dip = randf_range(0.08, 0.3) if randf() < 0.55 else randf_range(3.0, 9.0)
	_dip_left = maxf(0.0, _dip_left - delta)
	var level := 1.0 if _lamp_on else 0.0
	if _lamp_on:
		level -= flicker * 0.08 * (0.5 + 0.5 * sin(_time * 31.0))
		if _dip_left > 0.0:
			level -= flicker * 1.6
	_lamp_level = lerpf(_lamp_level, clampf(level, 0.0, 1.0), 1.0 - exp(-30.0 * delta))

func _set_shutter_amount(value: float) -> void:
	_shutter = value
	if _mat != null:
		_mat.set_shader_parameter("shutter", value)

func _depth_at(p: Vector2) -> float:
	var s := _depth.get_size()
	return _depth.get_pixel(clampi(int(p.x * s.x), 0, s.x - 1), clampi(int(p.y * s.y), 0, s.y - 1)).r

func _in_box(p: Vector2, b: Array) -> bool:
	return p.x >= b[0] and p.y >= b[1] and p.x <= b[2] and p.y <= b[3]

# Only when this scene is run on its own (F6): the bell drops or lifts the shutter, the
# junction box switches the lamp.
func _on_preview_prop_pressed(prop_id: String) -> void:
	match prop_id:
		"bell", "shutter":
			AudioManager.play_sfx("bell" if _shutter_closed else "shutter_slam")
			set_shutter(not _shutter_closed)
		"junction_box":
			AudioManager.play_sfx("ui_click")
			set_lamp(not _lamp_on)
