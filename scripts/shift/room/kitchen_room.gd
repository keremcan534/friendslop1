class_name KitchenRoom
extends Control
## The panning three-wall room. Builds the props from data/shift/wall_layout.json, reads the
## KitchenShiftController every frame, and reports presses. It never changes the simulation.

signal action_pressed(action: String)
signal action_released(action: String)
signal stray_pressed()

const DARKNESS_ALPHA := 0.80
const HIT_SECONDS := 0.4

var sink_slot: Control
var anomaly_slot: Control

var _backdrop: WallBackdrop
var _props: Array[RoomProp] = []
var _walls: Dictionary = {}
var _darkness: ColorRect
var _haze: ColorRect
var _glow: Control
var _pan_tween: Tween
var _view: String = "CENTER"
var _time: float = 0.0
var _valve_turn: float = 0.0
## Short one-shot animations by name, counting down from 1 to 0.
var _pulses: Dictionary = {}
var _controller: KitchenShiftController

func _ready() -> void:
	var layout := ContentDB.get_wall_layout()
	_walls = layout["walls"]
	size = Vector2(float(layout["room_size"][0]), float(layout["room_size"][1]))
	mouse_filter = Control.MOUSE_FILTER_STOP

	_backdrop = WallBackdrop.new()
	_backdrop.name = "WallBackdrop"
	_backdrop.size = size
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_backdrop.setup(_walls)

	var props := _new_layer("Props")
	for def in layout["props"]:
		var prop := RoomProp.new()
		prop.setup(def, float(_walls[def["wall"]]["pan_x"]))
		prop.pressed.connect(_on_prop_pressed)
		prop.released.connect(_on_prop_released)
		props.add_child(prop)
		_props.append(prop)

	var sink: Dictionary = layout["sink_slot"]
	var sink_x := float(_walls[sink["wall"]]["pan_x"])
	sink_slot = _new_layer("SinkSlot")
	sink_slot.position = Vector2(sink_x + float(sink["dish_center"][0]), float(sink["dish_center"][1]))
	_darkness = _new_veil("Darkness", Color(0.02, 0.015, 0.03, 0.0))
	anomaly_slot = _new_layer("AnomalySlot")
	anomaly_slot.position = Vector2(sink_x + float(sink["anomaly_rect"][0]), float(sink["anomaly_rect"][1]))
	_haze = _new_veil("SteamHaze", Color(Ink.STEAM, 0.0))
	_glow = _new_layer("DarkGlow")
	_glow.draw.connect(_draw_glow)

	refresh_texts()
	look_at_view("CENTER", true)

func bind(controller: KitchenShiftController) -> void:
	_controller = controller
	_pulses.clear()
	refresh_texts()

func refresh_texts() -> void:
	for prop in _props:
		prop.set_tag(LocalizationService.tr_key("prop." + prop.action) if prop.is_interactive() and _has_tag(prop) else "")

## Two props can share an action (the vent and its broom); only the one with a key is labelled.
func _has_tag(prop: RoomProp) -> bool:
	return prop.key != ""

func look_at_view(view: String, instant: bool) -> void:
	_view = view
	var target := -float(_walls[view]["pan_x"])
	if _pan_tween != null and _pan_tween.is_valid():
		_pan_tween.kill()
	if instant:
		position.x = target
		return
	_pan_tween = create_tween()
	_pan_tween.tween_property(self, "position:x", target, float(ContentDB.get_shift_config()["shift"]["pan_tween_seconds"])) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Props on the wall in view, looked up by the key printed on their tag.
func find_action_by_key(view: String, key_label: String) -> RoomProp:
	for prop in _props:
		if prop.wall == view and prop.key == key_label and prop.is_interactive():
			return prop
	return null

func get_prop(wall: String, prop_id: String) -> RoomProp:
	for prop in _props:
		if prop.wall == wall and prop.prop_id == prop_id:
			return prop
	return null

func play_pulse(pulse_id: String) -> void:
	_pulses[pulse_id] = 1.0

