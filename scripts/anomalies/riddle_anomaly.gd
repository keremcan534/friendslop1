extends AnomalyBase

@onready var _title_lbl: Label = $VBox/TitleLabel
@onready var _question_lbl: Label = $VBox/QuestionLabel
@onready var _actor: VisualActor = $VBox/Stage/VisualActor
@onready var _choices_box: VBoxContainer = $VBox/Choices

var _riddle: Dictionary = {}
var _wrong_count: int = 0

func _ready() -> void:
	size = Vector2(960, 610)
	for i in range(3):
		var btn: Button = _choices_box.get_child(i)
		var idx := i
		btn.pressed.connect(func(): submit_answer(idx))

func setup(def: Dictionary, context: Dictionary = {}) -> void:
	super.setup(def, context)
	_wrong_count = 0
	var pool := ContentDB.get_riddle_pool(LocalizationService.get_locale())
	if not pool.is_empty():
		_riddle = pool[(GameState.total_days + randi()) % pool.size()]
	if _actor != null:
		_actor.set_entity(anomaly_id if anomaly_id != "" else "whispering_kettle")
		_actor.play_state("idle")
	_refresh_ui()

func get_correct_index() -> int:
	return int(_riddle.get("correct_index", 0))

func submit_answer(choice_index: int) -> void:
	if _is_resolved:
		return
	if choice_index == get_correct_index():
		AudioManager.play_sfx("clean_ding", 0.05)
		if _actor != null:
			_actor.trigger_squash_stretch(1.2)
		var reward := int(anomaly_def.get("base_reward", 14)) + int(anomaly_def.get("tip_bonus", 14))
		_emit_resolution(true, reward, -4.0, 1, false, {})
	else:
		_wrong_count += 1
		AudioManager.play_sfx("bite_crunch", 0.1)
		if _actor != null:
			_actor.trigger_squash_stretch(1.5)
		var delta := float(anomaly_def.get("fail_threat_delta", 22.0))
		if _wrong_count == 1:
			threat_pulse.emit(delta)
		else:
			_emit_resolution(false, 0, delta, -1, true, {})

func _refresh_ui() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = ContentDB.get_anomaly_display_name(anomaly_id)
	_question_lbl.text = str(_riddle.get("question", ""))
	var choices: Array = _riddle.get("choices", [])
	for i in range(3):
		var btn: Button = _choices_box.get_child(i)
		btn.text = str(choices[i]) if i < choices.size() else ""
