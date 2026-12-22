extends Control

signal new_game_requested()
signal continue_requested()
signal endless_requested()
signal timeline_requested()
signal preview_requested(year: int, day: int, endless: bool)
signal quit_requested()

const PREVIEW_PRESETS := [
	{"label_tr": "İlkbahar — Gün 1", "label_en": "Spring — Day 1", "year": 1, "day": 1, "endless": false},
	{"label_tr": "Yaz (Klima) — Gün 16", "label_en": "Summer (AC) — Day 16", "year": 1, "day": 16, "endless": false},
	{"label_tr": "Sonbahar (Okul/Taraf) — Gün 31", "label_en": "Autumn (School/Factions) — Day 31", "year": 1, "day": 31, "endless": false},
	{"label_tr": "Kış (Isınma) — Gün 46", "label_en": "Winter (Heating) — Day 46", "year": 1, "day": 46, "endless": false},
	{"label_tr": "Final — Gün 60", "label_en": "Finale — Day 60", "year": 1, "day": 60, "endless": false},
	{"label_tr": "Sonsuz Yıl 2 — Gün 61", "label_en": "Endless Year 2 — Day 61", "year": 2, "day": 1, "endless": true}
]

@onready var _bg_rect: TextureRect = $Background
@onready var _title_lbl: Label = $Card/Margin/VBox/TitleLabel
@onready var _sub_lbl: Label = $Card/Margin/VBox/SubtitleLabel
@onready var _new_btn: Button = $Card/Margin/VBox/NewGameBtn
@onready var _cont_btn: Button = $Card/Margin/VBox/ContinueBtn
@onready var _endless_btn: Button = $Card/Margin/VBox/EndlessBtn
@onready var _timeline_btn: Button = $Card/Margin/VBox/TimelineBtn
@onready var _lang_btn: Button = $Card/Margin/VBox/LangBtn
@onready var _captions_btn: Button = $Card/Margin/VBox/SettingsRow/CaptionsBtn
@onready var _motion_btn: Button = $Card/Margin/VBox/SettingsRow/MotionBtn
@onready var _preview_lbl: Label = $Card/Margin/VBox/PreviewRow/PreviewLabel
@onready var _preview_opt: OptionButton = $Card/Margin/VBox/PreviewRow/PreviewOption
@onready var _preview_btn: Button = $Card/Margin/VBox/PreviewRow/PreviewBtn
@onready var _quit_btn: Button = $Card/Margin/VBox/QuitBtn

var _has_save: bool = false

func _ready() -> void:
	if ResourceLoader.exists("res://art/backgrounds/kitchen_bg.png"):
		_bg_rect.texture = load("res://art/backgrounds/kitchen_bg.png")
	_new_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		new_game_requested.emit()
	)
	_cont_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		continue_requested.emit()
	)
	_endless_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		endless_requested.emit()
	)
	_timeline_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		timeline_requested.emit()
	)
	_lang_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		LocalizationService.toggle_locale()
	)
	_captions_btn.pressed.connect(_toggle_setting.bind("captions_enabled"))
	_motion_btn.pressed.connect(_toggle_setting.bind("reduced_motion"))
	_preview_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		var idx := clampi(_preview_opt.selected, 0, PREVIEW_PRESETS.size() - 1)
		var p: Dictionary = PREVIEW_PRESETS[idx]
		preview_requested.emit(int(p["year"]), int(p["day"]), bool(p["endless"]))
	)
	_quit_btn.pressed.connect(func(): quit_requested.emit())
	if LocalizationService != null:
		LocalizationService.locale_changed.connect(func(_l): refresh_texts())
	refresh_texts()

func _toggle_setting(key: String) -> void:
	AudioManager.play_sfx("ui_click")
	SettingsService.toggle(key)
	refresh_texts()

func set_save_availability(has_save: bool) -> void:
	_has_save = has_save
	if _cont_btn != null:
		_cont_btn.disabled = not _has_save
		_timeline_btn.disabled = not _has_save

func refresh_texts() -> void:
	if _title_lbl == null:
		return
	_title_lbl.text = LocalizationService.tr_key("game.title")
	_sub_lbl.text = LocalizationService.tr_key("game.subtitle")
	_new_btn.text = LocalizationService.tr_key("menu.new_game")
	_cont_btn.text = LocalizationService.tr_key("menu.continue")
	_endless_btn.text = LocalizationService.tr_key("menu.endless")
	_timeline_btn.text = LocalizationService.tr_key("menu.timeline")
	_lang_btn.text = LocalizationService.tr_key("menu.language")
	_captions_btn.text = LocalizationService.tr_key("settings.captions_on" if SettingsService.are_captions_enabled() else "settings.captions_off")
	_motion_btn.text = LocalizationService.tr_key("settings.motion_reduced" if SettingsService.is_motion_reduced() else "settings.motion_full")
	_preview_lbl.text = LocalizationService.tr_key("menu.preview_label")
	_preview_btn.text = LocalizationService.tr_key("menu.preview_start")
	_quit_btn.text = LocalizationService.tr_key("menu.quit")
	_cont_btn.disabled = not _has_save
	_timeline_btn.disabled = not _has_save

	var prev_sel := maxi(0, _preview_opt.selected)
	_preview_opt.clear()
	var key := "label_tr" if LocalizationService.get_locale() == "tr" else "label_en"
	for p in PREVIEW_PRESETS:
		_preview_opt.add_item(str(p[key]))
	_preview_opt.select(mini(prev_sel, PREVIEW_PRESETS.size() - 1))
