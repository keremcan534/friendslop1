class_name WallBackdrop
extends Control
## Placeholder picture of the three walls. It only receives state and draws: the final art can
## replace this one node as long as it offers the same three setters.

const KITCHEN_ART := "res://art/backgrounds/kitchen_bg.png"
## Clean plaster-and-tile strips of the painted kitchen, reused to dress the side walls.
## (first x, width) in the source picture.
const WALL_STRIPS := [Vector2(256, 248), Vector2(1416, 224)]
## Neighbouring strips fade into each other over this many pixels, so no seam shows.
const STRIP_BLEND := 90.0
const TILE_TOP := 358.0
const TILE_REPEAT := 129.0
const FLOOR_Y := 930.0

var look_ratio: float = 0.0
var lamp_on: bool = true
var shutter_open: float = 0.0

var _art: Texture2D
var _walls: Dictionary = {}

func setup(walls: Dictionary) -> void:
	_walls = walls
	if ResourceLoader.exists(KITCHEN_ART):
		_art = load(KITCHEN_ART)
	queue_redraw()

## -1 looks at the left wall, 0 at the sink, 1 at the right wall.
func set_look(ratio: float) -> void:
	look_ratio = ratio

func set_lamp(on: bool) -> void:
	lamp_on = on

## 0 closed, 1 fully open.
func set_shutter(open_ratio: float) -> void:
	shutter_open = open_ratio

func _draw() -> void:
	for wall in _walls:
		var x := float(_walls[wall]["pan_x"])
		if wall == "CENTER":
			_draw_center(x)
		else:
			_draw_side(x, wall == "LEFT")

func _draw_center(x: float) -> void:
	var rect := Rect2(x, 0, 1920, 1080)
	if _art != null:
		draw_texture_rect(_art, rect, false)
	else:
		draw_rect(rect, Ink.PAPER)

func _draw_side(x: float, is_left: bool) -> void:
	draw_rect(Rect2(x, 0, 1920, 1080), Ink.PAPER.darkened(0.2))
	if _art != null:
		_draw_wall_strips(x)
	# Light falls off away from the sink, so each side wall is darkest at its far end.
	Ink.shade(self, Rect2(x, 0, 1920, FLOOR_Y), 0.55 if is_left else 0.12, 0.12 if is_left else 0.55)
	Ink.shade_down(self, Rect2(x, 0, 1920, 260), 0.42, 0.0)
	_draw_floor(x)
	var seam := x + (1920.0 if is_left else 0.0)
	draw_line(Vector2(seam, 0), Vector2(seam, FLOOR_Y), Ink.LINE, 7.0)

func _draw_wall_strips(x: float) -> void:
	var order := [0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1]
	var at := x
	for i in range(order.size()):
		if at >= x + 1920.0:
			return
		var strip: Vector2 = WALL_STRIPS[order[i]]
		var width := minf(strip.y, x + 1920.0 - at)
		var flipped := i % 4 >= 2
		var upper := TILE_TOP + TILE_REPEAT
		_draw_strip_part(at, width, 0.0, upper, strip, 0.0, flipped, i > 0)
		var y := upper
		while y < FLOOR_Y:
			var height := minf(TILE_REPEAT, FLOOR_Y - y)
			_draw_strip_part(at, width, y, height, strip, TILE_TOP, flipped, i > 0)
			y += height
		at += strip.y - STRIP_BLEND

## One textured quad whose left edge fades in over the strip before it.
func _draw_strip_part(at: float, width: float, y: float, height: float, strip: Vector2, source_y: float, flipped: bool, blend: bool) -> void:
	var fade := minf(STRIP_BLEND, width) if blend else 0.0
	var columns := [0.0, fade, width]
	var clear := Color(1, 1, 1, 0) if blend else Color.WHITE
	var picture := _art.get_size()
	var top := PackedVector2Array()
	var top_uv := PackedVector2Array()
	for offset in columns:
		var source_x: float = strip.x + (strip.y - offset if flipped else offset)
		top.append(Vector2(at + offset, y))
		top_uv.append(Vector2(source_x, source_y) / picture)
	for k in range(2):
		if columns[k + 1] - columns[k] < 1.0:
			continue
		var tint := clear if k == 0 else Color.WHITE
		var down := Vector2(0, height)
		var down_uv := Vector2(0, height / picture.y)
		draw_polygon(
			PackedVector2Array([top[k], top[k + 1], top[k + 1] + down, top[k] + down]),
			PackedColorArray([tint, Color.WHITE, Color.WHITE, tint]),
			PackedVector2Array([top_uv[k], top_uv[k + 1], top_uv[k + 1] + down_uv, top_uv[k] + down_uv]), _art)

func _draw_floor(x: float) -> void:
	draw_rect(Rect2(x, FLOOR_Y, 1920, 1080 - FLOOR_Y), Ink.WOOD_DARK)
	for i in range(1, 4):
		var y := FLOOR_Y + 12.0 + pow(float(i), 1.5) * 17.0
		draw_line(Vector2(x, y), Vector2(x + 1920, y), Color(Ink.LINE, 0.7), 3.0)
	for i in range(-8, 9):
		var top := x + 960.0 + float(i) * 150.0
		draw_line(Vector2(top, FLOOR_Y), Vector2(x + 960.0 + float(i) * 215.0, 1080), Color(Ink.LINE, 0.55), 3.0)
	draw_rect(Rect2(x, FLOOR_Y - 22, 1920, 26), Ink.WOOD)
	draw_rect(Rect2(x, FLOOR_Y - 22, 1920, 26), Ink.LINE, false, 4.0)
	Ink.shade_down(self, Rect2(x, FLOOR_Y, 1920, 1080 - FLOOR_Y), 0.0, 0.5)
