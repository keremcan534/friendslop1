extends Control
## Kitchen shift screen. A thin view over KitchenShiftController: it turns input into controller
## calls and controller state into pictures, sound and captions. Rules live in the controller.

signal shift_finished(summary: Dictionary)
signal threat_flicker_changed(intensity: float)

const DISH_PLATE_SCENE := preload("res://scenes/shift/dish_plate.tscn")
const SIDE_INTERRUPT_SCENE := preload("res://scenes/shift/side_interrupt_banner.tscn")
const PAN_KEYS := {KEY_A: -1, KEY_LEFT: -1, KEY_Q: -1, KEY_D: 1, KEY_RIGHT: 1, KEY_E: 1}
const PROP_KEYS := {
	KEY_W: "W", KEY_UP: "W", KEY_S: "S", KEY_DOWN: "S",
	KEY_1: "1", KEY_2: "2", KEY_3: "3", KEY_4: "4", KEY_5: "5", KEY_6: "6", KEY_7: "7",
	KEY_KP_1: "1", KEY_KP_2: "2", KEY_KP_3: "3", KEY_KP_4: "4", KEY_KP_5: "5", KEY_KP_6: "6", KEY_KP_7: "7"
}
const TOOL_SFX := {"service_bell": "bell", "dirty_rag": "rag_splash", "shutter_slam": "shutter_slam"}
## A stalled frame must not let a grace window expire unseen.
const MAX_STEP := 0.1
const MESSAGE_SECONDS := 2.4

@onready var _room: KitchenRoom = $Room
@onready var _peephole: PeepholeView = $PeepholeView
@onready var _hud: Control = $HUD
@onready var _left_panel: ColorRect = $HUD/LeftPanel
@onready var _day_label: Label = $HUD/DayLabel
@onready var _modifier_label: Label = $HUD/ModifierLabel
@onready var _clock_label: Label = $HUD/ClockLabel
@onready var _cash_label: Label = $HUD/CashLabel
@onready var _count_label: Label = $HUD/CountLabel
@onready var _finish_early_btn: Button = $HUD/FinishShiftBtn
@onready var _captions_btn: Button = $HUD/CaptionsBtn
@onready var _captions: CaptionStrip = $HUD/CaptionStrip
@onready var _noise_dial: BrassDial = $HUD/NoiseDial
@onready var _shadow_dial: BrassDial = $HUD/ShadowDial
@onready var _left_arrow: EdgeArrow = $HUD/LeftArrow
@onready var _right_arrow: EdgeArrow = $HUD/RightArrow
@onready var _hint_label: Label = $HUD/HintLabel
@onready var _side_interrupt_slot: Control = $HUD/SideInterruptSlot
@onready var _note_panel: PanelContainer = $ShiftNotePanel
@onready var _note_title: Label = $ShiftNotePanel/Margin/VBox/NoteTitle
@onready var _note_body: Label = $ShiftNotePanel/Margin/VBox/NoteBody
@onready var _briefing_label: Label = $ShiftNotePanel/Margin/VBox/BriefingLabel
@onready var _note_accept_btn: Button = $ShiftNotePanel/Margin/VBox/Buttons/AcceptBtn
@onready var _note_rebel_btn: Button = $ShiftNotePanel/Margin/VBox/Buttons/RebelBtn
@onready var _note_obey_btn: Button = $ShiftNotePanel/Margin/VBox/Buttons/ObeyBtn
@onready var _jumpscare_overlay: Control = $JumpscareOverlay

var controller := KitchenShiftController.new()
var threat_controller: ThreatController:
	get: return controller.threat
var dishes_washed: int:
	get: return controller.dishes_washed
	set(value): controller.dishes_washed = value
var anomalies_resolved: int:
	get: return controller.anomalies_resolved
var time_remaining: float:
	get: return controller.time_remaining
var story_choices: Dictionary = {}

var _active_dish: Node = null
var _active_anomaly: Node = null
var _side_interrupt_node: Node = null
## Anomalies put into the sink this shift, finished or not.
var _anomaly_counter: int = 0
var _current_note: Dictionary = {}
var _new_threats: Array[String] = []
var _shift_emitted: bool = false
var _instant_jumpscare: bool = false
var _held_key: Key = KEY_NONE
var _message: String = ""
var _message_left: float = 0.0

