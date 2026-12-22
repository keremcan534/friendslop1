extends Control

signal countermeasure_pressed()

@onready var _shutter_panel: ColorRect = $ShutterPanel
@onready var _eyes_container: Control = $EyesContainer
@onready var _status_label: Label = $StatusLabel
@onready var _shutter_btn: Button = $ShutterButton
@onready var _threat_bar: ProgressBar = $ThreatBar

var _stage: int = 0
var _shutter_anim: float = 0.0

func _ready() -> void:
	_shutter_btn.pressed.connect(func():
		countermeasure_pressed.emit()
	)
	_refresh_labels()
	if LocalizationService != null:
		LocalizationService.locale_changed.connect(func(_l): _refresh_labels())

func _process(delta: float) -> void:
	if _shutter_anim > 0.0:
		_shutter_anim = maxf(0.0, _shutter_anim - delta * 2.2)
		_shutter_panel.modulate.a = _shutter_anim * 0.88
	_eyes_container.visible = _stage >= 1
	if _stage >= 2:
		_eyes_container.position.x = sin(Time.get_ticks_msec() * 0.025) * 6.0
	else:
		_eyes_container.position.x = 0.0

func update_threat_view(threat_val: float, stage: int, cooldown: float) -> void:
	_stage = stage
	_threat_bar.value = threat_val
	_shutter_btn.disabled = cooldown > 0.0
	if cooldown > 0.0:
		_shutter_btn.text = LocalizationService.tr_key("shift.shutter_cooldown") + " (%.1fs)" % cooldown
	else:
		_shutter_btn.text = LocalizationService.tr_key("shift.shutter_btn")
	_refresh_labels()

func play_shutter_slam() -> void:
	_shutter_anim = 1.0
	AudioManager.play_sfx("shutter_slam", 0.04)
	AudioManager.play_sfx("bell", 0.04)

func _refresh_labels() -> void:
	if _status_label == null:
		return
	match _stage:
		0: _status_label.text = LocalizationService.tr_key("shift.threat_low")
		1: _status_label.text = LocalizationService.tr_key("shift.threat_mid")
		_: _status_label.text = LocalizationService.tr_key("shift.threat_high")
