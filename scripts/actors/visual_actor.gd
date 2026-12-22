class_name VisualActor
extends Node2D

@export var entity_id: String = "dish_normal"
@export var target_display_size: Vector2 = Vector2(240, 240)
@export var enable_ink_wobble: bool = true
@export var idle_bounce_enabled: bool = true

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D

var _state_frames: Dictionary = {}
var _current_state: String = "idle"
var _bounce_time: float = 0.0
var _squash_timer: float = 0.0
var _squash_intensity: float = 0.0
var _base_scale: Vector2 = Vector2.ONE

## True when art/sprites/<id>/ exists, so callers can choose their own stand-in otherwise.
static func has_art(id: String) -> bool:
	return id != "" and DirAccess.dir_exists_absolute("res://art/sprites/" + id)

func _ready() -> void:
	if enable_ink_wobble and ResourceLoader.exists("res://art/shaders/ink_wobble.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/shaders/ink_wobble.gdshader")
		_sprite.material = mat
	set_entity(entity_id)

func _process(delta: float) -> void:
	if _sprite == null:
		return
	var s := _base_scale
	if idle_bounce_enabled:
		_bounce_time += delta * 4.2
		var bob := sin(_bounce_time) * 0.035
		s.x *= (1.0 - bob * 0.6)
		s.y *= (1.0 + bob)
		_sprite.rotation = sin(_bounce_time * 0.5) * 0.025
	if _squash_timer > 0.0:
		_squash_timer = maxf(0.0, _squash_timer - delta * 4.5)
		var pulse := sin(_squash_timer * PI) * 0.18 * _squash_intensity
		s.x *= (1.0 + pulse)
		s.y *= (1.0 - pulse * 0.85)
	_sprite.scale = s

func extract_png_names_from_entries(entries: Array) -> Array[String]:
	var seen: Dictionary = {}
	var out: Array[String] = []
	for raw in entries:
		var fname := str(raw)
		var lower := fname.to_lower()
		var png_name := ""
		if lower.ends_with(".png.import"):
			png_name = fname.substr(0, fname.length() - 7)
		elif lower.ends_with(".png"):
			png_name = fname
		if png_name != "" and not seen.has(png_name):
			seen[png_name] = true
			out.append(png_name)
	out.sort()
	return out

func set_entity(new_entity_id: String) -> void:
	entity_id = new_entity_id
	_state_frames.clear()
	var frames := SpriteFrames.new()
	if frames.has_animation("default"):
		frames.remove_animation("default")

	var folder := "res://art/sprites/" + entity_id
	var raw_entries: Array = []
	if ResourceLoader.exists(folder) or DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(folder)):
		var listed := ResourceLoader.list_directory(folder)
		for entry in listed:
			raw_entries.append(entry)
	var dir := DirAccess.open(folder)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir():
				raw_entries.append(fname)
			fname = dir.get_next()
		dir.list_dir_end()

	var grouped: Dictionary = {}
	for png_name in extract_png_names_from_entries(raw_entries):
		var stem := png_name.get_basename()
		var state := _extract_state_name(stem)
		if not grouped.has(state):
			grouped[state] = []
		grouped[state].append(folder + "/" + png_name)

	for state in grouped.keys():
		var paths: Array = grouped[state]
		paths.sort()
		frames.add_animation(state)
		frames.set_animation_speed(state, 6.0)
		frames.set_animation_loop(state, true)
		var loaded_count := 0
		for p in paths:
			var tex := _load_png_texture(p)
			if tex != null:
				frames.add_frame(state, tex)
				loaded_count += 1
		_state_frames[state] = loaded_count

	if not frames.has_animation("idle") or frames.get_frame_count("idle") == 0:
		if not frames.has_animation("idle"):
			frames.add_animation("idle")
		frames.add_frame("idle", _build_fallback_texture(entity_id))
		_state_frames["idle"] = 1

	if _sprite != null:
		_sprite.sprite_frames = frames
	play_state("idle")

func _extract_state_name(stem: String) -> String:
	var idx := stem.rfind("_")
	if idx > 0 and stem.substr(idx + 1).is_valid_int():
		return stem.substr(0, idx)
	return stem

func _load_png_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := load(res_path)
		if loaded is Texture2D:
			return loaded
	var img := Image.new()
	if img.load(ProjectSettings.globalize_path(res_path)) == OK:
		return ImageTexture.create_from_image(img)
	return null

func _build_fallback_texture(label_seed: String) -> Texture2D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hash_v := label_seed.hash()
	var cream := Color(0.93, 0.87, 0.74, 1.0)
	var ink := Color(0.10, 0.08, 0.07, 1.0)
	var accent := Color(0.75 + float(absi(hash_v) % 20) * 0.01, 0.65, 0.48, 1.0)
	for y in range(128):
		for x in range(128):
			var dx := float(x - 64)
			var dy := float(y - 64)
			var dist := sqrt(dx * dx + dy * dy)
			if dist <= 56.0 and dist >= 49.0:
				img.set_pixel(x, y, ink)
			elif dist < 49.0:
				img.set_pixel(x, y, cream if dist < 42.0 else accent)
	# Pie-cut cartoon eyes
	for ey in range(44, 62):
		for ex in range(42, 54):
			if (ex - 48) * (ex - 48) + (ey - 53) * (ey - 53) <= 36:
				img.set_pixel(ex, ey, ink)
		for ex in range(74, 86):
			if (ex - 80) * (ex - 80) + (ey - 53) * (ey - 53) <= 36:
				img.set_pixel(ex, ey, ink)
	return ImageTexture.create_from_image(img)

func play_state(state_name: String, loop: bool = true) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var target := state_name if _sprite.sprite_frames.has_animation(state_name) and _sprite.sprite_frames.get_frame_count(state_name) > 0 else "idle"
	_current_state = target
	_sprite.sprite_frames.set_animation_loop(target, loop)
	_sprite.play(target)
	_fit_to_target_box()

func _fit_to_target_box() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var tex := _sprite.sprite_frames.get_frame_texture(_current_state, 0)
	if tex == null:
		_base_scale = Vector2.ONE
		return
	var sz := tex.get_size()
	if sz.x <= 0.0 or sz.y <= 0.0:
		_base_scale = Vector2.ONE
		return
	var factor := minf(target_display_size.x / sz.x, target_display_size.y / sz.y)
	_base_scale = Vector2(factor, factor)
	_sprite.scale = _base_scale

func trigger_squash_stretch(intensity: float = 1.0) -> void:
	_squash_intensity = intensity
	_squash_timer = 1.0

func get_loaded_frame_count(state_name: String) -> int:
	return int(_state_frames.get(state_name, 0))

func has_valid_visual() -> bool:
	if _sprite == null or _sprite.sprite_frames == null:
		return false
	if not _sprite.sprite_frames.has_animation(_current_state):
		return false
	return _sprite.sprite_frames.get_frame_texture(_current_state, 0) != null

func get_rendered_bounds() -> Vector2:
	if not has_valid_visual():
		return Vector2.ZERO
	var tex := _sprite.sprite_frames.get_frame_texture(_current_state, 0)
	return tex.get_size() * _base_scale
