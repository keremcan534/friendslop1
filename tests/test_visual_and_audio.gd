extends RefCounted

func run(t) -> void:
	var root: Window = t.root
	var audio = root.get_node_or_null("AudioManager")
	t.assert_true(audio != null, "AudioManager autoload must exist")
	if audio == null:
		return

	# Shaders compile cleanly
	var film_shader := load("res://art/shaders/vintage_film.gdshader")
	var ink_shader := load("res://art/shaders/ink_wobble.gdshader")
	t.assert_true(film_shader != null, "vintage_film.gdshader must load")
	t.assert_true(ink_shader != null, "ink_wobble.gdshader must load")

	# VisualActor scene loads and preserves fixed collision bounds
	var va_scene := load("res://scenes/actors/visual_actor.tscn")
	t.assert_true(va_scene != null, "visual_actor.tscn must exist")
	if va_scene == null:
		return

	var container := Area2D.new()
	var col := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(220, 220)
	col.shape = rect_shape
	container.add_child(col)

	var actor = va_scene.instantiate()
	actor.target_display_size = Vector2(240, 240)
	container.add_child(actor)
	root.add_child(container)

	actor.set_entity("chomping_pot")
	actor.play_state("idle")
	t.assert_true(actor.get_loaded_frame_count("idle") >= 1, "chomping_pot idle must load >=1 frame")
	t.assert_eq(rect_shape.size, Vector2(220, 220), "loading PNG must not mutate external CollisionShape2D size")

	# Review Focus #4: missing entity & missing state fallback cleanly without null texture or hitbox drift
	actor.set_entity("missing_entity_xyz_999")
	actor.play_state("nonexistent_state_999")
	t.assert_true(actor.has_valid_visual(), "missing entity/state must still render valid fallback texture")
	t.assert_eq(actor.target_display_size, Vector2(240, 240), "target_display_size preserved on fallback")
	t.assert_eq(rect_shape.size, Vector2(220, 220), "external hitbox unchanged on fallback")

	# Swapping between different resolution sprites preserves logical display box
	actor.set_entity("dish_normal")
	actor.play_state("idle")
	var box_a: Vector2 = actor.get_rendered_bounds()
	actor.set_entity("magic_lamp")
	actor.play_state("idle")
	var box_b: Vector2 = actor.get_rendered_bounds()
	t.assert_true(box_a.x <= 241.0 and box_a.y <= 241.0, "dish_normal fits within target_display_size")
	t.assert_true(box_b.x <= 241.0 and box_b.y <= 241.0, "magic_lamp fits within target_display_size")

	# AudioManager buses & calls
	t.assert_true(audio.play_sfx("scrub"), "AudioManager plays scrub sfx")
	t.assert_true(audio.play_sfx("bell"), "AudioManager plays bell sfx")
	audio.set_ambience_stage(2)
	t.assert_eq(audio.get_ambience_stage(), 2, "Ambience stage set to 2")
	t.assert_true(audio.play_jumpscare(), "AudioManager plays jumpscare sting")
	audio.stop_all_ambience()

	container.free()
