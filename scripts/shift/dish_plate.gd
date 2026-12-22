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

@onready var _plate: Sprite2D = $Plate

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
var _sponge: Texture2D
## One pixel per cell; the plate shader blends dirty into clean with it.
var _grime: Image
var _grime_texture: ImageTexture

func _ready() -> void:
	_sponge = WallArt.picture("sponge")
	_grime = Image.create_empty(GRID_SIZE, GRID_SIZE, false, Image.FORMAT_R8)
	_grime_texture = ImageTexture.create_from_image(_grime)
	var mat := _plate.material as ShaderMaterial
	mat.set_shader_parameter("grime", _grime_texture)
	mat.set_shader_parameter("grime_span", CELL_SPAN * float(GRID_SIZE) / WallArt.rect("dish_clean").size.x)
	_plate.scale = WallArt.rect("dish_clean").size / _plate.texture.get_size()
	_reset_cells()

func _process(delta: float) -> void:
	if _sfx_cooldown > 0.0:
		_sfx_cooldown = maxf(0.0, _sfx_cooldown - delta)
	_plate.position = _plate.position.lerp(Vector2.ZERO, minf(1.0, delta * 14.0))

func setup(base_wage: int, scrub_speed_mult: float = 1.0) -> void:
	_base_wage = base_wage
	set_scrub_multiplier(scrub_speed_mult)
	_is_cleaned = false
	_reset_cells()

func set_scrub_multiplier(mult: float) -> void:
	_scrub_speed_mult = maxf(0.1, mult)

func _reset_cells() -> void:
	_cells.clear()
	for _i in range(GRID_SIZE * GRID_SIZE):
		_cells.append(1.0)
	_show_grime()

func _show_grime() -> void:
	if _grime == null:
		return
	for i in range(_cells.size()):
		_grime.set_pixel(i % GRID_SIZE, i / GRID_SIZE, Color(_cells[i], 0, 0))
	_grime_texture.update(_grime)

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
		_show_grime()
		# The plate gives a little under the sponge.
		_plate.position = local_pos.limit_length(6.0)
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
	if not _sponge_visible:
		return
	var extent := WallArt.rect("sponge").size
	draw_set_transform(_last_pos, 0.10)
	draw_texture_rect(_sponge, Rect2(-extent * 0.5, extent), false)
	draw_set_transform(Vector2.ZERO)
	for i in range(9):
		var at := _last_pos + Vector2(-46.0 + 11.5 * float(i), 27.0 + 7.0 * sin(float(i) * 2.1))
		draw_circle(at, 5.0 + 3.0 * absf(sin(float(i) * 1.7)), Color(0.86, 0.83, 0.74, 0.42), true, -1.0, true)
