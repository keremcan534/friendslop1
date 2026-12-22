extends Control

signal continue_endless_requested()
signal rewind_requested()
signal return_to_menu_requested()

@onready var _title_lbl: Label = $Panel/Margin/VBox/TitleLabel
@onready var _body_lbl: Label = $Panel/Margin/VBox/BodyLabel
@onready var _continue_btn: Button = $Panel/Margin/VBox/Buttons/ContinueEndlessBtn
@onready var _rewind_btn: Button = $Panel/Margin/VBox/Buttons/RewindBtn
@onready var _menu_btn: Button = $Panel/Margin/VBox/Buttons/MenuBtn

func _ready() -> void:
	_continue_btn.pressed.connect(func(): trigger_continue_endless())
	_rewind_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		rewind_requested.emit()
	)
	_menu_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		return_to_menu_requested.emit()
	)

func show_game_over(reason: String) -> void:
	_title_lbl.text = LocalizationService.tr_key("gameover." + reason)
	_body_lbl.text = LocalizationService.tr_key("gameover." + reason + "_desc")
	_continue_btn.visible = false
	_rewind_btn.visible = true
	_rewind_btn.text = LocalizationService.tr_key("ledger.rewind")
	_menu_btn.text = LocalizationService.tr_key("ending.back_menu")

func show_year_ending() -> String:
	var ending_id := _compute_ending_id()
	GameState.endless_mode_unlocked = true
	PlatformService.unlock_achievement("ending_" + ending_id)
	_title_lbl.text = LocalizationService.tr_key("ending.title", {"year": GameState.year})
	_body_lbl.text = LocalizationService.tr_key("ending." + ending_id)
	_continue_btn.visible = true
	_continue_btn.text = LocalizationService.tr_key("ending.continue_endless", {"next_year": GameState.year + 1})
	_rewind_btn.visible = true
	_rewind_btn.text = LocalizationService.tr_key("ledger.rewind")
	_menu_btn.text = LocalizationService.tr_key("ending.back_menu")
	return ending_id

func trigger_continue_endless() -> void:
	AudioManager.play_sfx("ui_click")
	continue_endless_requested.emit()

func _compute_ending_id() -> String:
	if bool(GameState.story_flags.get("ally_anomalies", false)) and bool(GameState.story_flags.get("helped_rebels_autumn", false)):
		return "anomaly_ally"
	if bool(GameState.story_flags.get("obey_chef", false)) or bool(GameState.story_flags.get("reported_to_chef", false)):
		return "chef_puppet"
	var avg_hp := 0.0
	for mid in GameState.family.keys():
		avg_hp += float(GameState.family[mid].get("health", 0))
	if GameState.family.size() > 0:
		avg_hp /= float(GameState.family.size())
	if avg_hp >= 65.0 and GameState.debt == 0:
		return "survivor_family"
	return "barely_standing"
