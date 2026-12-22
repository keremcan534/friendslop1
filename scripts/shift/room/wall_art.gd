class_name WallArt
extends RefCounted
## The pictures rendered by tools/blender/build_shift_walls.py and where they belong. Every
## position is in pixels on its own 1920 x 1080 wall.

const DIR := "res://art/backgrounds/shift_walls/"
const WALL_SIZE := Vector2(1920, 1080)

static var _layout: Dictionary = {}

static func get_layout() -> Dictionary:
	if _layout.is_empty():
		_layout = JSON.parse_string(FileAccess.get_file_as_string(DIR + "layout.json"))
	return _layout

static func picture(picture_name: String) -> Texture2D:
	return load(DIR + picture_name + ".png") as Texture2D

static func rect(picture_name: String) -> Rect2:
	return to_rect(get_layout()["pictures"][picture_name]["rect"])

## 1 / distance of a prop from the player in metres; bigger means closer. Props that are part of
## the wall itself have the wall's own distance.
static func depth(wall: String, prop_id: String) -> float:
	var entry: Dictionary = get_layout()["pictures"].get("%s_%s" % [wall.to_lower(), prop_id], {})
	return float(entry.get("depth", wall_depth(wall)))

static func wall_depth(wall: String) -> float:
	return float(_wall(wall)["depth"])

static func hatch() -> Rect2:
	return to_rect(_wall("CENTER")["hatch"])

## A named point on a wall, such as the middle of the valve.
static func spot(wall: String, spot_name: String) -> Vector2:
	var values: Array = _wall(wall)["spots"][spot_name]
	return Vector2(values[0], values[1])

static func spot_rect(wall: String, spot_name: String) -> Rect2:
	return to_rect(_wall(wall)["spots"][spot_name])

static func spot_radius(wall: String, spot_name: String) -> float:
	return float(_wall(wall)["spots"][spot_name][2])

static func spot_points(wall: String, spot_name: String) -> PackedVector2Array:
	var values: Array = _wall(wall)["spots"][spot_name]
	var points := PackedVector2Array()
	for i in range(0, values.size(), 2):
		points.append(Vector2(values[i], values[i + 1]))
	return points

static func _wall(wall: String) -> Dictionary:
	return get_layout()["walls"][wall.to_lower()]

static func to_rect(corners: Array) -> Rect2:
	var from := Vector2(corners[0], corners[1])
	return Rect2(from, Vector2(corners[2], corners[3]) - from)
