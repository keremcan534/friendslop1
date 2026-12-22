extends Node

var _sfx_cache: Dictionary = {}
var _ambience_cache: Dictionary = {}
var _ambience_player: AudioStreamPlayer
var _jumpscare_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_stage: int = -1

const SFX_FILES := {
	"scrub": "res://audio/sfx/scrub.wav",
	"clean_ding": "res://audio/sfx/clean_ding.wav",
	"bell": "res://audio/sfx/bell.wav",
	"shutter_slam": "res://audio/sfx/shutter_slam.wav",
	"parry_clang": "res://audio/sfx/parry_clang.wav",
	"bite_crunch": "res://audio/sfx/bite_crunch.wav",
	"genie_whoosh": "res://audio/sfx/genie_whoosh.wav",
	"ui_click": "res://audio/sfx/ui_click.wav",
	"jumpscare": "res://audio/sfx/jumpscare.wav"
}

func _ready() -> void:
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = &"Ambience"
	add_child(_ambience_player)

	_jumpscare_player = AudioStreamPlayer.new()
	_jumpscare_player.bus = &"Jumpscare"
	add_child(_jumpscare_player)

	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

func _load_wav(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStream:
			return res
	var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	return wav

func _get_sfx(sfx_id: String) -> AudioStream:
	if _sfx_cache.has(sfx_id):
		return _sfx_cache[sfx_id]
	var path: String = SFX_FILES.get(sfx_id, "")
	if path == "":
		return null
	var stream := _load_wav(path)
	if stream != null:
		_sfx_cache[sfx_id] = stream
	return stream

func play_sfx(sfx_id: String, pitch_jitter: float = 0.05) -> bool:
	var stream := _get_sfx(sfx_id)
	if stream == null:
		return false
	for p in _sfx_pool:
		if not p.playing:
			p.bus = &"UI" if sfx_id == "ui_click" else &"SFX"
			p.stream = stream
			p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
			p.play()
			return true
	_sfx_pool[0].stream = stream
	_sfx_pool[0].play()
	return true

func set_ambience_stage(stage: int) -> void:
	var clamped := clampi(stage, 0, 3)
	if clamped == _current_stage and _ambience_player.playing:
		return
	_current_stage = clamped
	var path := "res://audio/ambience/kitchen_stage_%d.wav" % clamped
	if not _ambience_cache.has(clamped):
		var st := _load_wav(path)
		if st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = int(st.get_length() * st.mix_rate)
		if st != null:
			_ambience_cache[clamped] = st
	if _ambience_cache.has(clamped):
		_ambience_player.stream = _ambience_cache[clamped]
		_ambience_player.play()

func get_ambience_stage() -> int:
	return _current_stage

func stop_all_ambience() -> void:
	_current_stage = -1
	if _ambience_player != null:
		_ambience_player.stop()

func play_jumpscare() -> bool:
	var stream := _get_sfx("jumpscare")
	if stream == null:
		return false
	_jumpscare_player.stream = stream
	_jumpscare_player.play()
	return true