func _ready() -> void:
	_room.action_pressed.connect(_on_action_pressed)
	_room.action_released.connect(_on_action_released)
	_left_arrow.pressed.connect(_pan.bind(-1))
	_right_arrow.pressed.connect(_pan.bind(1))
	_captions_btn.pressed.connect(_toggle_captions)
	_finish_early_btn.pressed.connect(_complete_shift.bind(false))
	_note_accept_btn.pressed.connect(func(): _dismiss_shift_note(""))
	_note_rebel_btn.pressed.connect(func(): _dismiss_shift_note(str(_current_note.get("flag_rebel", ""))))
	_note_obey_btn.pressed.connect(func(): _dismiss_shift_note(str(_current_note.get("flag_obey", ""))))
	_jumpscare_overlay.finished.connect(_on_jumpscare_overlay_finished)

	controller.view_changed.connect(_on_view_changed)
	controller.sink_item_changed.connect(_on_sink_item_changed)
	controller.batch_pulled.connect(_on_batch_pulled)
	controller.plate_banked.connect(_on_plates_banked)
	controller.cue.connect(_on_cue)
	controller.light_changed.connect(_on_light_changed)
	controller.jumpscare_triggered.connect(_on_jumpscare)
	controller.time_expired.connect(_complete_shift.bind(false))
	controller.threat.stage_changed.connect(_on_threat_stage_changed)
	LocalizationService.locale_changed.connect(_on_locale_changed)
	SettingsService.changed.connect(_on_setting_changed)

func _exit_tree() -> void:
	AudioManager.stop_all_loops()

func start_shift(custom_duration: float = 0.0) -> void:
	story_choices = {}
	_anomaly_counter = 0
	_shift_emitted = false
	_instant_jumpscare = false
	_held_key = KEY_NONE
	_message_left = 0.0
	_clear_sink()
	_clear_side_interrupt()
	_captions.clear()

	controller.setup(ShiftTuning.build(GameState.day_in_year, GameState.year, GameState.owned_upgrades, GameState.active_day_effects))
	if custom_duration > 0.0:
		controller.time_remaining = custom_duration
	_room.bind(controller)
	_peephole.bind(controller)
	var threat_cfg: Dictionary = controller.tuning["kitchen_threat"]
	_shadow_dial.set_zones(float(threat_cfg["dial_warn_at"]), float(threat_cfg["dial_critical_at"]))
	var noise_cfg: Dictionary = controller.tuning["noise"]
	_noise_dial.set_zones(float(noise_cfg["dial_warn_at"]), float(noise_cfg["dial_critical_at"]))
	_on_view_changed(controller.view)
	AudioManager.set_ambience_stage(0)

	_current_note = ContentDB.get_shift_note(GameState.get_current_season_id(), GameState.day_in_year, LocalizationService.get_locale())
	_new_threats = ShiftTuning.get_new_threats_today(GameState.day_in_year, GameState.year)
	_refresh_texts()
	_refresh_hud(0.0)
	if _current_note.is_empty() and _new_threats.is_empty():
		_note_panel.visible = false
		controller.begin()
	else:
		_note_panel.visible = true

func _process(delta: float) -> void:
	if controller.running:
		controller.advance(minf(delta, MAX_STEP))
	if _shift_emitted or controller.tuning.is_empty():
		return
	_room.refresh(delta)
	_peephole.refresh(delta)
	_captions.advance(delta)
	_refresh_hud(delta)
	_refresh_loops()
	if _active_dish != null:
		_active_dish.accepts_input = _can_scrub()

# --- Chef's note and briefing ----------------------------------------------------------------

func _refresh_note() -> void:
	var has_note := not _current_note.is_empty()
	var has_choice := has_note and bool(_current_note.get("has_choice", false))
	_note_title.text = str(_current_note.get("title", "")) if has_note else LocalizationService.tr_key("shift.briefing_title")
	_note_body.visible = has_note
	_note_body.text = str(_current_note.get("text", ""))
	_note_accept_btn.visible = not has_choice
	_note_rebel_btn.visible = has_choice
	_note_obey_btn.visible = has_choice
	_note_accept_btn.text = LocalizationService.tr_key("shift.note_accept")
	_note_rebel_btn.text = LocalizationService.tr_key("shift.note_rebel")
	_note_obey_btn.text = LocalizationService.tr_key("shift.note_obey")
	var lines: Array[String] = []
	if has_note and not _new_threats.is_empty():
		lines.append(LocalizationService.tr_key("shift.briefing_title"))
	for id in _new_threats:
		lines.append("• " + LocalizationService.tr_key("briefing." + id))
	_briefing_label.visible = not lines.is_empty()
	_briefing_label.text = "\n".join(lines)

