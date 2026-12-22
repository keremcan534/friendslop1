extends Node2D

signal cleaned(wage: int)
signal scrub_progress_changed(ratio: float)

const GRID_SIZE := 4
const CELL_SPAN := 50.0

@onready var _visual: VisualActor = $VisualActor

var _base_wage: int = 5
var _scrub_speed_mult: float = 1.0
var _cells: Array[float] = []
var _is_cleaned: bool = false
var _dragging: bool = false
var _sfx_cooldown: float = 0.0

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
	_scrub_speed_mult = maxf(0.25, scrub_speed_mult)
	_is_cleaned = false
	_reset_cells()
	queue_redraw()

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

func scrub_at_local_pos(local_pos: Vector2, radius: float = 48.0) -> float:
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
				var strength := 0.38 * _scrub_speed_mult
				_cells[idx] = maxf(0.0, _cells[idx] - strength)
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

func _input(event: InputEvent) -> void:
	if not visible or _is_cleaned:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var local_p := to_local(event.position)
		if event.pressed and local_p.length() <= 155.0:
			_dragging = true
			scrub_at_local_pos(local_p)
		elif not event.pressed:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		var local_p := to_local(event.position)
		if local_p.length() <= 165.0:
			scrub_at_local_pos(local_p)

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
