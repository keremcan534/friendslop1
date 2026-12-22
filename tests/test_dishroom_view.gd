extends RefCounted

func _click(view: Control, pos: Vector2, pressed: bool, touch: bool = false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = pos
	ev.pressed = pressed
	if touch:
		ev.device = InputEvent.DEVICE_ID_EMULATION
	view._gui_input(ev)

func _find_on_screen(view, box: Array) -> Vector2:
	var goal := Vector2((box[0] + box[2]) * 0.5, (box[1] + box[3]) * 0.5)
	var best := Vector2.ZERO
	var best_d := INF
	for y in range(0, 1080, 12):
		for x in range(0, 1920, 12):
			var d: float = view.screen_to_picture(Vector2(x, y)).distance_squared_to(goal)
			if d < best_d:
				best_d = d
				best = Vector2(x, y)
	return best

func run(t) -> void:
	var packed: PackedScene = load("res://scenes/shift/dishroom_view.tscn")
	t.assert_true(packed != null, "dishroom_view.tscn must load")
	if packed == null:
		return
	var view = packed.instantiate()
	t.root.add_child(view)
	view.set_process(false)
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	view.size = Vector2(1920, 1080)
	view.flicker = 0.0

	# Layers must line up: the shutter crop has exactly the size of the hatch in the picture
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/backgrounds/dishroom/layout.json"))
	var room: Texture2D = load("res://art/backgrounds/dishroom/room.png")
	var shutter: Texture2D = load("res://art/backgrounds/dishroom/shutter.png")
	var h: Array = layout["shutter"]
	t.assert_eq(room.get_size(), Vector2(layout["size"][0], layout["size"][1]), "room.png must match layout size")
	t.assert_approx(shutter.get_width(), (h[2] - h[0]) * room.get_width(), 0.6, "shutter crop width must match the hatch")
	t.assert_approx(shutter.get_height(), (h[3] - h[1]) * room.get_height(), 0.6, "shutter crop height must match the hatch")

	# Looking around is clamped and never shows past the picture, on PC, phone and tablet shapes
	view.look_to(5.0, true)
	t.assert_eq(view.look, 1.0, "look must clamp to the right wall")
	for shape in [Vector2(1920, 1080), Vector2(2400, 1080), Vector2(2520, 1080), Vector2(1440, 1080)]:
		view.size = shape
		for side in [-1.0, 0.0, 1.0]:
			view.look_to(side, true)
			for corner in [Vector2.ZERO, Vector2(shape.x, 0), Vector2(0, shape.y), shape]:
				var q: Vector2 = view.screen_to_picture(corner)
				t.assert_true(q.x >= 0.0 and q.y >= 0.0 and q.x <= 1.0 and q.y <= 1.0, "view must stay inside the picture at %s look %s (got %s)" % [shape, side, q])
	view.size = Vector2(1920, 1080)

	# Mouse at the screen edges pans, the middle does not
	t.assert_eq(DishroomView.edge_pan(0.0), -1.0, "left edge pans left")
	t.assert_eq(DishroomView.edge_pan(0.5), 0.0, "middle must not pan")
	t.assert_eq(DishroomView.edge_pan(1.0), 1.0, "right edge pans right")

	# Shutter and lamp
	t.assert_true(view.is_shutter_closed(), "shutter starts closed")
	view.set_shutter(false, true)
	t.assert_true(not view.is_shutter_closed(), "shutter opens")
	var mat: ShaderMaterial = view.get_node("Room").material
	t.assert_eq(mat.get_shader_parameter("shutter"), 0.0, "open shutter must reach the shader")
	view.set_shutter(true, true)
	view.set_lamp(false)
	view.advance(1.0)
	t.assert_approx(mat.get_shader_parameter("lamp"), 0.0, 0.01, "lamp off must reach the shader")
	view.set_lamp(true)
	view.advance(1.0)
	t.assert_approx(mat.get_shader_parameter("lamp"), 1.0, 0.01, "lamp on must reach the shader")

	# A click on the bell reports the bell
	var pressed: Array[String] = []
	view.prop_pressed.connect(func(id: String): pressed.append(id))
	view.look_to(0.0, true)
	var bell := _find_on_screen(view, layout["props"]["bell"])
	_click(view, bell, true)
	_click(view, bell, false)
	t.assert_eq(pressed, ["bell"] as Array[String], "clicking the bell must report it")

	# A touch drag turns the view and must not count as a tap
	pressed.clear()
	_click(view, bell, true, true)
	var drag := InputEventMouseMotion.new()
	drag.device = InputEvent.DEVICE_ID_EMULATION
	drag.position = bell - Vector2(300, 0)
	drag.relative = Vector2(-300, 0)
	view._gui_input(drag)
	_click(view, drag.position, false, true)
	t.assert_true(view.get_look_target() > 0.3, "dragging left must look right")
	t.assert_true(pressed.is_empty(), "a drag must not press a prop")

	t.root.remove_child(view)
	view.free()