func _dismiss_shift_note(chosen_flag: String) -> void:
	AudioManager.play_sfx("ui_click")
	if chosen_flag != "":
		GameState.story_flags[chosen_flag] = true
		story_choices[chosen_flag] = true
	_note_panel.visible = false
	controller.begin()

# --- Input -----------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not controller.running:
		return
	if event is InputEventMouseButton:
		# Any click at all gives the player away to a listening mimic, wherever it lands.
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			controller.notify_stray_input()
	elif event is InputEventKey and not event.echo:
		_handle_key(event)

func _handle_key(event: InputEventKey) -> void:
	var key := event.keycode if event.keycode != KEY_NONE else event.physical_keycode
	if not event.pressed:
		if key == _held_key:
			_held_key = KEY_NONE
			_release_everything()
		return
	if PAN_KEYS.has(key):
		_pan(PAN_KEYS[key])
	elif PROP_KEYS.has(key):
		var prop := _room.find_action_by_key(controller.view, PROP_KEYS[key])
		if prop == null:
			return
		if prop.is_hold:
			_held_key = key
		_on_action_pressed(prop.action)
	elif key == KEY_C:
		_toggle_captions()

func _pan(direction: int) -> void:
	controller.pan(direction)

func _on_action_pressed(action: String) -> void:
	match action:
		"light_switch":
			if controller.toggle_light():
				AudioManager.play_cue("light_switch", "LEFT")
		"broom":
			if controller.swing_broom():
				_room.play_pulse("broom")
				AudioManager.play_cue("broom_bang", "RIGHT", -7.0 if GameState.has_upgrade("wrapped_broom") else 0.0)
		"valve":
			controller.set_valve_held(true)
		"bank_rack":
			controller.bank_rack()
		"peephole":
			controller.set_peeking(true)
		"wipe_glass":
			if controller.wipe_glass():
				AudioManager.play_cue("glass_wipe", "CENTER")
		"pull_shutter":
			_pull_shutter()
		"drain":
			if controller.pull_drain():
				AudioManager.play_cue("drain_gurgle", "CENTER")
		_:
			_press_tool(action)

func _on_action_released(_action: String) -> void:
	_release_everything()

func _release_everything() -> void:
	controller.set_valve_held(false)
	controller.set_peeking(false)
	controller.release_tool()

func _pull_shutter() -> void:
	match controller.pull_shutter():
		"opening":
			_room.play_pulse("handle")
			AudioManager.play_cue("shutter_pull", "CENTER", -5.0 if GameState.has_upgrade("oiled_shutter") else 0.0)
		"full":
			_show_message("shift.msg_sink_full")

func _press_tool(tool_id: String) -> void:
	var result := controller.press_tool(tool_id)
	if result in ["blocked", "busy"]:
		return
	if TOOL_SFX.has(tool_id):
		_room.play_pulse(tool_id)
		AudioManager.play_cue(TOOL_SFX[tool_id], "CENTER")
	if tool_id == ShutterController.TOOL_STAY_STILL and result == "no_target":
		_show_message("shift.msg_nothing_listening")

func _can_scrub() -> bool:
	return controller.running and controller.view == "CENTER" and not controller.shutter.is_peeking()

func _toggle_captions() -> void:
	AudioManager.play_sfx("ui_click")
	SettingsService.toggle("captions_enabled")

# --- Controller events -----------------------------------------------------------------------

func _on_view_changed(view: String) -> void:
	_room.look_at_view(view, DisplayServer.get_name() == "headless" or SettingsService.is_motion_reduced())
	_refresh_arrows()

func _refresh_arrows() -> void:
	if controller.tuning.is_empty():
		return
	var views: Array = controller.tuning["shift"]["views"]
	var index := views.find(controller.view)
	_left_arrow.visible = index > 0
	_right_arrow.visible = index < views.size() - 1
	if index > 0:
		_left_arrow.set_target(LocalizationService.tr_key("caption.side." + str(views[index - 1])))
	if index < views.size() - 1:
		_right_arrow.set_target(LocalizationService.tr_key("caption.side." + str(views[index + 1])))