func refresh(delta: float) -> void:
	if _controller == null:
		return
	_time += delta
	for id in _pulses.keys():
		_pulses[id] = maxf(0.0, float(_pulses[id]) - delta / HIT_SECONDS)
	if _controller.pressure.venting:
		_valve_turn += delta * 5.0
	var lit := _controller.is_light_on()
	_backdrop.set_look(clampf((-position.x - float(_walls["CENTER"]["pan_x"])) / maxf(1.0, float(_walls["CENTER"]["pan_x"])), -1.0, 1.0))
	_backdrop.set_lamp(lit)
	_backdrop.set_shutter(_controller.shutter.get_open_ratio())
	_darkness.color.a = move_toward(_darkness.color.a, 0.0 if lit else DARKNESS_ALPHA, delta * 6.0)
	_haze.color.a = _controller.shutter.fog * 0.20
	modulate = Color.WHITE * _lamp_flicker()
	modulate.a = 1.0
	for prop in _props:
		if _is_on_screen(prop):
			_update_prop(prop)
	_glow.queue_redraw()

func _is_on_screen(prop: RoomProp) -> bool:
	var left := prop.position.x + position.x
	return left < 1920.0 and left + prop.size.x > 0.0

## The bulb dips while something breathes in the doorway. Reduced motion gets a steady dim.
func _lamp_flicker() -> float:
	var danger := _controller.door.get_danger_ratio()
	if danger <= 0.0 or not _controller.is_light_on():
		return 1.0
	if SettingsService.is_motion_reduced():
		return 0.88
	var noise := sin(_time * 23.0) * sin(_time * 7.3)
	return 1.0 - (0.06 + 0.16 * danger) * maxf(0.0, noise)

func _pulse(id: String) -> float:
	return float(_pulses.get(id, 0.0))

