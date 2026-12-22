extends AnomalyBase

@onready var _title_lbl: Label = $VBox/TitleLabel
@onready var _speech_lbl: Label = $VBox/SpeechLabel
@onready var _actor: VisualActor = $VBox/Stage/VisualActor
@onready var _rub_bar: ProgressBar = $VBox/RubBar
@onready var _rub_btn: Button = $VBox/RubBtn
@onready var _wishes_box: VBoxContainer = $VBox/Wishes
@onready var _confirm_btn: Button = $VBox/ConfirmOutcomeBtn

var _rub_progress: float = 0.0
var _genie_emerged: bool = false
var _genie_data: Dictionary = {}
var _wishes: Array = []
var _pending_result: Dictionary = {}
var _dragging: bool = false

func _ready() -> void:
	size = Vector2(960, 610)
	_rub_btn.pressed.connect(func(): rub_lamp(0.35))
	_confirm_btn.pressed.connect(func(): confirm_outcome())
	for i in range(3):
		var btn: Button = _wishes_box.get_child(i)
		var idx := i
		btn.pressed.connect(func():
			if idx < _wishes.size():
				select_wish(str(_wishes[idx].get("id", "")))
		)

func setup(def: Dictionary, context: Dictionary = {}) -> void:
	super.setup(def, context)
	_rub_progress = 0.0
	_genie_emerged = false
	_pending_result = {}
	_genie_data = ContentDB.get_genie_data(LocalizationService.get_locale())
	_wishes = _genie_data.get("wishes", [])
	if _actor != null:
		_actor.set_entity("magic_lamp")
		_actor.play_state("idle")
	_refresh_ui()

func _input(event: InputEvent) -> void:
	if _is_resolved or _genie_emerged or not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
	elif event is InputEventMouseMotion and _dragging:
		var local_p := get_local_mouse_position()
		if Rect2(Vector2(260, 70), Vector2(440, 260)).has_point(local_p):
			rub_lamp(0.08)

func is_genie_emerged() -> bool:
	return _genie_emerged

func rub_lamp(amount: float = 0.35) -> float:
	if _genie_emerged or _is_resolved:
		return 1.0
	var mult := 1.45 if GameState.has_upgrade("fast_sponge") else 1.0
	_rub_progress = minf(1.0, _rub_progress + amount * mult)
	AudioManager.play_sfx("scrub", 0.1)
	if _actor != null:
		_actor.trigger_squash_stretch(0.8)
	if _rub_progress >= 1.0:
		_genie_emerged = true
		AudioManager.play_sfx("genie_whoosh", 0.05)
		if _actor != null:
			_actor.set_entity("genie")
			_actor.play_state("idle")
			_actor.trigger_squash_stretch(1.6)
	_refresh_ui()
	return _rub_progress

func select_wish(wish_id: String, forced_outcome: String = "") -> void:
	if not _genie_emerged or _is_resolved or not _pending_result.is_empty():
		return
	var wish_entry := {}
	for w in _wishes:
		if str(w.get("id", "")) == wish_id:
			wish_entry = w
			break
	if wish_entry.is_empty():
		return

	var outcome := forced_outcome
	if outcome == "":
		var roll := randf()
		if roll < 0.50:
			outcome = "accepted"
		elif roll < 0.78:
			outcome = "monkey_paw"
		else:
			outcome = "refused"

	var effect: Dictionary = {}
	var reward := 0
	var line := ""

	if outcome == "refused":
		line = str(wish_entry.get("refused_text", ""))
		AudioManager.play_sfx("bite_crunch", 0.08)
	else:
		match wish_id:
			"fill_register":
				effect["bonus_cash"] = 45
				reward = 45
			"erase_seasonal_bill":
				effect["erase_seasonal_bill"] = true
			"silence_kitchen":
				effect["freeze_threat"] = true
		if outcome == "monkey_paw":
			effect["next_day_haunted"] = true
			line = str(wish_entry.get("monkey_paw_text", ""))
			AudioManager.play_sfx("genie_whoosh", 0.12)
		else:
			line = str(wish_entry.get("accepted_text", ""))
			AudioManager.play_sfx("clean_ding", 0.05)

	_pending_result = {
		"success": outcome != "refused",
		"reward": reward if wish_id != "fill_register" else 0, # bonus_cash applied via special_effect
		"effect": effect,
		"line": line
	}
	if _actor != null:
		_actor.trigger_squash_stretch(1.4)
	_refresh_ui()

func confirm_outcome() -> void:
	if _is_resolved or _pending_result.is_empty():
		return
	AudioManager.play_sfx("ui_click")
	_emit_resolution(
		bool(_pending_result["success"]),
		int(_pending_result["reward"]),
		0.0,
		0,
		false,
		_pending_result["effect"]
	)

func _refresh_ui() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = ContentDB.get_anomaly_display_name(anomaly_id if anomaly_id != "" else "magic_lamp")
	_rub_bar.visible = not _genie_emerged
	_rub_bar.value = _rub_progress * 100.0
	_rub_btn.visible = not _genie_emerged
	_rub_btn.text = LocalizationService.tr_key("shift.rub_lamp_hint")

	var showing_outcome := not _pending_result.is_empty()
	_wishes_box.visible = _genie_emerged and not showing_outcome
	_confirm_btn.visible = showing_outcome
	_confirm_btn.text = LocalizationService.tr_key("genie.confirm_btn")

	if not _genie_emerged:
		_speech_lbl.text = LocalizationService.tr_key("shift.rub_lamp_hint")
	elif showing_outcome:
		_speech_lbl.text = str(_pending_result.get("line", ""))
	else:
		_speech_lbl.text = str(_genie_data.get("emerge_text", ""))
		for i in range(3):
			var btn: Button = _wishes_box.get_child(i)
			btn.text = str(_wishes[i].get("title", "")) if i < _wishes.size() else ""
