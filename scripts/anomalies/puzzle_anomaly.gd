extends AnomalyBase

const SYMBOLS: Array[String] = ["I — ☾", "II — ✦", "III — ◉", "IV — ☠"]

@onready var _title_lbl: Label = $VBox/TitleLabel
@onready var _hint_lbl: Label = $VBox/HintLabel
@onready var _clue_lbl: Label = $VBox/ClueLabel
@onready var _actor: VisualActor = $VBox/Stage/VisualActor
@onready var _buttons_box: HBoxContainer = $VBox/SymbolButtons

var _expected_order: Array[int] = [2, 0, 3, 1]
var _step: int = 0

func _ready() -> void:
	size = Vector2(960, 610)
	for i in range(4):
		var btn: Button = _buttons_box.get_child(i)
		var idx := i
		btn.pressed.connect(func(): interact_symbol(idx))

func setup(def: Dictionary, context: Dictionary = {}) -> void:
	super.setup(def, context)
	_step = 0
	var presets: Array = [
		[2, 0, 3, 1],
		[1, 3, 0, 2],
		[0, 2, 1, 3],
		[3, 1, 2, 0]
	]
	var chosen: Array = presets[(GameState.total_days + randi()) % presets.size()]
	_expected_order = []
	for v in chosen:
		_expected_order.append(int(v))
	if _actor != null:
		_actor.set_entity(anomaly_id if anomaly_id != "" else "sealed_eye_plate")
		_actor.play_state("idle")
	_refresh_ui()

func get_expected_order() -> Array[int]:
	return _expected_order.duplicate()

func interact_symbol(symbol_index: int) -> bool:
	if _is_resolved:
		return false
	if _step < _expected_order.size() and symbol_index == _expected_order[_step]:
		_step += 1
		AudioManager.play_sfx("scrub", 0.08)
		if _actor != null:
			_actor.trigger_squash_stretch(0.9)
		_refresh_ui()
		if _step >= _expected_order.size():
			AudioManager.play_sfx("clean_ding", 0.05)
			var reward := int(anomaly_def.get("base_reward", 16)) + int(anomaly_def.get("tip_bonus", 12))
			_emit_resolution(true, reward, -5.0, 0, false, {})
		return true
	else:
		_step = 0
		AudioManager.play_sfx("bite_crunch", 0.1)
		if _actor != null:
			_actor.trigger_squash_stretch(1.4)
		threat_pulse.emit(float(anomaly_def.get("fail_threat_delta", 14.0)))
		_refresh_ui()
		return false

func _refresh_ui() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = ContentDB.get_anomaly_display_name(anomaly_id)
	_hint_lbl.text = str(LocalizationService.get_locale_bundle("anomalies").get("puzzle_hint", ""))
	var parts: Array[String] = []
	for i in range(_expected_order.size()):
		var sym := SYMBOLS[_expected_order[i]]
		parts.append("✓ " + sym if i < _step else sym)
	_clue_lbl.text = " → ".join(parts)
	for i in range(4):
		var btn: Button = _buttons_box.get_child(i)
		btn.text = SYMBOLS[i]
