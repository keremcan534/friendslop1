extends Control

signal shift_finished(summary: Dictionary)
signal threat_flicker_changed(intensity: float)

const DISH_PLATE_SCENE := preload("res://scenes/shift/dish_plate.tscn")
const DEFAULT_SHIFT_DURATION := 120.0

@onready var _bg_rect: TextureRect = $Background
@onready var _day_label: Label = $TopHUD/DayLabel
@onready var _clock_label: Label = $TopHUD/ClockLabel
@onready var _cash_label: Label = $TopHUD/CashLabel
@onready var _modifier_label: Label = $TopHUD/ModifierLabel
@onready var _service_window: Control = $ServiceWindow
@onready var _dirty_stack_label: Label = $LeftCounter/DirtyStackLabel
@onready var _clean_rack_label: Label = $RightCounter/CleanRackLabel
@onready var _sink_slot: Control = $SinkArea/PrimarySinkSlot
@onready var _side_interrupt_slot: Control = $SinkArea/SideInterruptSlot
@onready var _scrub_hint: Label = $SinkArea/ScrubHintLabel
@onready var _note_panel: PanelContainer = $ShiftNotePanel
@onready var _note_title: Label = $ShiftNotePanel/VBox/NoteTitle
@onready var _note_body: Label = $ShiftNotePanel/VBox/NoteBody
@onready var _note_accept_btn: Button = $ShiftNotePanel/VBox/Buttons/AcceptBtn
@onready var _note_rebel_btn: Button = $ShiftNotePanel/VBox/Buttons/RebelBtn
@onready var _note_obey_btn: Button = $ShiftNotePanel/VBox/Buttons/ObeyBtn
@onready var _jumpscare_overlay: Control = $JumpscareOverlay
@onready var _finish_early_btn: Button = $RightCounter/FinishShiftBtn

var threat_controller: ThreatController = ThreatController.new()
var shift_duration: float = DEFAULT_SHIFT_DURATION
var time_remaining: float = DEFAULT_SHIFT_DURATION
var shift_running: bool = false
var dirty_pile_count: int = 2
var dishes_washed: int = 0
var anomalies_resolved: int = 0
var dish_earnings: int = 0
var anomaly_tips: int = 0
var story_choices: Dictionary = {}

var _active_dish: Node = null
var _active_anomaly: Node = null
var _side_interrupt_node: Node = null
var _pile_spawn_timer: float = 0.0
var _anomaly_counter: int = 0
var _last_spawn_was_anomaly: bool = false
var _normal_dishes_since_anomaly: int = 0
var _last_jumpscare_source: String = ""
var _current_note: Dictionary = {}
var _jumpscared: bool = false
var _shift_emitted: bool = false

func _ready() -> void:
	if ResourceLoader.exists("res://art/backgrounds/kitchen_bg.png"):
		_bg_rect.texture = load("res://art/backgrounds/kitchen_bg.png")
	_service_window.countermeasure_pressed.connect(_on_countermeasure_pressed)
	_jumpscare_overlay.finished.connect(_on_jumpscare_overlay_finished)
	_note_accept_btn.pressed.connect(func(): _dismiss_shift_note(""))
	_note_rebel_btn.pressed.connect(func(): _dismiss_shift_note(str(_current_note.get("flag_rebel", ""))))
	_note_obey_btn.pressed.connect(func(): _dismiss_shift_note(str(_current_note.get("flag_obey", ""))))
	_finish_early_btn.pressed.connect(func(): _complete_shift(false))

	threat_controller.stage_changed.connect(_on_threat_stage_changed)
	threat_controller.jumpscare_triggered.connect(func(): trigger_jumpscare("kitchen_shadow", false))
	if LocalizationService != null:
		LocalizationService.locale_changed.connect(func(_l): _refresh_ui())

func start_shift(custom_duration: float = DEFAULT_SHIFT_DURATION) -> void:
	shift_duration = custom_duration
	time_remaining = shift_duration
	dirty_pile_count = 3
	dishes_washed = 0
	anomalies_resolved = 0
	dish_earnings = 0
	anomaly_tips = 0
	story_choices = {}
	_anomaly_counter = 0
	_last_spawn_was_anomaly = false
	_normal_dishes_since_anomaly = 0
	_last_jumpscare_source = ""
	_jumpscared = false
	_shift_emitted = false
	_pile_spawn_timer = 5.5

	_clear_sink()
	_clear_side_interrupt()

	var season_def := ContentDB.get_season_for_day(GameState.day_in_year)
	threat_controller.reset()
	var rate := float(season_def.get("threat_rate_mult", 1.0))
	if GameState.has_upgrade("warning_bell"):
		rate *= 0.78
	var chef_mod_id := str(GameState.active_day_effects.get("chef_modifier", ""))
	if chef_mod_id != "":
		var mdef := ContentDB.get_chef_modifier_def(chef_mod_id)
		rate *= float(mdef.get("threat_rate_mult", 1.0))
	if bool(GameState.active_day_effects.get("haunted_today", false)):
		rate *= 1.25
		threat_controller.add_threat(18.0)
	threat_controller.rate_multiplier = rate

	AudioManager.set_ambience_stage(0)
	_refresh_ui()

	_current_note = ContentDB.get_shift_note(GameState.get_current_season_id(), GameState.day_in_year, LocalizationService.get_locale())
	if not _current_note.is_empty():
		_show_shift_note(_current_note)
		shift_running = false
	else:
		_note_panel.visible = false
		shift_running = true
		_spawn_next_item()

