extends Control

signal finished()

const HOLD_SECONDS := 3.4
const SHAKE_SECONDS := 1.2
## A tap skips the rest, but not before the cause could be read.
const SKIP_AFTER_SECONDS := 1.0

@onready var _actor: VisualActor = $CenterContainer/VisualActor
@onready var _face: Control = $Face
@onready var _title_lbl: Label = $Banner/TitleLabel
@onready var _cause_lbl: Label = $Banner/CauseLabel
@onready var _sub_lbl: Label = $Banner/SubLabel

var _elapsed: float = 0.0
var _active: bool = false
var _attribution: String = ""

func _ready() -> void:
	visible = false
	_face.draw.connect(_draw_face)

func trigger(attribution: String = "kitchen_shadow", instant: bool = false) -> void:
	visible = true
	_active = true
	_elapsed = 0.0
	_attribution = attribution
	_actor.set_entity(attribution)
	var has_sprite := VisualActor.has_art(attribution)
	_actor.visible = has_sprite
	_face.visible = not has_sprite
	if has_sprite:
		_actor.play_state("jumpscare")
		_actor.trigger_squash_stretch(2.0)
	_title_lbl.text = LocalizationService.tr_key("shift.jumpscare_title")
	_cause_lbl.text = "%s\n%s" % [
		LocalizationService.tr_key("jumpscare." + attribution),
		LocalizationService.tr_key("jumpscare_hint." + attribution)
	]
	_sub_lbl.text = LocalizationService.tr_key("shift.jumpscare_sub")
	AudioManager.play_jumpscare()
	if instant:
		_finish()

func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _elapsed < SHAKE_SECONDS and not SettingsService.is_motion_reduced():
		var reach := 14.0 * (1.0 - _elapsed / SHAKE_SECONDS)
		position = Vector2(randf_range(-reach, reach), randf_range(-reach, reach))
	else:
		position = Vector2.ZERO
	if _face.visible:
		_face.queue_redraw()
	if _elapsed >= HOLD_SECONDS:
		_finish()

func _gui_input(event: InputEvent) -> void:
	if _active and _elapsed >= SKIP_AFTER_SECONDS and event is InputEventMouseButton and event.pressed:
		_finish()

func _finish() -> void:
	_active = false
	position = Vector2.ZERO
	finished.emit()

func _draw_face() -> void:
	var time := 0.0 if SettingsService.is_motion_reduced() else _elapsed
	var pounce := 1.0 + 0.30 * maxf(0.0, 1.0 - _elapsed * 3.0)
	MonsterPainter.face(_face, _attribution, _face.size * 0.5, 250.0 * pounce, time)