func _on_cue(cue_id: String, monster_id: String) -> void:
	var def := ContentDB.get_shift_cue(cue_id)
	var sfx := str(def["sfx"])
	var text_key := "caption." + cue_id
	if cue_id == "shutter_arrival" or cue_id == "shutter_rattle":
		_room.play_pulse("sill")
	# Once the player knows who is out there, its reminders use its own voice.
	if cue_id == "shutter_tell" or (cue_id == "shutter_rattle" and controller.shutter.is_revealed()):
		sfx = str(controller.shutter.get_threat_def(monster_id)["tell_audio"])
		text_key = "caption.tell." + monster_id
	var wall := str(def["wall"])
	if sfx != "":
		AudioManager.play_cue(sfx, wall)
	_captions.show_cue(cue_id, wall, LocalizationService.tr_key(text_key), float(def["seconds"]), bool(def["urgent"]))
	if bool(def["pulse"]):
		_pulse_edge(wall, bool(def["urgent"]))

func _pulse_edge(wall: String, urgent: bool) -> void:
	var views: Array = controller.tuning["shift"]["views"]
	var side := views.find(wall) - views.find(controller.view)
	if side < 0:
		_left_arrow.pulse(urgent)
	elif side > 0:
		_right_arrow.pulse(urgent)

func _on_light_changed(_is_on: bool) -> void:
	if _active_dish != null:
		_active_dish.set_scrub_multiplier(controller.get_scrub_multiplier())

func _on_batch_pulled(items: Array) -> void:
	AudioManager.play_cue("plate_clink", "CENTER")
	_show_message("shift.msg_batch", {"count": items.size()})

func _on_plates_banked(_count: int, payout: int) -> void:
	AudioManager.play_cue("register_ching", "RIGHT")
	_float_text("+%s%d" % [LocalizationService.tr_key("currency.symbol"), payout], Vector2(1570, 420))

func _on_threat_stage_changed(stage: int) -> void:
	AudioManager.set_ambience_stage(stage)
	threat_flicker_changed.emit(0.04 + float(stage) * 0.09)

# --- Sink ------------------------------------------------------------------------------------

func _on_sink_item_changed(_item: Dictionary) -> void:
	# The finished plate is still inside its own input callback, so swap it afterwards.
	_sync_sink.call_deferred()

func _sync_sink() -> void:
	_clear_sink()
	if controller.jumpscared or controller.current_item.is_empty():
		return
	if controller.is_anomaly_active():
		_mount_anomaly(ContentDB.get_anomaly_def(str(controller.current_item["id"])))
	else:
		_mount_dish()

func _mount_dish() -> void:
	var plate = DISH_PLATE_SCENE.instantiate()
	_room.sink_slot.add_child(plate)
	_active_dish = plate
	plate.setup(int(controller.tuning["wage"]), controller.get_scrub_multiplier())
	plate.stroke_length = float(controller.tuning["scrub"]["stroke_length_px"])
	plate.accepts_input = _can_scrub()
	plate.scrub_moved.connect(_on_scrub_moved)
	plate.cleaned.connect(_on_normal_dish_cleaned)
	_maybe_spawn_side_interrupt()

func _mount_anomaly(def: Dictionary) -> void:
	var packed := load(str(def.get("scene", ""))) as PackedScene
	if packed == null:
		push_error("Anomaly scene missing for %s" % str(def.get("id", "?")))
		controller.current_item = {"type": "normal"}
		_mount_dish()
		return
	_anomaly_counter += 1
	_active_anomaly = packed.instantiate()
	_room.anomaly_slot.add_child(_active_anomaly)
	_active_anomaly.resolved.connect(_on_anomaly_resolved)
	_active_anomaly.threat_pulse.connect(controller.add_anomaly_threat)
	_active_anomaly.setup(def, {"affinity": GameState.get_affinity(str(def.get("id", "")))})

func _on_scrub_moved(distance: float, seconds: float) -> void:
	controller.scrub(distance, seconds)

func _on_normal_dish_cleaned(wage: int) -> void:
	AudioManager.play_cue("plate_clink", "RIGHT", -8.0)
	controller.complete_dish(wage)

