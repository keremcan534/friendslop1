extends Control

signal finished()

@onready var _actor: VisualActor = $CenterContainer/VisualActor
@onready var _title_lbl: Label = $Banner/TitleLabel
@onready var _sub_lbl: Label = $Banner/SubLabel

var _timer: float = 0.0
var _active: bool = false

func _ready() -> void:
	visible = false

func trigger(entity_id: String = "kitchen_shadow", instant: bool = false) -> void:
	visible = true
	_active = true
	if _actor != null:
		_actor.set_entity(entity_id)
		_actor.play_state("jumpscare")
		_actor.trigger_squash_stretch(2.0)
	_title_lbl.text = LocalizationService.tr_key("shift.jumpscare_title")
	_sub_lbl.text = LocalizationService.tr_key("shift.jumpscare_sub")
	AudioManager.play_jumpscare()
	if instant:
		_active = false
		finished.emit()
		return
	_timer = 1.6

func _process(delta: float) -> void:
	if not _active:
		return
	position = Vector2(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0))
	_timer -= delta
	if _timer <= 0.0:
		_active = false
		position = Vector2.ZERO
		finished.emit()
