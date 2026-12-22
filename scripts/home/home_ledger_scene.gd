extends Control

signal day_completed(next_action: String)
signal rewind_requested()

@onready var _bg_rect: TextureRect = $Background
@onready var _title_lbl: Label = $LedgerPaper/Margin/VBox/Header/TitleLabel
@onready var _cash_lbl: Label = $LedgerPaper/Margin/VBox/Header/CashLabel
@onready var _income_lbl: Label = $LedgerPaper/Margin/VBox/Columns/LeftCol/IncomeLabel
@onready var _rent_cb: CheckBox = $LedgerPaper/Margin/VBox/Columns/LeftCol/RentCheck
@onready var _seasonal_cb: CheckBox = $LedgerPaper/Margin/VBox/Columns/LeftCol/SeasonalCheck
@onready var _food_full_cb: CheckBox = $LedgerPaper/Margin/VBox/Columns/LeftCol/FoodRow/FoodFull
@onready var _food_half_cb: CheckBox = $LedgerPaper/Margin/VBox/Columns/LeftCol/FoodRow/FoodHalf
@onready var _food_none_cb: CheckBox = $LedgerPaper/Margin/VBox/Columns/LeftCol/FoodRow/FoodNone
@onready var _warn_lbl: Label = $LedgerPaper/Margin/VBox/Columns/LeftCol/WarningLabel
@onready var _debt_lbl: Label = $LedgerPaper/Margin/VBox/Columns/LeftCol/DebtLabel
@onready var _family_box: VBoxContainer = $LedgerPaper/Margin/VBox/Columns/RightCol/FamilyList
@onready var _event_lbl: Label = $LedgerPaper/Margin/VBox/Columns/RightCol/EventPanel/EventLabel
@onready var _rewind_btn: Button = $LedgerPaper/Margin/VBox/Footer/RewindBtn
@onready var _next_btn: Button = $LedgerPaper/Margin/VBox/Footer/NextDayBtn

var _shift_summary: Dictionary = {}
var _selections: Dictionary = {
	"pay_rent": true,
	"food_tier": "full",
	"pay_seasonal": true,
	"medicine_targets": []
}
var _medicine_cbs: Dictionary = {}
var _last_bill: Dictionary = {}
var _last_game_over_reason: String = ""

func _ready() -> void:
	if ResourceLoader.exists("res://art/backgrounds/home_ledger_bg.png"):
		_bg_rect.texture = load("res://art/backgrounds/home_ledger_bg.png")
	_rent_cb.toggled.connect(func(v: bool):
		_selections["pay_rent"] = v
		_recompute_preview()
	)
	_seasonal_cb.toggled.connect(func(v: bool):
		_selections["pay_seasonal"] = v
		_recompute_preview()
	)
	_food_full_cb.pressed.connect(func(): _set_food_tier("full"))
	_food_half_cb.pressed.connect(func(): _set_food_tier("half"))
	_food_none_cb.pressed.connect(func(): _set_food_tier("none"))
	_rewind_btn.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		rewind_requested.emit()
	)
	_next_btn.pressed.connect(func(): confirm_evening())
	if LocalizationService != null:
		LocalizationService.locale_changed.connect(func(_l): _refresh_all())

func _set_food_tier(tier: String) -> void:
	_selections["food_tier"] = tier
	_food_full_cb.button_pressed = (tier == "full")
	_food_half_cb.button_pressed = (tier == "half")
	_food_none_cb.button_pressed = (tier == "none")
	_recompute_preview()

func load_evening(shift_summary: Dictionary) -> void:
	_shift_summary = shift_summary
	GameState.last_shift_summary = shift_summary
	_last_game_over_reason = ""
	_selections = {
		"pay_rent": true,
		"food_tier": "full",
		"pay_seasonal": true,
		"medicine_targets": []
	}
	_build_family_rows()
	_refresh_all()

func set_selections(sel: Dictionary) -> void:
	_selections = sel.duplicate(true)
	if not _selections.has("medicine_targets"):
		_selections["medicine_targets"] = []
	_sync_controls_from_selections()
	_recompute_preview()

func get_displayed_seasonal_cost() -> int:
	return int(_last_bill.get("seasonal_cost", 0))

func get_last_game_over_reason() -> String:
	return _last_game_over_reason

func get_debt_display_text() -> String:
	return _debt_lbl.text if _debt_lbl != null else ""

func _build_family_rows() -> void:
	for ch in _family_box.get_children():
		ch.queue_free()
	_medicine_cbs.clear()
	for prof in ContentDB.get_family_profiles():
		var mid := str(prof.get("id", ""))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var info := Label.new()
		info.name = "InfoLabel"
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var med_cb := CheckBox.new()
		med_cb.name = "MedCheck"
		var captured_id := mid
		med_cb.toggled.connect(func(v: bool):
			var targets: Array = _selections.get("medicine_targets", [])
			if v and not (captured_id in targets):
				targets.append(captured_id)
			elif not v and captured_id in targets:
				targets.erase(captured_id)
			_selections["medicine_targets"] = targets
			_recompute_preview()
		)
		row.add_child(med_cb)
		_family_box.add_child(row)
		_medicine_cbs[mid] = {"row": row, "info": info, "cb": med_cb}

func _sync_controls_from_selections() -> void:
	_rent_cb.set_pressed_no_signal(bool(_selections.get("pay_rent", false)))
	_seasonal_cb.set_pressed_no_signal(bool(_selections.get("pay_seasonal", false)))
	var ft := str(_selections.get("food_tier", "none"))
	_food_full_cb.set_pressed_no_signal(ft == "full")
	_food_half_cb.set_pressed_no_signal(ft == "half")
	_food_none_cb.set_pressed_no_signal(ft == "none")
	var targets: Array = _selections.get("medicine_targets", [])
	for mid in _medicine_cbs.keys():
		var cb: CheckBox = _medicine_cbs[mid]["cb"]
		cb.set_pressed_no_signal(mid in targets)

