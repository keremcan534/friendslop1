extends Node2D

signal cleaned(wage: int)
signal scrub_progress_changed(ratio: float)
## Sponge travel over the plate since the last movement, before it cleans anything.
signal scrub_moved(distance: float, seconds: float)

const GRID_SIZE := 4
const CELL_SPAN := 50.0
const GRAB_RADIUS := 165.0
const STROKE_STRENGTH := 0.38
## Fast drags skip far between events; fill the gap in short hops so no grime is jumped over.
const HOP_LENGTH := 22.0

@onready var _visual: VisualActor = $VisualActor

var accepts_input: bool = true
## Sponge travel that counts as one full stroke.
var stroke_length: float = 60.0

var _base_wage: int = 5
var _scrub_speed_mult: float = 1.0
var _cells: Array[float] = []
var _is_cleaned: bool = false
var _dragging: bool = false
var _last_pos: Vector2 = Vector2.ZERO
var _last_move_usec: int = 0
var _sfx_cooldown: float = 0.0
var _sponge_visible: bool = false

func _ready() -> void:
	_reset_cells()
	if _visual != null:
		_visual.set_entity("dish_normal")
		_visual.play_state("idle")

func _process(delta: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)

func setup(base_wage: int, scrub_speed_mult: float = 1.0) -> void:
	_base_wage = base_wage
	set_scrub_multiplier(scrub_speed_mult)
	_is_cleaned = false
	_reset_cells()
	queue_redraw()

func set_scrub_multiplier(mult: float) -> void:
	_scrub_speed_mult = maxf(0.1, mult)

func _reset_cells() -> void:
	_cells.clear()
	for _i in range(GRID_SIZE * GRID_SIZE):
		_cells.append(1.0)

func _cell_center(gx: int, gy: int) -> Vector2:
	var half := (GRID_SIZE - 1) * 0.5
	return Vector2((float(gx) - half) * CELL_SPAN, (float(gy) - half) * CELL_SPAN)

func get_clean_ratio() -> float:
	if _cells.is_empty():
		return 1.0
	var cleaned_sum := 0.0
	for v in _cells:
		cleaned_sum += (1.0 - v)
	return cleaned_sum / float(_cells.size())

## amount is the share of one full stroke this touch is worth.
func scrub_at_local_pos(local_pos: Vector2, radius: float = 48.0, amount: float = 1.0) -> float:
	if _is_cleaned:
		return 1.0
	var changed := false
	for gy in range(GRID_SIZE):
		for gx in range(GRID_SIZE):
			var idx := gy * GRID_SIZE + gx
			if _cells[idx] <= 0.0:
				continue
			var d := local_pos.distance_to(_cell_center(gx, gy))
			if d <= radius:
				_cells[idx] = maxf(0.0, _cells[idx] - STROKE_STRENGTH * _scrub_speed_mult * amount)
				changed = true
	if changed:
		queue_redraw()
		if _visual != null:
			_visual.trigger_squash_stretch(0.45)
		if _sfx_cooldown <= 0.0:
			AudioManager.play_sfx("scrub", 0.12)
			_sfx_cooldown = 0.12
	var ratio := get_clean_ratio()
	scrub_progress_changed.emit(ratio)
	if ratio >= 0.95 and not _is_cleaned:
		_is_cleaned = true
		AudioManager.play_sfx("clean_ding", 0.04)
		cleaned.emit(_base_wage)
	return ratio

## Moves the sponge to a new point and cleans everything along the way.
func drag_to(local_pos: Vector2, seconds: float) -> void:
	var from := _last_pos
	var distance := from.distance_to(local_pos)
	_last_pos = local_pos
	queue_redraw()
	if distance <= 0.0 or local_pos.length() > GRAB_RADIUS:
		return
	scrub_moved.emit(distance, seconds)
	# Someone listening may have ended the shift on that movement.
	if not accepts_input or not is_inside_tree():
		return
	var hops := maxi(1, ceili(distance / HOP_LENGTH))
	for i in range(hops):
		scrub_at_local_pos(from.lerp(local_pos, float(i + 1) / float(hops)), 48.0, distance / float(hops) / stroke_length)
		if _is_cleaned:
			return

func _input(event: InputEvent) -> void:
	if _is_cleaned:
		return
	if not accepts_input:
		_drop_sponge()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local_p := to_local(event.position)
		if event.pressed and local_p.length() <= GRAB_RADIUS:
			_dragging = true
			_sponge_visible = true
			_last_pos = local_p
			_last_move_usec = Time.get_ticks_usec()
			queue_redraw()
		elif not event.pressed:
			_drop_sponge()
	elif event is InputEventMouseMotion and _dragging:
		var now := Time.get_ticks_usec()
		var seconds := clampf(float(now - _last_move_usec) / 1000000.0, 0.004, 0.1)
		_last_move_usec = now
		drag_to(to_local(event.position), seconds)

func _drop_sponge() -> void:
	if _dragging or _sponge_visible:
		_dragging = false
		_sponge_visible = false
		queue_redraw()

func _draw() -> void:
	# Render 1930s sepia grime blobs over uncleaned grid cells
	for gy in range(GRID_SIZE):
		for gx in range(GRID_SIZE):
			var grime: float = _cells[gy * GRID_SIZE + gx]
			if grime > 0.05:
				var c := _cell_center(gx, gy)
				var r := 22.0 * grime
				draw_circle(c, r, Color(0.18, 0.14, 0.09, 0.78 * grime))
				draw_circle(c + Vector2(6, -5), r * 0.55, Color(0.28, 0.22, 0.14, 0.65 * grime))
			else:
				var c := _cell_center(gx, gy)
				draw_circle(c, 8.0, Color(0.98, 0.96, 0.88, 0.35))
	if _sponge_visible:
		_draw_sponge()

func _draw_sponge() -> void:
	var tilt := Transform2D(0.18, _last_pos)
	var body := tilt * Ink.rounded(Rect2(-46, -30, 92, 60), 16.0)
	Ink.shape(self, body, Color(0.84, 0.70, 0.38), 5.0)
	for hole in [Vector2(-22, -8), Vector2(6, 10), Vector2(24, -12), Vector2(-8, 14)]:
		draw_circle(tilt * hole, 5.0, Color(0.58, 0.45, 0.20))
	for i in range(4):
		draw_circle(tilt * Vector2(-40 + 26 * i, 30 + (i % 2) * 6), 11.0, Color(Ink.CREAM, 0.85))
