extends RefCounted
## Scene-level checks: the shift screen, its keys and buttons, captions, settings, sound buses,
## upgrades in snapshots and the new strings. Rules themselves are covered by the controller suites.

const SAVE_DIR := "user://test_saves_shift_view"
const SETTINGS_FILE := "user://test_settings_shift_view.cfg"
const VIEWS := ["LEFT", "CENTER", "RIGHT"]
const ARCHETYPES := {
	"chomping_pot": "combat", "sealed_eye_plate": "puzzle", "whispering_kettle": "riddle",
	"cracked_mug": "chat", "magic_lamp": "genie"
}
const ATTRIBUTIONS := [
	"vent_monster", "door_monster", "heat_valve", "peephole_stare", "shutter_bell_watcher",
	"shutter_melody_fiend", "shutter_grease_gremlin", "shutter_blind_mimic", "shutter_fast_lunger",
	"kitchen_shadow", "chomping_pot", "whispering_kettle"
]
const NEW_UPGRADES := ["clear_brass_peephole", "wrapped_broom", "brass_pressure_valve", "oiled_shutter"]

func run(t) -> void:
	var original_path: String = SettingsService.settings_path
	SettingsService.settings_path = SETTINGS_FILE
	_remove(SETTINGS_FILE)
	SettingsService.load_settings()

	_test_settings(t)
	_test_keys_and_buttons(t)
	_test_jumpscare_lockout(t)
	_test_scrubbing(t)
	_test_wall_pictures(t)
	_test_room_light(t)
	_test_anomaly_batches(t)
	_test_captions_and_edges(t)
	_test_summary_and_ledger(t)
	_test_main_flow_escape(t)
	_test_audio(t)
	_test_upgrades(t)
	_test_strings(t)

	_remove(SETTINGS_FILE)
	SettingsService.settings_path = original_path
	SettingsService.load_settings()
	SaveManager.clear_slot("slot_1", SAVE_DIR)

func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

## A running shift with the random hazards switched off.
func _open_shift(t, day: int = 20):
	GameState.start_new_game(1, day, false)
	var shift = load("res://scenes/shift/shift_scene.tscn").instantiate()
	t.root.add_child(shift)
	shift.start_shift()
	shift._dismiss_shift_note("")
	shift.controller.vent.enabled = false
	shift.controller.door.enabled = false
	shift.controller.pressure.enabled = false
	shift.controller.shutter.silenced = true
	shift._sync_sink()
	return shift