func _on_anomaly_resolved(result: Dictionary) -> void:
	var anomaly_id := str(result.get("anomaly_id", ""))
	var affinity_delta := int(result.get("affinity_delta", 0))
	if anomaly_id != "" and affinity_delta != 0:
		GameState.add_affinity(anomaly_id, affinity_delta)
	controller.resolve_anomaly(result)
	if not controller.jumpscared:
		_apply_run_effects(result.get("special_effect", {}))

func apply_special_effect(effect: Dictionary) -> void:
	controller.apply_special_effect(effect)
	_apply_run_effects(effect)

## The parts of a wish that outlive the shift.
func _apply_run_effects(effect: Dictionary) -> void:
	for flag in ["erase_seasonal_bill", "next_day_haunted"]:
		if bool(effect.get(flag, false)):
			GameState.active_day_effects[flag] = true

func should_force_normal_after_anomaly() -> bool:
	return controller.last_item_was_anomaly

func has_active_sink_item() -> bool:
	return _active_dish != null or _active_anomaly != null

func _clear_sink() -> void:
	for node in [_active_dish, _active_anomaly]:
		if node != null and is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_active_dish = null
	_active_anomaly = null

func _maybe_spawn_side_interrupt() -> void:
	if not bool(GameState.active_day_effects.get("enable_dual_anomaly", false)):
		return
	if _side_interrupt_node != null or randf() >= 0.45:
		return
	_side_interrupt_node = SIDE_INTERRUPT_SCENE.instantiate()
	_side_interrupt_slot.add_child(_side_interrupt_node)
	_side_interrupt_node.threat_tick.connect(controller.threat.add_threat)
	_side_interrupt_node.dismissed.connect(_clear_side_interrupt)
	_side_interrupt_node.trigger_interrupt()

func _clear_side_interrupt() -> void:
	if _side_interrupt_node != null and is_instance_valid(_side_interrupt_node):
		_side_interrupt_node.queue_free()
	_side_interrupt_node = null

# --- End of shift ----------------------------------------------------------------------------

func get_last_jumpscare_source() -> String:
	return controller.jumpscare_attribution

func trigger_jumpscare(source_id: String = "kitchen_shadow", instant: bool = false) -> void:
	_instant_jumpscare = instant
	controller.trigger_jumpscare(source_id)

func _on_jumpscare(attribution: String) -> void:
	_clear_sink()
	_clear_side_interrupt()
	_captions.clear()
	_note_panel.visible = false
	_peephole.visible = false
	_hud.visible = false
	AudioManager.stop_all_ambience()
	AudioManager.stop_all_loops()
	_jumpscare_overlay.trigger(attribution, _instant_jumpscare)

func _on_jumpscare_overlay_finished() -> void:
	_complete_shift(true)

func _complete_shift(was_jumpscared: bool) -> void:
	if _shift_emitted:
		return
	_shift_emitted = true
	controller.stop()
	controller.settle_rack()
	_clear_sink()
	_clear_side_interrupt()
	AudioManager.stop_all_ambience()
	AudioManager.stop_all_loops()
	var fine := int(ContentDB.get_family_config().get("hospital_fine_on_jumpscare", 22)) if was_jumpscared else 0
	var summary := {
		"dishes_washed": controller.dishes_washed,
		"anomalies_resolved": controller.anomalies_resolved,
		"dish_earnings": controller.dish_earnings,
		"anomaly_tips": controller.anomaly_tips,
		"rack_bonus": controller.rack_bonus,
		"jumpscared": was_jumpscared,
		"jumpscare_source": controller.jumpscare_attribution,
		"hospital_fine": fine,
		"story_choices": story_choices.duplicate(true)
	}
	GameState.last_shift_summary = summary
	GameState.cash += controller.get_total_earned()
	shift_finished.emit(summary)

# --- HUD -------------------------------------------------------------------------------------

func _on_locale_changed(_locale: String) -> void:
	_current_note = ContentDB.get_shift_note(GameState.get_current_season_id(), GameState.day_in_year, LocalizationService.get_locale())
	_refresh_texts()

func _on_setting_changed(_key: String, _value: Variant) -> void:
	if not SettingsService.are_captions_enabled():
		_captions.clear()
	_refresh_captions_button()

