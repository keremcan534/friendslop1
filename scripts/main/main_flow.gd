extends Control

const MAIN_MENU_SCENE := preload("res://scenes/main/main_menu.tscn")
const SHIFT_SCENE := preload("res://scenes/shift/shift_scene.tscn")
const HOME_LEDGER_SCENE := preload("res://scenes/home/home_ledger_scene.tscn")
const SEASON_SHOP_SCENE := preload("res://scenes/home/season_shop_scene.tscn")
const ENDING_SCENE := preload("res://scenes/home/ending_and_gameover_scene.tscn")

@onready var _screen_host: Control = $ScreenHost
@onready var _timeline_modal: Control = $TimelineModal
@onready var _film_rect: ColorRect = $VintageFilmLayer/FilmOverlay

var save_slot: String = "slot_1"
var save_base_dir: String = SaveManager.DEFAULT_BASE_DIR

var _current_screen_id: String = "MENU"
var _active_node: Node = null

func _ready() -> void:
	if ResourceLoader.exists("res://art/shaders/vintage_film.gdshader"):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/shaders/vintage_film.gdshader")
		_film_rect.material = mat
	_timeline_modal.snapshot_selected.connect(func(sid: String): rewind_to_snapshot_id(sid))
	show_menu()

func get_current_screen() -> String:
	return _current_screen_id

func get_active_screen_node() -> Node:
	return _active_node

func _mount_screen(screen_id: String, packed: PackedScene) -> Node:
	if _active_node != null and is_instance_valid(_active_node):
		_active_node.queue_free()
	_active_node = packed.instantiate()
	_screen_host.add_child(_active_node)
	_current_screen_id = screen_id
	_set_film_flicker(0.05)
	return _active_node

func _set_film_flicker(val: float) -> void:
	if _film_rect != null and _film_rect.material is ShaderMaterial:
		(_film_rect.material as ShaderMaterial).set_shader_parameter("flicker_intensity", val)

func show_menu() -> void:
	AudioManager.stop_all_ambience()
	var menu = _mount_screen("MENU", MAIN_MENU_SCENE)
	var snaps := SaveManager.list_snapshots(save_slot, save_base_dir)
	menu.set_save_availability(not snaps.is_empty())
	menu.new_game_requested.connect(func(): start_new_run(1, 1, false))
	menu.continue_requested.connect(func():
		save_slot = SaveManager.DEFAULT_SLOT
		var latest := SaveManager.get_latest_snapshot_id(save_slot, save_base_dir)
		if latest != "":
			rewind_to_snapshot_id(latest)
	)
	menu.endless_requested.connect(func(): start_new_run(2, 1, true))
	menu.timeline_requested.connect(func():
		save_slot = SaveManager.DEFAULT_SLOT
		_open_timeline()
	)
	menu.preview_requested.connect(func(y: int, d: int, endless: bool): start_preview_run(y, d, endless))
	menu.quit_requested.connect(_quit_game)

func _quit_game() -> void:
	# Sounds still playing at quit would be reported as leaked objects.
	AudioManager.shutdown()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func start_new_run(start_year: int = 1, start_day: int = 1, endless: bool = false) -> void:
	save_slot = SaveManager.DEFAULT_SLOT
	SaveManager.clear_slot(save_slot, save_base_dir)
	GameState.start_new_game(start_year, start_day, endless)
	_begin_current_day_shift()

func start_preview_run(start_year: int = 1, start_day: int = 1, endless: bool = false) -> void:
	save_slot = "preview"
	SaveManager.clear_slot(save_slot, save_base_dir)
	GameState.start_new_game(start_year, start_day, endless)
	_begin_current_day_shift()

func _begin_current_day_shift() -> void:
	SaveManager.save_morning_snapshot(save_slot, save_base_dir)
	var shift = _mount_screen("SHIFT", SHIFT_SCENE)
	shift.shift_finished.connect(_on_shift_finished)
	shift.threat_flicker_changed.connect(func(v: float): _set_film_flicker(v))
	shift.start_shift()

func finish_active_shift_for_test(summary: Dictionary) -> void:
	GameState.last_shift_summary = summary
	GameState.cash += int(summary.get("dish_earnings", 0)) + int(summary.get("anomaly_tips", 0)) + int(summary.get("rack_bonus", 0))
	_on_shift_finished(summary)

func _on_shift_finished(summary: Dictionary) -> void:
	var ledger = _mount_screen("HOME_LEDGER", HOME_LEDGER_SCENE)
	ledger.day_completed.connect(_on_day_completed)
	ledger.rewind_requested.connect(func(): _open_timeline())
	ledger.load_evening(summary)

func _on_day_completed(next_action: String) -> void:
	match next_action:
		"game_over":
			var reason := ""
			if _active_node != null and _active_node.has_method("get_last_game_over_reason"):
				reason = _active_node.get_last_game_over_reason()
			var go = _mount_screen("GAME_OVER", ENDING_SCENE)
			go.show_game_over(reason if reason != "" else "family_collapsed")
			go.rewind_requested.connect(func(): _open_timeline())
			go.return_to_menu_requested.connect(func(): show_menu())
		"year_ending":
			var end_node = _mount_screen("ENDING", ENDING_SCENE)
			end_node.show_year_ending()
			end_node.continue_endless_requested.connect(func(): _open_season_shop())
			end_node.rewind_requested.connect(func(): _open_timeline())
			end_node.return_to_menu_requested.connect(func(): show_menu())
		"season_shop":
			_open_season_shop()
		_:
			GameState.advance_to_next_day()
			_begin_current_day_shift()

func _open_season_shop() -> void:
	var shop = _mount_screen("SEASON_SHOP", SEASON_SHOP_SCENE)
	shop.open_shop()
	shop.shop_closed.connect(func():
		GameState.advance_to_next_day()
		_begin_current_day_shift()
	)

func _open_timeline() -> void:
	var snaps := SaveManager.list_snapshots(save_slot, save_base_dir)
	_timeline_modal.open_timeline(snaps)

func rewind_to_snapshot_id(snapshot_id: String) -> void:
	var res := SaveManager.rewind_to_snapshot(snapshot_id, save_slot, save_base_dir)
	if bool(res.get("ok", false)):
		SaveManager.truncate_after_snapshot(snapshot_id, save_slot, save_base_dir)
		_begin_current_day_shift()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _timeline_modal.visible:
			_timeline_modal.visible = false
		elif _current_screen_id != "MENU":
			show_menu()