func _refresh_all() -> void:
	var season_def := ContentDB.get_season_for_day(GameState.day_in_year)
	var season_id := str(season_def.get("id", "spring"))
	_title_lbl.text = LocalizationService.tr_key("ledger.title", {
		"day": GameState.day_in_year,
		"season": LocalizationService.tr_key("season." + season_id),
		"year": GameState.year
	})
	_rewind_btn.text = LocalizationService.tr_key("ledger.rewind")
	_next_btn.text = LocalizationService.tr_key("ledger.next_day")

	var ev := ContentDB.get_evening_event(season_id, GameState.day_in_year, LocalizationService.get_locale())
	_event_lbl.text = str(ev.get("text", ""))
	_sync_controls_from_selections()
	_recompute_preview()

func _recompute_preview() -> void:
	var season_def := ContentDB.get_season_for_day(GameState.day_in_year)
	_last_bill = EconomyCalculator.compute_night_bill(GameState.to_dict(), season_def, _selections)

	_cash_lbl.text = LocalizationService.tr_key("ledger.cash", {"cash": GameState.cash}) + " → %d" % int(_last_bill.get("net_cash_after", 0))
	var lines: Array[String] = [
		LocalizationService.tr_key("ledger.income_section"),
		LocalizationService.tr_key("ledger.dishes_line", {
			"count": int(_shift_summary.get("dishes_washed", 0)),
			"amount": int(_shift_summary.get("dish_earnings", 0))
		}),
		LocalizationService.tr_key("ledger.tips_line", {
			"amount": int(_shift_summary.get("anomaly_tips", 0))
		}),
		LocalizationService.tr_key("ledger.rack_line", {
			"amount": int(_shift_summary.get("rack_bonus", 0))
		}),
		LocalizationService.tr_key("ledger.fine_line", {
			"amount": int(_last_bill.get("hospital_fine", 0))
		})
	]
	if int(_last_bill.get("hospital_upkeep", 0)) > 0:
		lines.append(LocalizationService.tr_key("ledger.hospital_upkeep", {
			"amount": int(_last_bill.get("hospital_upkeep", 0))
		}))
	var cause := str(_shift_summary.get("jumpscare_source", ""))
	if bool(_shift_summary.get("jumpscared", false)) and cause != "":
		lines.append(LocalizationService.tr_key("ledger.cause_line", {"cause": LocalizationService.tr_key("jumpscare." + cause)}))
	_income_lbl.text = "\n".join(lines)

	_rent_cb.text = LocalizationService.tr_key("ledger.rent", {"cost": int(_last_bill.get("rent_cost", 0))})
	var bill_name := LocalizationService.tr_key("bill." + str(season_def.get("seasonal_bill_type", "routine_water")))
	if bool(GameState.active_day_effects.get("erase_seasonal_bill", false)):
		_seasonal_cb.text = LocalizationService.tr_key("ledger.seasonal_waived", {"bill_name": bill_name})
	else:
		_seasonal_cb.text = LocalizationService.tr_key("ledger.seasonal", {
			"bill_name": bill_name,
			"cost": int(_last_bill.get("seasonal_cost", 0))
		})

	_food_full_cb.text = LocalizationService.tr_key("ledger.food_full", {"cost": int(_last_bill.get("food_full_cost", 0))})
	_food_half_cb.text = LocalizationService.tr_key("ledger.food_half", {"cost": int(_last_bill.get("food_half_cost", 0))})
	_food_none_cb.text = LocalizationService.tr_key("ledger.food_none")

	var med_unit := int(_last_bill.get("medicine_unit_cost", 16))
	for mid in _medicine_cbs.keys():
		var m: Dictionary = GameState.family.get(mid, {})
		var info: Label = _medicine_cbs[mid]["info"]
		var cb: CheckBox = _medicine_cbs[mid]["cb"]
		var status_txt := LocalizationService.tr_key("status." + str(m.get("status", "ok")))
		info.text = LocalizationService.tr_key("ledger.family_row", {
			"name": LocalizationService.tr_key("family." + mid),
			"hp": int(m.get("health", 0)),
			"morale": int(m.get("morale", 0)),
			"status": status_txt
		})
		cb.text = LocalizationService.tr_key("ledger.medicine", {"cost": med_unit})

	var projected_debt_add := int(_last_bill.get("debt_added", 0))
	if not bool(_selections.get("pay_rent", false)):
		projected_debt_add += int(_last_bill.get("rent_cost", 0))
	if _debt_lbl != null:
		_debt_lbl.text = LocalizationService.tr_key("ledger.debt_status", {
			"debt": GameState.debt,
			"added": projected_debt_add,
			"limit": EconomyCalculator.DEBT_FIRED_THRESHOLD
		})

	var can_afford := bool(_last_bill.get("can_afford", false))
	_warn_lbl.visible = not can_afford
	_warn_lbl.text = LocalizationService.tr_key("ledger.cannot_afford")
	_next_btn.disabled = not can_afford

func confirm_evening() -> Dictionary:
	var res := EconomyCalculator.apply_evening_resolution(GameState, _selections)
	if not bool(res.get("ok", false)):
		_recompute_preview()
		return res
	AudioManager.play_sfx("ui_click")
	var go_reason := str(res.get("game_over_reason", ""))
	_last_game_over_reason = go_reason
	var action := "next_shift"
	if go_reason != "":
		action = "game_over"
	elif GameState.is_year_end_day():
		action = "year_ending"
	elif GameState.is_season_end_day():
		action = "season_shop"
	day_completed.emit(action)
	return res