func _show_shift_note(note: Dictionary) -> void:
	_note_panel.visible = true
	_note_title.text = str(note.get("title", ""))
	_note_body.text = str(note.get("text", ""))
	var has_choice := bool(note.get("has_choice", false))
	_note_accept_btn.visible = not has_choice
	_note_rebel_btn.visible = has_choice
	_note_obey_btn.visible = has_choice
	_note_accept_btn.text = LocalizationService.tr_key("shift.note_accept")
	_note_rebel_btn.text = LocalizationService.tr_key("shift.note_rebel")
	_note_obey_btn.text = LocalizationService.tr_key("shift.note_obey")

func _dismiss_shift_note(chosen_flag: String) -> void:
	AudioManager.play_sfx("ui_click")
	if chosen_flag != "":
		GameState.story_flags[chosen_flag] = true
		story_choices[chosen_flag] = true
	_note_panel.visible = false
	shift_running = true
	_spawn_next_item()

func _process(delta: float) -> void:
	if not shift_running or _jumpscared:
		return
	time_remaining = maxf(0.0, time_remaining - delta)
	_pile_spawn_timer -= delta
	var spawn_interval := 6.5
	if str(GameState.active_day_effects.get("extreme_weather", "")) == "spring_flood":
		spawn_interval = 4.6
	if _pile_spawn_timer <= 0.0:
		_pile_spawn_timer = spawn_interval
		dirty_pile_count = mini(12, dirty_pile_count + 1)

	threat_controller.tick(delta, dirty_pile_count, 4)
	_service_window.update_threat_view(threat_controller.threat, threat_controller.get_stage(), threat_controller.countermeasure_cooldown)
	_refresh_clock_and_counts()

	if time_remaining <= 0.0 and _active_anomaly == null:
		_complete_shift(false)

func _on_countermeasure_pressed() -> void:
	if not shift_running or _jumpscared:
		return
	if threat_controller.activate_countermeasure():
		_service_window.play_shutter_slam()
		_service_window.update_threat_view(threat_controller.threat, threat_controller.get_stage(), threat_controller.countermeasure_cooldown)

func _on_threat_stage_changed(stage: int) -> void:
	AudioManager.set_ambience_stage(stage)
	var flicker := 0.04 + float(stage) * 0.09
	threat_flicker_changed.emit(flicker)

func _spawn_next_item() -> void:
	_clear_sink()
	if _jumpscared or not shift_running:
		return
	if time_remaining <= 0.0:
		_complete_shift(false)
		return
	dirty_pile_count = maxi(1, dirty_pile_count)
	var should_spawn_anomaly := _should_spawn_anomaly_now()
	if should_spawn_anomaly:
		var anomaly_def := _pick_next_anomaly_def()
		if not anomaly_def.is_empty():
			var scene_path := str(anomaly_def.get("scene", ""))
			if ResourceLoader.exists(scene_path):
				var packed: PackedScene = load(scene_path)
				if packed != null:
					var inst = packed.instantiate()
					mount_anomaly(inst, str(anomaly_def.get("archetype", "")))
					if inst.has_method("setup"):
						inst.setup(anomaly_def, {"affinity": GameState.get_affinity(str(anomaly_def.get("id", "")))})
					return
	_spawn_normal_dish()

func should_force_normal_after_anomaly() -> bool:
	return _last_spawn_was_anomaly

func get_last_jumpscare_source() -> String:
	return _last_jumpscare_source

func has_active_sink_item() -> bool:
	return (_active_dish != null and is_instance_valid(_active_dish)) or (_active_anomaly != null and is_instance_valid(_active_anomaly))

