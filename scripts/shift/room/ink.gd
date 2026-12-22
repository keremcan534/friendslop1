class_name Ink
extends RefCounted
## Shared ink-and-sepia drawing helpers for the placeholder kitchen art. Every function draws on
## the canvas item that is currently inside its own _draw().

const LINE := Color(0.10, 0.08, 0.07)
const DARK := Color(0.07, 0.055, 0.05)
const CREAM := Color(0.93, 0.87, 0.74)
const PAPER := Color(0.86, 0.78, 0.62)
const WOOD := Color(0.50, 0.36, 0.22)
const WOOD_DARK := Color(0.33, 0.23, 0.14)
const STEEL := Color(0.53, 0.51, 0.47)
const STEEL_DARK := Color(0.31, 0.29, 0.27)
const STEEL_LIGHT := Color(0.71, 0.68, 0.61)
const BRASS := Color(0.80, 0.62, 0.29)
const BRASS_DARK := Color(0.52, 0.38, 0.16)
const WARN := Color(0.80, 0.27, 0.16)
const GLOW := Color(1.0, 0.88, 0.58)
const MURK := Color(0.30, 0.30, 0.22)
const STEAM := Color(0.93, 0.92, 0.87)
const SOFT_SPOT := preload("res://art/shaders/soft_spot.tres")

static func box(ci: CanvasItem, rect: Rect2, fill: Color, width: float = 4.0, radius: float = 0.0) -> void:
	if radius <= 0.0:
		ci.draw_rect(rect, fill)
		if width > 0.0:
			ci.draw_rect(rect, LINE, false, width)
		return
	shape(ci, rounded(rect, radius), fill, width)

static func rounded(rect: Rect2, radius: float) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var points := PackedVector2Array()
	var corners := [
		rect.position + Vector2(r, r),
		Vector2(rect.end.x - r, rect.position.y + r),
		rect.end - Vector2(r, r),
		Vector2(rect.position.x + r, rect.end.y - r)
	]
	for c in range(4):
		for step in range(5):
			var angle := PI + PI * 0.5 * (float(c) + float(step) / 4.0)
			points.append(corners[c] + Vector2(cos(angle), sin(angle)) * r)
	return points

static func shape(ci: CanvasItem, points: PackedVector2Array, fill: Color, width: float = 4.0) -> void:
	ci.draw_colored_polygon(points, fill)
	if width > 0.0:
		var outline := points.duplicate()
		outline.append(points[0])
		ci.draw_polyline(outline, LINE, width, true)

static func oval(ci: CanvasItem, center: Vector2, rx: float, ry: float, fill: Color, width: float = 4.0) -> void:
	shape(ci, oval_points(center, rx, ry), fill, width)

static func oval_points(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var steps := clampi(int(maxf(rx, ry) / 6.0), 20, 72)
	for i in range(steps):
		var angle := TAU * float(i) / float(steps)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points

static func line(ci: CanvasItem, from: Vector2, to: Vector2, width: float = 4.0, color: Color = LINE) -> void:
	ci.draw_line(from, to, color, width, true)

static func bolt(ci: CanvasItem, center: Vector2, radius: float = 6.0) -> void:
	oval(ci, center, radius, radius, STEEL_LIGHT, 2.5)
	line(ci, center - Vector2(radius * 0.5, 0), center + Vector2(radius * 0.5, 0), 2.0)

## Soft vertical-to-horizontal shade between two edges of a rectangle.
static func shade(ci: CanvasItem, rect: Rect2, left: float, right: float, color: Color = DARK) -> void:
	var a := Color(color, left)
	var b := Color(color, right)
	ci.draw_polygon(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([a, b, b, a]))

static func shade_down(ci: CanvasItem, rect: Rect2, top: float, bottom: float, color: Color = DARK) -> void:
	var a := Color(color, top)
	var b := Color(color, bottom)
	ci.draw_polygon(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([a, a, b, b]))

## A round spot of light, shadow or steam that fades out towards its edge.
static func soft(ci: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	ci.draw_texture_rect(SOFT_SPOT, Rect2(center - radius, radius * 2.0), false, color)

## Pie-cut cartoon eye.
static func eye(ci: CanvasItem, center: Vector2, radius: float, look: Vector2 = Vector2.ZERO, white: Color = CREAM, squash: float = 1.0) -> void:
	oval(ci, center, radius * 0.8, radius * squash, white, maxf(2.0, radius * 0.1))
	var pupil := center + look * radius * 0.3
	var r := radius * 0.44
	oval(ci, pupil, r, r * minf(1.0, squash * 1.1), LINE, 0.0)
	ci.draw_colored_polygon(PackedVector2Array([pupil, pupil + Vector2(r, -r * 0.85), pupil + Vector2(r * 1.05, -r * 0.05)]), white)

## Rising puffs. amount 0–1 sets how thick they are.
static func steam(ci: CanvasItem, from: Vector2, drift: Vector2, amount: float, time: float, size: float = 26.0) -> void:
	if amount <= 0.02:
		return
	for i in range(6):
		var life := fposmod(time * 0.55 + float(i) / 6.0, 1.0)
		var wobble := sin(time * 2.0 + float(i) * 2.1) * 12.0
		soft(ci, from + drift * life + Vector2(wobble * life, 0), Vector2.ONE * size * (0.8 + life * 2.2), Color(STEAM, amount * 0.75 * (1.0 - life)))

static func sparks(ci: CanvasItem, center: Vector2, time: float, reach: float = 60.0) -> void:
	var burst := fposmod(time * 3.1, 1.0)
	if burst > 0.55:
		return
	for i in range(7):
		var angle := float(i) * 2.4 + floorf(time * 3.1) * 1.7
		var dir := Vector2(cos(angle), sin(angle))
		line(ci, center + dir * reach * burst, center + dir * reach * (burst + 0.35), 3.0, GLOW)

static func text(ci: CanvasItem, center: Vector2, value: String, font_size: int, color: Color = LINE) -> void:
	var font := ThemeDB.fallback_font
	var size := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	ci.draw_string(font, center + Vector2(-size.x * 0.5, size.y * 0.32), value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
