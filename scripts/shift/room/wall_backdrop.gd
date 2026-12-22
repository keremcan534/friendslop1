class_name WallBackdrop
extends Control
## The three walls of the 1933 dishroom, rendered from one 3D room. It only receives state and
## shows it: where the player looks, how bright the lamp is and how far the shutter is open.

const SHADER := preload("res://art/shaders/dishroom_view.gdshader")
## How far near things slide past the wall while turning, in wall widths per unit of depth.
const PARALLAX := 0.15
## The corners between two walls fall into shadow, which hides the change of picture.
const CORNER_WIDTH := 200.0
const CORNER_SHADE := 0.86

var _panels: Array[ShaderMaterial] = []

func setup(walls: Dictionary) -> void:
	for wall in walls:
		var id := str(wall).to_lower()
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("room_tex", WallArt.picture(id + "_room"))
		mat.set_shader_parameter("room_dark_tex", WallArt.picture(id + "_dark"))
		mat.set_shader_parameter("depth_tex", WallArt.picture(id + "_depth"))
		mat.set_shader_parameter("wall_depth", WallArt.wall_depth(wall))
		mat.set_shader_parameter("view_size", Vector2.ONE)
		mat.set_shader_parameter("curve", 0.0)
		# Only the sink wall has a hatch; the others keep it outside the picture.
		var hatch := Rect2(2, 2, 1, 1)
		if wall == "CENTER":
			hatch = WallArt.hatch()
			hatch = Rect2(hatch.position / WallArt.WALL_SIZE, hatch.size / WallArt.WALL_SIZE)
			mat.set_shader_parameter("shutter_tex", WallArt.picture("center_shutter"))
			mat.set_shader_parameter("shutter_dark_tex", WallArt.picture("center_shutter_dark"))
		mat.set_shader_parameter("hatch", Vector4(hatch.position.x, hatch.position.y, hatch.end.x, hatch.end.y))
		_panels.append(mat)

		var panel := ColorRect.new()
		panel.name = str(wall)
		panel.material = mat
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.position.x = float(walls[wall]["pan_x"])
		panel.size = WallArt.WALL_SIZE
		add_child(panel)

	var shade := _new_corner_shade()
	for i in range(walls.size() + 1):
		var corner := TextureRect.new()
		corner.name = "Corner%d" % i
		corner.texture = shade
		corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		corner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		corner.position.x = WallArt.WALL_SIZE.x * float(i) - CORNER_WIDTH
		corner.size = Vector2(CORNER_WIDTH * 2.0, WallArt.WALL_SIZE.y)
		add_child(corner)

static func _new_corner_shade() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray([Color(Ink.DARK, 0.0), Color(Ink.DARK, CORNER_SHADE), Color(Ink.DARK, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 1
	return texture

## How far the view has turned away from each wall: 0 when it is straight ahead.
static func turn_from(wall_index: int, look: float) -> float:
	return look + 1.0 - float(wall_index)

## Sideways slide of something at this depth, in pixels, while the player turns.
static func slide(wall_index: int, look: float, depth: float, wall_depth: float) -> float:
	return -turn_from(wall_index, look) * PARALLAX * (depth - wall_depth) * WallArt.WALL_SIZE.x

## -1 looks at the left wall, 0 at the sink, 1 at the right wall.
func set_look(look: float) -> void:
	for i in range(_panels.size()):
		_panels[i].set_shader_parameter("eye_shift", Vector2(turn_from(i, look) * PARALLAX, 0.0))

## 1 is fully lit, 0 is lamp off.
func set_lamp(level: float) -> void:
	for mat in _panels:
		mat.set_shader_parameter("lamp", level)

## open: 0 closed, 1 fully open. rattle: how hard something shakes it, 0 to 1.
func set_shutter(open: float, rattle: float, time: float) -> void:
	for mat in _panels:
		mat.set_shader_parameter("shutter", 1.0 - open)
		mat.set_shader_parameter("rattle", Vector2(sin(time * 62.0) * 0.007, sin(time * 47.0) * 0.006) * rattle)
