extends PanelContainer

signal threat_tick(delta: float)
signal dismissed()

@onready var _title_lbl: Label = $HBox/VBox/TitleLabel
@onready var _text_lbl: Label = $HBox/VBox/TextLabel
@onready var _dismiss_btn: Button = $HBox/DismissBtn

var _active: bool = false

func _ready() -> void:
	visible = false
	_dismiss_btn.pressed.connect(func(): dismiss_interrupt())

func trigger_interrupt() -> void:
	_active = true
	visible = true
	var data: Dictionary = LocalizationService.get_locale_bundle("anomalies").get("side_interrupt", {})
	_title_lbl.text = str(data.get("title", "YAN TEZGAH BOZUCUSU!"))
	_text_lbl.text = str(data.get("text", ""))
	_dismiss_btn.text = str(data.get("dismiss", "Sustur"))
	AudioManager.play_sfx("bell", 0.12)

func dismiss_interrupt() -> void:
	if not _active:
		return
	_active = false
	visible = false
	AudioManager.play_sfx("ui_click")
	dismissed.emit()

func _process(delta: float) -> void:
	if _active:
		threat_tick.emit(2.6 * delta)
