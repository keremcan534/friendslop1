extends AnomalyBase

const MAX_BITES := 3

@onready var _title_lbl: Label = $VBox/TitleLabel
@onready var _hint_lbl: Label = $VBox/HintLabel
@onready var _actor: VisualActor = $VBox/Stage/VisualActor
@onready var _scrub_bar: ProgressBar = $VBox/ScrubBar
@onready var _bites_lbl: Label = $VBox/BitesLabel
@onready var _parry_btn: Button = $VBox/Buttons/ParryBtn
@onready var _scrub_btn: Button = $VBox/Buttons/ScrubBtn

var _phase: String = "idle" # idle -> telegraph -> stunned
var _phase_timer: float = 1.6
var _scrub_progress: float = 0.0
var _bites_taken: int = 0

func _ready() -> void:
	size = Vector2(960, 610)
	_parry_btn.pressed.connect(func(): attempt_parry())
	_scrub_btn.pressed.connect(func(): scrub_stunned(0.35))

func setup(def: Dictionary, context: Dictionary = {}) -> void:
	super.setup(def, context)
	_phase = "idle"
	_phase_timer = 1.4
	_scrub_progress = 0.0
	_bites_taken = 0
	if _actor != null:
		_actor.set_entity(anomaly_id if anomaly_id != "" else "chomping_pot")
		_actor.play_state("idle")
	_refresh_ui()

func _process(delta: float) -> void:
	if _is_resolved:
		return
	_phase_timer -= delta
	if _phase == "idle" and _phase_timer <= 0.0:
		_enter_telegraph()
	elif _phase == "telegraph" and _phase_timer <= 0.0:
		_apply_bite()
	elif _phase == "stunned" and _phase_timer <= 0.0:
		_phase = "idle"
		_phase_timer = 1.3
		if _actor != null:
			_actor.play_state("idle")
		_refresh_ui()

func _input(event: InputEvent) -> void:
	if _is_resolved or not visible:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_SPACE:
		attempt_parry()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		attempt_parry()

func _enter_telegraph() -> void:
	_phase = "telegraph"
	_phase_timer = 1.15
	if _actor != null:
		_actor.play_state("telegraph")
		_actor.trigger_squash_stretch(1.4)
	_refresh_ui()

func force_telegraph_for_test() -> void:
	_enter_telegraph()

func trigger_bite_for_test() -> void:
	_apply_bite()

func get_phase() -> String:
	return _phase

func get_bites_taken() -> int:
	return _bites_taken

func attempt_parry() -> bool:
	if _is_resolved:
		return false
	if _phase != "telegraph":
		AudioManager.play_sfx("ui_click")
		return false
	_phase = "stunned"
	_phase_timer = 2.6
	AudioManager.play_sfx("parry_clang", 0.06)
	if _actor != null:
		_actor.play_state("idle")
		_actor.trigger_squash_stretch(1.5)
	_refresh_ui()
	return true

func scrub_stunned(amount: float = 0.35) -> void:
	if _is_resolved or _phase != "stunned":
		return
	var mult := 1.45 if GameState.has_upgrade("fast_sponge") else 1.0
	_scrub_progress = minf(1.0, _scrub_progress + amount * mult)
	AudioManager.play_sfx("scrub", 0.1)
	if _actor != null:
		_actor.trigger_squash_stretch(0.7)
	_refresh_ui()
	if _scrub_progress >= 1.0:
		AudioManager.play_sfx("clean_ding", 0.04)
		var reward := int(anomaly_def.get("base_reward", 18)) + int(anomaly_def.get("tip_bonus", 10))
		_emit_resolution(true, reward, -6.0, 0, false, {})

func _apply_bite() -> void:
	if _is_resolved:
		return
	_bites_taken += 1
	AudioManager.play_sfx("bite_crunch", 0.05)
	if _actor != null:
		_actor.play_state("bite")
		_actor.trigger_squash_stretch(1.8)
	_refresh_ui()
	if _bites_taken >= MAX_BITES:
		_emit_resolution(false, 0, float(anomaly_def.get("fail_threat_delta", 24.0)), 0, true, {})
	else:
		_phase = "idle"
		_phase_timer = 1.4

func _refresh_ui() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = ContentDB.get_anomaly_display_name(anomaly_id)
	_hint_lbl.text = str(LocalizationService.get_locale_bundle("anomalies").get("combat_hint", ""))
	_scrub_bar.value = _scrub_progress * 100.0
	_bites_lbl.text = LocalizationService.tr_key("combat.bites_label", {
		"taken": _bites_taken,
		"max": MAX_BITES,
		"phase": _phase.to_upper()
	})
	_parry_btn.text = LocalizationService.tr_key("shift.parry_btn")
	_parry_btn.disabled = (_phase != "telegraph")
	_scrub_btn.text = LocalizationService.tr_key("combat.scrub_btn")
	_scrub_btn.disabled = (_phase != "stunned")