func _key(shift, code: Key, pressed: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	shift._input(event)

func _test_settings(t) -> void:
	t.assert_eq(SettingsService.are_captions_enabled(), true, "Captions are on by default")
	t.assert_eq(SettingsService.is_motion_reduced(), false, "Full motion by default")
	SettingsService.toggle("captions_enabled")
	SettingsService.set_value("reduced_motion", true)
	SettingsService.load_settings()
	t.assert_eq(SettingsService.are_captions_enabled(), false, "Caption choice survives a reload")
	t.assert_eq(SettingsService.is_motion_reduced(), true, "Motion choice survives a reload")
	t.assert_true(not GameState.to_dict().has("captions_enabled"), "Settings stay out of save files")
	SettingsService.set_value("captions_enabled", true)
	SettingsService.set_value("reduced_motion", false)

func _test_keys_and_buttons(t) -> void:
	var shift = _open_shift(t)
	var c = shift.controller
	t.assert_eq(c.view, "CENTER", "Shift opens on the sink wall")
	_key(shift, KEY_A)
	t.assert_eq(c.view, "LEFT", "A pans left")
	t.assert_eq(shift._room.position.x, 0.0, "Room shows the left wall")
	t.assert_eq(shift._left_arrow.visible, false, "No arrow beyond the last wall")
	_key(shift, KEY_1)
	t.assert_eq(c.is_light_on(), false, "1 on the left wall flips the light")
	_key(shift, KEY_1)
	shift._right_arrow.pressed.emit()
	t.assert_eq(c.view, "CENTER", "Edge button pans right")
	_key(shift, KEY_D)
	t.assert_eq(c.view, "RIGHT", "D pans right")
	t.assert_eq(shift._room.position.x, -3840.0, "Room shows the right wall")
	c.pressure.enabled = true
	c.pressure.pressure = 60.0
	_key(shift, KEY_2)
	c.advance(0.5)
	t.assert_true(c.pressure.pressure < 60.0, "Holding 2 vents the boiler")
	_key(shift, KEY_2, false)
	t.assert_eq(c.pressure.venting, false, "Letting go closes the valve")
	c.pressure.enabled = false
	_key(shift, KEY_LEFT)
	_key(shift, KEY_W)
	t.assert_eq(c.shutter.is_peeking(), true, "W looks through the peephole")
	_key(shift, KEY_W, false)
	t.assert_eq(c.shutter.is_peeking(), false, "Releasing W steps back")

	# Every interactive prop is reachable by touch and by key
	for prop in shift._room._props:
		if prop.is_interactive():
			t.assert_true(prop.key != "" or prop.action == "broom", "%s has a key or shares one" % prop.prop_id)
			t.assert_true(minf(prop.size.x, prop.size.y) >= 80.0, "%s is big enough to tap" % prop.prop_id)
	shift.free()

func _test_jumpscare_lockout(t) -> void:
	var shift = _open_shift(t)
	var c = shift.controller
	var box := {"summary": {}}
	shift.shift_finished.connect(func(s): box["summary"] = s)
	c.trigger_jumpscare("vent_monster")
	_key(shift, KEY_A)
	t.assert_eq(c.view, "CENTER", "No panning after a jumpscare")
	t.assert_eq(shift.has_active_sink_item(), false, "Sink is cleared by a jumpscare")
	t.assert_eq(c.bank_rack(), 0, "No banking after a jumpscare")
	t.assert_eq(c.press_tool("service_bell"), "blocked", "No tools after a jumpscare")
	t.assert_true("Havalandırma" in shift._jumpscare_overlay._cause_lbl.text, "Overlay names the cause")
	t.assert_true(box["summary"].is_empty(), "Shift waits for the overlay")
	shift._jumpscare_overlay._process(10.0)
	t.assert_eq(box["summary"].get("jumpscare_source", ""), "vent_monster", "Summary carries the attribution")
	t.assert_eq(box["summary"].get("jumpscared", false), true, "Summary marks the jumpscare")
	shift.free()

func _test_scrubbing(t) -> void:
	var shift = _open_shift(t)
	var plate = shift._active_dish
	t.assert_true(plate != null, "A dirty plate waits in the sink")
	plate._last_pos = Vector2(-120, -75)
	var travelled := 0.0
	var target := Vector2(120, -75)
	for row in range(200):
		if plate._is_cleaned:
			break
		travelled += plate._last_pos.distance_to(target)
		plate.drag_to(target, 0.1)
		target = Vector2(-target.x, -75.0 + 50.0 * float((row + 1) % 4))
	t.assert_true(plate._is_cleaned, "Dragging the sponge cleans the plate")
	t.assert_true(travelled > 800.0 and travelled < 6000.0, "A plate takes a real but bearable amount of scrubbing (%d px)" % int(travelled))
	t.assert_eq(shift.dishes_washed, 1, "The clean plate is counted once")
	t.assert_true(shift.controller.noise.level > 0.0, "Scrubbing makes noise")
	shift._sync_sink()
	shift._pan(-1)
	shift._process(0.01)
	t.assert_eq(shift._active_dish.accepts_input, false, "No scrubbing while looking elsewhere")
	shift.free()

## The rendered pictures, their positions and the clickable areas come from different files.
func _test_wall_pictures(t) -> void:
	for wall in VIEWS:
		for layer in ["room", "dark", "depth"]:
			t.assert_true(WallArt.picture("%s_%s" % [wall.to_lower(), layer]) != null, "%s has its %s picture" % [wall, layer])
	for picture_name in WallArt.get_layout()["pictures"]:
		t.assert_true(WallArt.picture(picture_name) != null, "%s is rendered" % picture_name)
		t.assert_true(Rect2(Vector2.ZERO, WallArt.WALL_SIZE).encloses(WallArt.rect(picture_name)), "%s lies on its wall" % picture_name)
	var shift = _open_shift(t)
	for prop in shift._room._props:
		var area := Rect2(prop._corner, prop.size)
		var own := "%s_%s" % [prop.wall.to_lower(), prop.prop_id]
		if WallArt.get_layout()["pictures"].has(own):
			t.assert_true(area.grow(4.0).has_point(WallArt.rect(own).get_center()), "%s can be clicked where it is drawn" % prop.name)
	var spots := {"LEFT/light_switch": "lever", "CENTER/peephole": "peephole", "CENTER/water_gauge": "gauge_low", "RIGHT/gauge": "gauge", "RIGHT/valve": "valve"}
	for id in spots:
		var prop = shift._room.get_prop(id.get_slice("/", 0), id.get_slice("/", 1))
		t.assert_true(Rect2(Vector2.ZERO, prop.size).has_point(prop.spot(spots[id])), "%s sits on its picture" % id)
	t.assert_eq(WallArt.spot_points("RIGHT", "rack_cells").size(), int(shift.controller.tuning["rack"]["capacity"]), "The rack has a place for every plate")
	# Props must be exactly in place once the view stands still.
	for prop in shift._room._props:
		prop.set_look(VIEWS.find(prop.wall), float(VIEWS.find(prop.wall)) - 1.0)
		t.assert_eq(prop.position.x, prop._wall_x + prop._corner.x, "%s rests on its wall" % prop.name)
	shift.free()

func _test_room_light(t) -> void:
	var shift = _open_shift(t)
	var room = shift._room
	shift._process(0.5)
	t.assert_eq(room._props_layer.modulate, Color.WHITE, "Props are fully lit under the lamp")
	shift.controller.door.toggle_light()
	shift._process(0.5)
	t.assert_true(room._props_layer.modulate.get_luminance() < 0.3, "Props go dark with the lamp")
	t.assert_true(room.sink_slot.modulate.get_luminance() < 0.4, "The plate goes dark with the lamp")
	var plate = shift._active_dish
	t.assert_true(plate._grime.get_pixel(0, 0).r > 0.99, "A new plate is dirty all over")
	plate._reset_cells()
	plate._cells[0] = 0.0
	plate._show_grime()
	t.assert_true(plate._grime.get_pixel(0, 0).r < 0.01, "A scrubbed spot turns clean")
	t.assert_true(plate._grime.get_pixel(1, 0).r > 0.99, "The next spot stays dirty")
	shift.free()

func _test_anomaly_batches(t) -> void:
	for id in ARCHETYPES:
		var shift = _open_shift(t)
		var c = shift.controller
		c.last_item_was_anomaly = false
		c.dirty_queue.assign([{"type": "anomaly", "id": id, "archetype": ARCHETYPES[id]}, {"type": "normal"}])
		c.complete_dish(5)
		shift._sync_sink()
		t.assert_true(shift._active_anomaly != null, "%s opens from a pulled batch" % id)
		t.assert_eq(shift._active_dish, null, "%s replaces the plate" % id)
		var washed: int = shift.dishes_washed
		shift._active_anomaly.resolved.emit({"anomaly_id": id, "archetype": ARCHETYPES[id], "success": true, "reward": 9, "threat_delta": 0.0, "affinity_delta": 0, "trigger_jumpscare": false, "special_effect": {}})
		shift._sync_sink()
		t.assert_eq(shift.anomalies_resolved, 1, "%s counts as an anomaly" % id)
		t.assert_eq(shift.dishes_washed, washed, "%s is not counted as a dish" % id)
		t.assert_true(shift._active_dish != null, "A normal plate follows %s" % id)
		shift.free()
	var kettle_shift = _open_shift(t)
	kettle_shift._on_anomaly_resolved({"anomaly_id": "whispering_kettle", "archetype": "riddle", "success": false, "reward": 0, "threat_delta": 100.0, "affinity_delta": 0, "trigger_jumpscare": true, "special_effect": {}})
	t.assert_eq(kettle_shift.get_last_jumpscare_source(), "whispering_kettle", "The kettle keeps its own attribution")
	kettle_shift.free()

func _test_captions_and_edges(t) -> void:
	var shift = _open_shift(t)
	shift._show_message("shift.msg_sink_full")
	LocalizationService.set_locale("en")
	shift._refresh_hud(0.0)
	t.assert_true(shift._hint_label.text != LocalizationService.get_locale_bundle("ui", "tr")["shift.msg_sink_full"], "A message does not outlive a language switch")
	t.assert_eq(shift._noise_dial.get_label(), "NOISE", "Dials follow the language")
	shift.controller.cue.emit("vent_scratch", "")
	t.assert_true(shift._captions.get_text().contains("[RIGHT] Vent scratching"), "English caption names the wall")
	t.assert_true(shift._right_arrow._pulse > 0.0, "The edge towards the sound pulses")
	t.assert_eq(shift._left_arrow._pulse, 0.0, "The other edge stays calm")
	LocalizationService.set_locale("tr")
	shift._captions.clear()
	shift.controller.cue.emit("door_breathing", "")
	t.assert_true(shift._captions.get_text().contains("[SOL]"), "Turkish caption names the wall")
	t.assert_true(shift._left_arrow._pulse > 0.0, "Left edge pulses for the doorway")
	_key(shift, KEY_C)
	t.assert_eq(shift._captions.visible, false, "C hides the captions at once")
	_key(shift, KEY_C)
	t.assert_eq(SettingsService.are_captions_enabled(), true, "C turns them back on")
	shift.free()

func _test_summary_and_ledger(t) -> void:
	var shift = _open_shift(t)
	var c = shift.controller
	var box := {"summary": {}}
	shift.shift_finished.connect(func(s): box["summary"] = s)
	var cash := GameState.cash
	for _i in range(5):
		c.dirty_queue.append({"type": "normal"})
	for _i in range(5):
		c.complete_dish(6)
	shift._complete_shift(false)
	var s: Dictionary = box["summary"]
	t.assert_eq(int(s["dishes_washed"]), 5, "Summary counts the plates")
	t.assert_eq(GameState.cash, cash + int(s["dish_earnings"]) + int(s["anomaly_tips"]) + int(s["rack_bonus"]), "Everything in the summary is paid out")
	shift.free()
	var ledger = load("res://scenes/home/home_ledger_scene.tscn").instantiate()
	t.root.add_child(ledger)
	s["jumpscared"] = true
	s["jumpscare_source"] = "heat_valve"
	ledger.load_evening(s)
	t.assert_true(ledger._income_lbl.text.contains(LocalizationService.tr_key("jumpscare.heat_valve")), "Ledger says what ended the shift")
	ledger.free()

func _test_main_flow_escape(t) -> void:
	var flow = load("res://scenes/main/main_flow.tscn").instantiate()
	flow.save_base_dir = SAVE_DIR
	t.root.add_child(flow)
	flow.start_new_run(1, 1, false)
	var shift = flow.get_active_screen_node()
	shift._dismiss_shift_note("")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	shift._input(escape)
	t.assert_eq(shift.controller.view, "CENTER", "Esc does nothing inside the shift itself")
	flow._input(escape)
	t.assert_eq(flow.get_current_screen(), "MENU", "Esc still returns to the main menu")
	t.assert_eq(AudioManager.is_loop_playing("heater_hum"), false, "Leaving the shift silences its loops")
	flow.free()

func _test_audio(t) -> void:
	var left := AudioServer.get_bus_index("WallLeft")
	var right := AudioServer.get_bus_index("WallRight")
	t.assert_true(left > 0 and right > 0, "Each side wall has its own bus")
	t.assert_true((AudioServer.get_bus_effect(left, 0) as AudioEffectPanner).pan < 0.0, "Left wall pans left")
	t.assert_true((AudioServer.get_bus_effect(right, 0) as AudioEffectPanner).pan > 0.0, "Right wall pans right")
	var cues := ContentDB.get_shift_cue_ids()
	t.assert_true(cues.size() >= 18, "Cues are defined in data")
	for id in cues:
		var def := ContentDB.get_shift_cue(id)
		t.assert_true(str(def["wall"]) in VIEWS, "%s belongs to a wall" % id)
		if str(def["sfx"]) != "":
			t.assert_true(AudioManager.play_cue(str(def["sfx"]), str(def["wall"])), "%s has a sound" % id)
	for threat in ContentDB.get_shutter_threats():
		t.assert_true(AudioManager.play_cue(str(threat["tell_audio"]), "CENTER"), "%s has its own tell" % threat["id"])
	AudioManager.start_loop("steam_vent", "RIGHT", 0.0)
	t.assert_eq(AudioManager.is_loop_playing("steam_vent"), true, "Loops can start")
	AudioManager.stop_all_loops()
	t.assert_eq(AudioManager.is_loop_playing("steam_vent"), false, "Loops can stop")

func _test_upgrades(t) -> void:
	SaveManager.clear_slot("slot_1", SAVE_DIR)
	GameState.start_new_game(1, 16, false)
	GameState.cash = 9999
	for id in NEW_UPGRADES:
		var def := ContentDB.get_upgrade_def(id)
		t.assert_true(not def.is_empty(), "%s is in the shop data" % id)
		t.assert_true(GameState.apply_upgrade(id, int(def.get("cost", 50))), "%s can be bought" % id)
	var snapshot := SaveManager.save_morning_snapshot("slot_1", SAVE_DIR)
	GameState.start_new_game(1, 1, false)
	t.assert_eq(GameState.has_upgrade("oiled_shutter"), false, "A new run starts without upgrades")
	t.assert_true(SaveManager.rewind_to_snapshot(snapshot, "slot_1", SAVE_DIR)["ok"], "The snapshot loads")
	for id in NEW_UPGRADES:
		t.assert_true(GameState.has_upgrade(id), "%s survives a snapshot" % id)

	var plain := ShiftTuning.build(20, 1, [], {})
	var bought := ShiftTuning.build(20, 1, NEW_UPGRADES, {})
	t.assert_approx(float(bought["shutter"]["stare_limit_seconds"]), float(plain["shutter"]["stare_limit_seconds"]) + 1.0, 0.001, "Clear Brass Peephole adds a second")
	t.assert_true(float(bought["noise"]["sources"]["broom_hit"]) < float(plain["noise"]["sources"]["broom_hit"]), "Wrapped Broom is quieter")
	t.assert_true(float(bought["pressure"]["climb_per_second"]) < float(plain["pressure"]["climb_per_second"]), "Brass Pressure Valve climbs slower")
	t.assert_true(float(bought["shutter"]["pull_seconds"]) < float(plain["shutter"]["pull_seconds"]), "Oiled Shutter opens faster")
	t.assert_true(float(bought["noise"]["sources"]["shutter_pull"]) < float(plain["noise"]["sources"]["shutter_pull"]), "Oiled Shutter is quieter")

	var shop = load("res://scenes/home/season_shop_scene.tscn").instantiate()
	t.root.add_child(shop)
	shop.open_shop()
	t.assert_eq(shop._list_box.get_child_count(), ContentDB.get_upgrades().size(), "Shop lists every upgrade")
	shop.free()

func _test_strings(t) -> void:
	var keys: Array[String] = []
	for id in ContentDB.get_shift_cue_ids():
		if id != "shutter_tell":
			keys.append("caption." + id)
	for threat in ContentDB.get_shutter_threats():
		var id := str(threat["id"])
		keys.append_array(["caption.tell." + id, "monster." + id, "counter_hint." + id, "briefing." + id])
	for id in ["vent_monster", "door_monster", "heat_valve"]:
		keys.append("briefing." + id)
	for id in ATTRIBUTIONS:
		keys.append_array(["jumpscare." + id, "jumpscare_hint." + id])
	for id in NEW_UPGRADES:
		keys.append_array(["upgrade.%s.name" % id, "upgrade.%s.desc" % id])
	for view in VIEWS:
		keys.append("caption.side." + view)
	for prop in ContentDB.get_wall_layout()["props"]:
		if prop.has("action"):
			keys.append("prop." + str(prop["action"]))
	for state in ["clear", "fogged", "dark", "looking", "leaving"]:
		keys.append("peephole." + state)
	keys.append_array([
		"hud.noise", "hud.shadow", "ledger.rack_line", "ledger.cause_line", "settings.captions_on",
		"settings.captions_off", "settings.motion_full", "settings.motion_reduced", "shift.briefing_title",
		"shift.msg_sink_full", "shift.msg_nothing_listening", "shift.msg_batch", "shift.hint_empty",
		"shift.hint_dark", "shift.hint_shorted"
	])
	var tr := LocalizationService.get_locale_bundle("ui", "tr")
	var en := LocalizationService.get_locale_bundle("ui", "en")
	for key in keys:
		t.assert_true(str(tr.get(key, "")) != "", "tr has %s" % key)
		t.assert_true(str(en.get(key, "")) != "", "en has %s" % key)
	# The test.* entries are deliberate probes for the fallback rule
	t.assert_eq(tr.keys().filter(func(k): return not en.has(k) and not k.begins_with("test.")), [], "No Turkish-only strings")
	t.assert_eq(en.keys().filter(func(k): return not tr.has(k)), [], "No English-only strings")
	var turkish := RegEx.create_from_string("[çğıöşüÇĞİÖŞÜ₺]")
	for key in en:
		if key.begins_with("test."):
			continue
		t.assert_true(turkish.search(str(en[key])) == null, "No Turkish letters in English %s" % key)
	# Placeholders must match, or a number would silently vanish in one language
	var holes := RegEx.create_from_string("\\{[a-z_]+\\}")
	for key in en:
		var a := holes.search_all(str(en[key])).map(func(m): return m.get_string())
		var b := holes.search_all(str(tr[key])).map(func(m): return m.get_string())
		a.sort()
		b.sort()
		t.assert_eq(a, b, "Same placeholders in %s" % key)
