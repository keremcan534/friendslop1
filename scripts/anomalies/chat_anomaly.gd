extends AnomalyBase

@onready var _title_lbl: Label = $VBox/TitleLabel
@onready var _prompt_lbl: Label = $VBox/PromptLabel
@onready var _actor: VisualActor = $VBox/Stage/VisualActor
@onready var _choices_box: VBoxContainer = $VBox/Choices

var _script_data: Dictionary = {}
var _turn_idx: int = 0
var _empathy_score: int = 0
var _prior_affinity: int = 0

func _ready() -> void:
	size = Vector2(960, 610)
	for i in range(2):
		var btn: Button = _choices_box.get_child(i)
		var idx := i
		btn.pressed.connect(func(): choose_reply(idx))

func setup(def: Dictionary, context: Dictionary = {}) -> void:
	super.setup(def, context)
	_turn_idx = 0
	_empathy_score = 0
	_prior_affinity = int(context.get("affinity", 0))
	_script_data = ContentDB.get_chat_script(anomaly_id if anomaly_id != "" else "cracked_mug", LocalizationService.get_locale())
	if _actor != null:
		_actor.set_entity(anomaly_id if anomaly_id != "" else "cracked_mug")
		_actor.play_state("idle")
	_refresh_ui()

func choose_reply(choice_index: int) -> void:
	if _is_resolved:
		return
	var turns: Array = _script_data.get("turns", [])
	if _turn_idx >= turns.size():
		return
	var turn_data: Dictionary = turns[_turn_idx]
	var choices: Array = turn_data.get("choices", [])
	if choice_index < 0 or choice_index >= choices.size():
		return
	var emp := int(choices[choice_index].get("empathy", 0))
	_empathy_score += emp
	AudioManager.play_sfx("ui_click")
	if _actor != null:
		_actor.trigger_squash_stretch(0.85)
	_turn_idx += 1
	if _turn_idx >= turns.size():
		_finish_chat()
	else:
		_refresh_ui()

func _finish_chat() -> void:
	if _empathy_score >= 1:
		AudioManager.play_sfx("clean_ding", 0.06)
		var reward := int(anomaly_def.get("base_reward", 12)) + int(anomaly_def.get("tip_bonus", 15))
		_emit_resolution(true, reward, -8.0, 1, false, {"threat_slow_seconds": 25.0})
	else:
		AudioManager.play_sfx("bite_crunch", 0.08)
		var pen := float(anomaly_def.get("fail_threat_delta", 18.0))
		_emit_resolution(false, 0, pen, -1, false, {})

func _refresh_ui() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = ContentDB.get_anomaly_display_name(anomaly_id)
	var turns: Array = _script_data.get("turns", [])
	if _turn_idx < turns.size():
		var t_data: Dictionary = turns[_turn_idx]
		var prefix := ""
		if _turn_idx == 0 and _prior_affinity > 0:
			prefix = str(_script_data.get("returning_greeting", "")) + "\n"
		_prompt_lbl.text = prefix + str(t_data.get("prompt", ""))
		var choices: Array = t_data.get("choices", [])
		for i in range(2):
			var btn: Button = _choices_box.get_child(i)
			btn.text = str(choices[i].get("text", "")) if i < choices.size() else ""
