extends Control

signal shop_closed()

@onready var _title_lbl: Label = $Panel/Margin/VBox/TitleLabel
@onready var _cash_lbl: Label = $Panel/Margin/VBox/CashLabel
@onready var _list_box: VBoxContainer = $Panel/Margin/VBox/UpgradeList
@onready var _continue_btn: Button = $Panel/Margin/VBox/ContinueBtn

func _ready() -> void:
	_continue_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		shop_closed.emit()
	)

func open_shop() -> void:
	_refresh()

func try_buy_upgrade(upgrade_id: String) -> bool:
	var udef := ContentDB.get_upgrade_def(upgrade_id)
	if udef.is_empty():
		return false
	var cost := int(udef.get("cost", 50))
	var ok := GameState.apply_upgrade(upgrade_id, cost)
	if ok:
		AudioManager.play_sfx("clean_ding", 0.05)
		_refresh()
	return ok

func _refresh() -> void:
	_title_lbl.text = LocalizationService.tr_key("shop.title")
	_cash_lbl.text = LocalizationService.tr_key("ledger.cash", {"cash": GameState.cash})
	_continue_btn.text = LocalizationService.tr_key("shop.continue")
	for ch in _list_box.get_children():
		ch.queue_free()
	for u in ContentDB.get_upgrades():
		var uid := str(u.get("id", ""))
		var cost := int(u.get("cost", 50))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s — %s" % [
			LocalizationService.tr_key("upgrade.%s.name" % uid),
			LocalizationService.tr_key("upgrade.%s.desc" % uid)
		]
		row.add_child(lbl)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(210, 46)
		if GameState.has_upgrade(uid):
			btn.text = LocalizationService.tr_key("shop.owned")
			btn.disabled = true
		else:
			btn.text = LocalizationService.tr_key("shop.buy", {"cost": cost})
			btn.disabled = GameState.cash < cost
			var captured := uid
			btn.pressed.connect(func(): try_buy_upgrade(captured))
		row.add_child(btn)
		_list_box.add_child(row)