func _should_spawn_anomaly_now() -> bool:
	# Always return to normal dishwashing right after an anomaly so players never get trapped in 100% anomalies
	if _last_spawn_was_anomaly:
		return false
	if _normal_dishes_since_anomaly == 0:
		return false
	# Guarantee encountering an anomaly after 1–2 normal dishes so every shift stays lively
	if _normal_dishes_since_anomaly >= 2:
		return true
	var season_def := ContentDB.get_season_for_day(GameState.day_in_year)
	var chance := float(season_def.get("anomaly_chance", 0.3))
	if bool(GameState.active_day_effects.get("haunted_today", false)):
		chance += 0.25
	var chef_mod_id := str(GameState.active_day_effects.get("chef_modifier", ""))
	if chef_mod_id != "":
		chance += float(ContentDB.get_chef_modifier_def(chef_mod_id).get("anomaly_chance_delta", 0.0))
	return randf() < clampf(chance, 0.15, 0.85)

func _pick_next_anomaly_def() -> Dictionary:
	var all := ContentDB.get_all_anomalies()
	if all.is_empty():
		return {}
	# Cycle deterministically through all 5 archetypes across first 5 anomalies so players experience everything
	var idx := (_anomaly_counter + (GameState.day_in_year - 1)) % all.size()
	_anomaly_counter += 1
	return all[idx]

func _spawn_normal_dish() -> void:
	_last_spawn_was_anomaly = false
	threat_controller.active_archetype = ""
	_scrub_hint.visible = true
	var plate = DISH_PLATE_SCENE.instantiate()
	plate.position = _sink_slot.size * 0.5
	_sink_slot.add_child(plate)
	_active_dish = plate
	var season_def := ContentDB.get_season_for_day(GameState.day_in_year)
	var wage := int(season_def.get("base_dish_wage", 5))
	var chef_mod_id := str(GameState.active_day_effects.get("chef_modifier", ""))
	var scrub_mult := 1.45 if GameState.has_upgrade("fast_sponge") else 1.0
	if chef_mod_id != "":
		var mdef := ContentDB.get_chef_modifier_def(chef_mod_id)
		wage += int(mdef.get("wage_bonus", 0))
		scrub_mult *= float(mdef.get("scrub_speed_mult", 1.0))
	plate.setup(wage, scrub_mult)
	plate.cleaned.connect(_on_normal_dish_cleaned)
	_maybe_spawn_side_interrupt()

func _on_normal_dish_cleaned(wage: int) -> void:
	dishes_washed += 1
	_normal_dishes_since_anomaly += 1
	dish_earnings += wage
	dirty_pile_count = maxi(0, dirty_pile_count - 1)
	_refresh_clock_and_counts()
	call_deferred("_spawn_next_item")

func mount_anomaly(anomaly_node: Node, archetype: String) -> void:
	_clear_sink()
	_last_spawn_was_anomaly = true
	_normal_dishes_since_anomaly = 0
	_scrub_hint.visible = false
	threat_controller.active_archetype = archetype
	_active_anomaly = anomaly_node
	_sink_slot.add_child(anomaly_node)
	if anomaly_node.has_signal("resolved"):
		anomaly_node.resolved.connect(_on_anomaly_resolved)
	if anomaly_node.has_signal("threat_pulse"):
		anomaly_node.threat_pulse.connect(func(d: float): threat_controller.add_threat(d))

func _on_anomaly_resolved(result: Dictionary) -> void:
	var aid := str(result.get("anomaly_id", ""))
	var affinity_delta := int(result.get("affinity_delta", 0))
	if aid != "" and affinity_delta != 0:
		GameState.add_affinity(aid, affinity_delta)

	if bool(result.get("trigger_jumpscare", false)):
		trigger_jumpscare(aid if aid != "" else "kitchen_shadow", false)
		return

	var threat_delta := float(result.get("threat_delta", 0.0))
	if threat_delta != 0.0:
		threat_controller.add_threat(threat_delta)

	_last_spawn_was_anomaly = true
	_normal_dishes_since_anomaly = 0
	if bool(result.get("success", false)):
		anomalies_resolved += 1
		anomaly_tips += int(result.get("reward", 0))
		dirty_pile_count = maxi(0, dirty_pile_count - 1)

	var effect: Dictionary = result.get("special_effect", {})
	apply_special_effect(effect)
	threat_controller.active_archetype = ""
	_refresh_clock_and_counts()
	call_deferred("_spawn_next_item")

func apply_special_effect(effect: Dictionary) -> void:
	if effect.is_empty():
		return
	if effect.has("bonus_cash"):
		anomaly_tips += int(effect["bonus_cash"])
	if bool(effect.get("erase_seasonal_bill", false)):
		GameState.active_day_effects["erase_seasonal_bill"] = true
	if bool(effect.get("freeze_threat", false)):
		threat_controller.frozen_for_shift = true
	if effect.has("threat_slow_seconds"):
		threat_controller.apply_slow_buff(float(effect["threat_slow_seconds"]))
	if bool(effect.get("next_day_haunted", false)):
		GameState.active_day_effects["next_day_haunted"] = true

