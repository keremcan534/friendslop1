extends Control

signal snapshot_selected(snapshot_id: String)
signal closed()

@onready var _title_lbl: Label = $Panel/Margin/VBox/TitleLabel
@onready var _list_box: VBoxContainer = $Panel/Margin/VBox/Scroll/SnapList
@onready var _close_btn: Button = $Panel/Margin/VBox/CloseBtn

func _ready() -> void:
	visible = false
	_close_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		visible = false
		closed.emit()
	)

func open_timeline(snapshots: Array[Dictionary]) -> void:
	visible = true
	_title_lbl.text = LocalizationService.tr_key("menu.timeline")
	_close_btn.text = LocalizationService.tr_key("timeline.close")
	for ch in _list_box.get_children():
		ch.queue_free()
	var sym := LocalizationService.tr_key("currency.symbol")
	for s in snapshots:
		var sid := str(s.get("snapshot_id", ""))
		var season_txt := LocalizationService.tr_key("season." + str(s.get("season_id", "spring")))
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 48)
		btn.text = LocalizationService.tr_key("timeline.row", {
			"year": int(s.get("year", 1)),
			"day": int(s.get("day_in_year", 1)),
			"season": season_txt,
			"sym": sym,
			"cash": int(s.get("cash", 0))
		})
		var captured := sid
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			visible = false
			snapshot_selected.emit(captured)
		)
		_list_box.add_child(btn)