func _update_prop(prop: RoomProp) -> void:
	var c := _controller
	var lit := c.is_light_on()
	var shutter := c.shutter
	var occupied := shutter.is_occupied()
	var open := shutter.get_open_ratio()
	match prop.prop_id:
		"doorway":
			prop.update_state({"presence": c.door.get_danger_ratio() if c.door.is_active() else 0.0}, c.door.is_active(), _time)
		"wall_pipe":
			prop.update_state({"leaking": c.water.leaking}, c.water.leaking, _time)
		"lamp":
			prop.update_state({"lit": lit, "glow": _lamp_flicker(), "painted_in_backdrop": prop.wall == "CENTER"}, c.door.is_active(), _time)
		"light_switch":
			prop.update_state({"on": c.door.switch_on, "lit": lit, "shorted": c.door.is_shorted()}, c.door.is_shorted(), _time)
		"heater":
			prop.update_state({"heat": 1.0 if lit else 0.0}, lit, _time)
		"puddle":
			prop.update_state({"amount": c.water.puddle, "shorted": c.door.is_shorted() or c.water.leaking}, c.water.puddle > 0.0, _time)
		"shutter":
			var rattling := _pulse("sill") > 0.0 or shutter.get_lunge_ratio() > 0.0
			prop.update_state({"open": open, "shake": maxf(_pulse("sill"), shutter.get_lunge_ratio()), "shadow": 1.0 if occupied and not shutter.is_departing() else 0.0},
				occupied or rattling or shutter.shutter_state != ShutterController.ShutterState.CLOSED, _time)
		"shutter_handle":
			prop.update_state({"open": open, "pressed": _pulse("handle") > 0.0}, false, _time)
		"peephole":
			prop.update_state({"open": open, "fog": snappedf(shutter.fog, 0.02)}, false, _time)
		"wipe_cloth":
			prop.update_state({"open": open, "wiping": shutter.is_wiping()}, shutter.is_wiping(), _time)
		"harmonica":
			prop.update_state({"held": shutter.get_held_ratio()}, shutter.get_held_tool() != "", _time)
		"dirty_rag", "slam_lever", "service_bell":
			prop.update_state({"used": _pulse(prop.action)}, _pulse(prop.action) > 0.0, _time)
		"hush_sign":
			var alert := shutter.listen_state == ShutterController.ListenState.WARNING
			prop.update_state({"listening": shutter.get_listen_ratio(), "alert": alert}, alert or shutter.is_listening(), _time)
		"dirty_stack":
			prop.update_state({"count": c.dirty_queue.size()}, false, _time)
		"sink_water":
			prop.update_state({"level": snappedf(c.water.get_ratio(), 0.01), "leaking": c.water.leaking}, c.water.leaking, _time)
		"water_gauge":
			var leak_at := float(c.tuning["water"]["leak_level"]) / SinkWaterController.MAX_LEVEL
			prop.update_state({"level": snappedf(c.water.get_ratio(), 0.01), "leak_at": leak_at}, c.water.get_ratio() >= leak_at, _time)
		"drain_plug":
			prop.update_state({"draining": 1.0 if c.water.is_draining() else 0.0}, false, _time)
		"boiler_pipe":
			prop.update_state({"warning": c.pressure.get_warning_level(), "venting": _venting()}, true, _time)
		"vent":
			prop.update_state({"active": c.vent.is_active(), "danger": c.vent.get_danger_ratio(), "hit": _pulse("broom")}, c.vent.is_active() or _pulse("broom") > 0.0, _time)
		"broom":
			prop.update_state({"swing": _pulse("broom"), "wrapped": GameState.has_upgrade("wrapped_broom")}, _pulse("broom") > 0.0, _time)
		"gauge":
			var cfg: Dictionary = c.tuning["pressure"]
			prop.update_state({
				"ratio": c.pressure.get_ratio(), "warning": c.pressure.get_warning_level(),
				"warn_at": float(cfg["warning_threshold"]) / PressureValveController.MAX_PRESSURE,
				"critical_at": float(cfg["critical_threshold"]) / PressureValveController.MAX_PRESSURE
			}, c.pressure.get_warning_level() > 0, _time)
		"valve":
			prop.update_state({"turn": _valve_turn, "warning": c.pressure.get_warning_level(), "venting": _venting()}, c.pressure.venting or c.pressure.get_warning_level() >= 2, _time)
		"rack":
			prop.update_state({"count": c.rack.plates.size(), "bundle": int(c.tuning["rack"]["bundle_size"])}, c.rack.has_full_bundle(), _time)
		_:
			prop.update_state({}, false, _time)

func _venting() -> float:
	return 1.0 if _controller.pressure.venting else 0.0

## What still shows in the dark: the eyes in the doorway, the switch, and any sparks.
func _draw_glow() -> void:
	if _controller == null or _darkness.color.a < 0.1:
		return
	var strength := _darkness.color.a / DARKNESS_ALPHA
	var switch_prop := get_prop("LEFT", "light_switch")
	if switch_prop != null:
		var center := switch_prop.position + switch_prop.size * Vector2(0.5, 0.41)
		_glow.draw_arc(center, 74.0, 0.0, TAU, 32, Color(Ink.GLOW, 0.35 * strength), 5.0, true)
		if _controller.door.is_shorted():
			Ink.sparks(_glow, center, _time, 95.0)
	var doorway := get_prop("LEFT", "doorway")
	if doorway != null and _controller.door.is_active():
		var presence := _controller.door.get_danger_ratio()
		var half := MonsterPainter.door_half_size(doorway.size - Vector2(92, 46), presence, _time)
		var center := doorway.position + Vector2(doorway.size.x * 0.5, doorway.size.y - half.y * 0.78)
		MonsterPainter.door_eyes(_glow, center, half.x, presence * strength, _time)

func _new_layer(layer_name: String) -> Control:
	var layer := Control.new()
	layer.name = layer_name
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	return layer

func _new_veil(veil_name: String, color: Color) -> ColorRect:
	var veil := ColorRect.new()
	veil.name = veil_name
	veil.color = color
	veil.size = size
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	return veil

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		stray_pressed.emit()

func _on_prop_pressed(action: String) -> void:
	action_pressed.emit(action)

func _on_prop_released(action: String) -> void:
	action_released.emit(action)