func _maybe_spawn_side_interrupt() -> void:
	if not bool(GameState.active_day_effects.get("enable_dual_anomaly", false)):
		return
	if _side_interrupt_node != null:
		return
	if ResourceLoader.exists("res://scenes/shift/side_interrupt_banner.tscn") and randf() < 0.45:
		var packed: PackedScene = load("res://scenes/shift/side_interrupt_banner.tscn")
		if packed != null:
			_side_interrupt_node = packed.instantiate()
			_side_interrupt_slot.add_child(_side_interrupt_node)
			if _side_interrupt_node.has_signal("threat_tick"):
				_side_interrupt_node.threat_tick.connect(func(d: float): threat_controller.add_threat(d))
			if _side_interrupt_node.has_signal("dismissed"):
				_side_interrupt_node.dismissed.connect(func(): _clear_side_interrupt())
			if _side_interrupt_node.has_method("trigger_interrupt"):
				_side_interrupt_node.trigger_interrupt()

func trigger_jumpscare(source_id: String = "kitchen_shadow", instant: bool = false) -> void:
	if _jumpscared:
		return
	_jumpscared = true
	_last_jumpscare_source = source_id
	shift_running = false
	_clear_sink()
	_clear_side_interrupt()
	AudioManager.stop_all_ambience()
	_jumpscare_overlay.trigger(source_id, instant)

func _on_jumpscare_overlay_finished() -> void:
	_complete_shift(true)

func _complete_shift(was_jumpscared: bool) -> void:
	if _shift_emitted:
		return
	_shift_emitted = true
	shift_running = false
	_clear_sink()
	_clear_side_interrupt()
	AudioManager.stop_all_ambience()
	var fam_cfg := ContentDB.get_family_config()
	var fine := int(fam_cfg.get("hospital_fine_on_jumpscare", 22)) if was_jumpscared else 0
	var summary := {
		"dishes_washed": dishes_washed,
		"anomalies_resolved": anomalies_resolved,
		"dish_earnings": dish_earnings,
		"anomaly_tips": anomaly_tips,
		"jumpscared": was_jumpscared,
		"hospital_fine": fine,
		"story_choices": story_choices.duplicate(true)
	}
	GameState.last_shift_summary = summary
	GameState.cash += dish_earnings + anomaly_tips
	shift_finished.emit(summary)

func _clear_sink() -> void:
	if _active_dish != null and is_instance_valid(_active_dish):
		if _active_dish.get_parent() != null:
			_active_dish.get_parent().remove_child(_active_dish)
		_active_dish.queue_free()
	_active_dish = null
	if _active_anomaly != null and is_instance_valid(_active_anomaly):
		if _active_anomaly.get_parent() != null:
			_active_anomaly.get_parent().remove_child(_active_anomaly)
		_active_anomaly.queue_free()
	_active_anomaly = null

func _clear_side_interrupt() -> void:
	if _side_interrupt_node != null and is_instance_valid(_side_interrupt_node):
		_side_interrupt_node.queue_free()
	_side_interrupt_node = null

func _refresh_ui() -> void:
	if _day_label == null:
		return
	var season_name := LocalizationService.tr_key("season." + GameState.get_current_season_id())
	_day_label.text = LocalizationService.tr_key("shift.day_header", {
		"year": GameState.year,
		"day": GameState.day_in_year,
		"season": season_name
	})
	_scrub_hint.text = LocalizationService.tr_key("shift.scrub_hint")
	_finish_early_btn.text = LocalizationService.tr_key("shift.end_now")
	var mod_parts: Array[String] = []
	var cm := str(GameState.active_day_effects.get("chef_modifier", ""))
	if cm != "":
		mod_parts.append(LocalizationService.tr_key("modifier." + cm))
	var ew := str(GameState.active_day_effects.get("extreme_weather", ""))
	if ew != "":
		mod_parts.append(LocalizationService.tr_key("weather." + ew))
	_modifier_label.text = " | ".join(mod_parts)
	_refresh_clock_and_counts()

func _refresh_clock_and_counts() -> void:
	var mins := int(time_remaining) / 60
	var secs := int(time_remaining) % 60
	_clock_label.text = "%02d:%02d" % [mins, secs]
	var sym := LocalizationService.tr_key("currency.symbol")
	_cash_label.text = "%s%d (+%s%d)" % [sym, GameState.cash, sym, dish_earnings + anomaly_tips]
	_dirty_stack_label.text = LocalizationService.tr_key("shift.dirty_stack", {"count": dirty_pile_count})
	_clean_rack_label.text = LocalizationService.tr_key("shift.clean_rack", {"count": dishes_washed + anomalies_resolved})
	if _finish_early_btn != null:
		_finish_early_btn.disabled = (dishes_washed + anomalies_resolved < 1 and time_remaining > 0.0)