func _refresh_texts() -> void:
	_day_label.text = LocalizationService.tr_key("shift.day_header", {
		"year": GameState.year,
		"day": GameState.day_in_year,
		"season": LocalizationService.tr_key("season." + GameState.get_current_season_id())
	})
	var parts: Array[String] = []
	for pair in [["chef_modifier", "modifier."], ["extreme_weather", "weather."]]:
		var id := str(GameState.active_day_effects.get(pair[0], ""))
		if id != "":
			parts.append(LocalizationService.tr_key(pair[1] + id))
	_modifier_label.text = " | ".join(parts)
	_left_panel.size.y = 44.0 if parts.is_empty() else 78.0
	_finish_early_btn.text = LocalizationService.tr_key("shift.end_now")
	_message_left = 0.0
	_captions.clear()
	_noise_dial.refresh_text()
	_shadow_dial.refresh_text()
	_refresh_arrows()
	_refresh_captions_button()
	_refresh_note()
	_room.refresh_texts()

func _refresh_captions_button() -> void:
	_captions_btn.text = LocalizationService.tr_key("settings.captions_on" if SettingsService.are_captions_enabled() else "settings.captions_off")

func _refresh_hud(delta: float) -> void:
	var seconds := int(ceilf(controller.time_remaining))
	_clock_label.text = "%02d:%02d" % [seconds / 60, seconds % 60]
	var symbol := LocalizationService.tr_key("currency.symbol")
	_cash_label.text = "%s%d (+%s%d)" % [symbol, GameState.cash, symbol, controller.get_total_earned()]
	_count_label.text = "%s   %s" % [
		LocalizationService.tr_key("shift.dirty_stack", {"count": controller.get_dirty_count()}),
		LocalizationService.tr_key("shift.clean_rack", {"count": controller.dishes_washed})
	]
	_noise_dial.set_ratio(controller.noise.level / 100.0)
	_shadow_dial.set_ratio(controller.threat.threat / 100.0)
	_right_arrow.set_badge(controller.rack.plates.size(), controller.rack.has_full_bundle())
	_finish_early_btn.disabled = not controller.running or controller.dishes_washed + controller.anomalies_resolved < 1
	_message_left = maxf(0.0, _message_left - delta)
	_hint_label.text = _message if _message_left > 0.0 else _get_hint()
	# The anomaly card and the peephole have their own text in that spot.
	var spot_taken := controller.shutter.is_peeking() or (controller.view == "CENTER" and controller.is_anomaly_active())
	_hint_label.visible = _hint_label.text != "" and controller.running and not spot_taken

func _get_hint() -> String:
	if not controller.is_light_on():
		return LocalizationService.tr_key("shift.hint_shorted" if controller.door.is_shorted() else "shift.hint_dark")
	if controller.view != "CENTER":
		return ""
	if controller.get_dirty_count() == 0:
		return LocalizationService.tr_key("shift.hint_empty")
	if controller.threat.get_stage() >= 2:
		return LocalizationService.tr_key("shift.threat_high")
	return LocalizationService.tr_key("shift.scrub_hint") if controller.dishes_washed < 2 else ""

func _show_message(key: String, vars: Dictionary = {}) -> void:
	_message = LocalizationService.tr_key(key, vars)
	_message_left = MESSAGE_SECONDS

func _float_text(value: String, at: Vector2) -> void:
	var label := Label.new()
	label.text = value
	label.position = at
	label.add_theme_font_size_override("font_size", 52)
	label.add_theme_color_override("font_color", Ink.GLOW)
	label.add_theme_color_override("font_outline_color", Ink.LINE)
	label.add_theme_constant_override("outline_size", 14)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(label)
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", at.y - 110.0, 0.9)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)

## Sustained sounds follow the state, so they stop however the action ended.
func _refresh_loops() -> void:
	var live := controller.running
	_set_loop("steam_vent", "RIGHT", live and controller.pressure.venting, -6.0)
	_set_loop("harmonica_riff", "CENTER", live and controller.shutter.get_held_tool() == "harmonica", -2.0)
	var hum := -16.0 if controller.view == "LEFT" else -26.0
	if float(controller.tuning["door"]["heater_cut_linger_multiplier"]) > 1.0:
		hum += 6.0
	_set_loop("heater_hum", "LEFT", live and controller.is_light_on(), hum)

func _set_loop(sfx_id: String, wall: String, on: bool, volume_db: float) -> void:
	if on:
		AudioManager.start_loop(sfx_id, wall, volume_db)
	else:
		AudioManager.stop_loop(sfx_id)
