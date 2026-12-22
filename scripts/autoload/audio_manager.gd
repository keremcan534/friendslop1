extends Node

var _sfx_cache: Dictionary = {}
var _ambience_cache: Dictionary = {}
var _ambience_player: AudioStreamPlayer
var _jumpscare_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _loop_cache: Dictionary = {}
var _loop_players: Dictionary = {}
var _current_stage: int = -1

## Each kitchen wall has its own bus, so a cue is heard from the side it comes from.
const WALL_BUSES := {"LEFT": &"WallLeft", "CENTER": &"SFX", "RIGHT": &"WallRight"}
const SFX_VOICES := 10

const SFX_FILES := {
	"scrub": "res://audio/sfx/scrub.wav",
	"clean_ding": "res://audio/sfx/clean_ding.wav",
	"bell": "res://audio/sfx/bell.wav",
	"shutter_slam": "res://audio/sfx/shutter_slam.wav",
	"parry_clang": "res://audio/sfx/parry_clang.wav",
	"bite_crunch": "res://audio/sfx/bite_crunch.wav",
	"genie_whoosh": "res://audio/sfx/genie_whoosh.wav",
	"ui_click": "res://audio/sfx/ui_click.wav",
	"jumpscare": "res://audio/sfx/jumpscare.wav",
	"vent_scratch": "res://audio/sfx/vent_scratch.wav",
	"vent_flee": "res://audio/sfx/vent_flee.wav",
	"broom_bang": "res://audio/sfx/broom_bang.wav",
	"door_breath": "res://audio/sfx/door_breath.wav",
	"door_creak": "res://audio/sfx/door_creak.wav",
	"footsteps_fade": "res://audio/sfx/footsteps_fade.wav",
	"light_switch": "res://audio/sfx/light_switch.wav",
	"electric_spark": "res://audio/sfx/electric_spark.wav",
	"heater_hum": "res://audio/sfx/heater_hum.wav",
	"pipe_hiss": "res://audio/sfx/pipe_hiss.wav",
	"pipe_rattle": "res://audio/sfx/pipe_rattle.wav",
	"steam_vent": "res://audio/sfx/steam_vent.wav",
	"register_ching": "res://audio/sfx/register_ching.wav",
	"plate_clink": "res://audio/sfx/plate_clink.wav",
	"sill_rattle": "res://audio/sfx/sill_rattle.wav",
	"metal_creak": "res://audio/sfx/metal_creak.wav",
	"glass_wipe": "res://audio/sfx/glass_wipe.wav",
	"shutter_pull": "res://audio/sfx/shutter_pull.wav",
	"harmonica_riff": "res://audio/sfx/harmonica_riff.wav",
	"rag_splash": "res://audio/sfx/rag_splash.wav",
	"water_drip": "res://audio/sfx/water_drip.wav",
	"drain_gurgle": "res://audio/sfx/drain_gurgle.wav",
	"tell_bell_watcher": "res://audio/sfx/tell_bell_watcher.wav",
	"tell_melody_fiend": "res://audio/sfx/tell_melody_fiend.wav",
	"tell_grease_gremlin": "res://audio/sfx/tell_grease_gremlin.wav",
	"tell_blind_mimic": "res://audio/sfx/tell_blind_mimic.wav",
	"tell_fast_lunger": "res://audio/sfx/tell_fast_lunger.wav"
}

func _ready() -> void:
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.bus = &"Ambience"
	add_child(_ambience_player)

	_jumpscare_player = AudioStreamPlayer.new()
	_jumpscare_player.bus = &"Jumpscare"
	add_child(_jumpscare_player)

	for i in range(SFX_VOICES):
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_sfx_pool.append(p)

func _load_wav(path: String) -> AudioStream:
	# Exported builds only ship the imported version, so ask the resource loader first.
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStream:
			return res
	if not FileAccess.file_exists(path):
		return null
	var wav := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(path))
	return wav

func _get_sfx(sfx_id: String) -> AudioStream:
	if _sfx_cache.has(sfx_id):
		return _sfx_cache[sfx_id]
	var path: String = SFX_FILES.get(sfx_id, "")
	if path == "":
		return null
	var stream := _load_wav(path)
	if stream == null:
		stream = _build_placeholder(sfx_id)
	_sfx_cache[sfx_id] = stream
	return stream

## Stand-in for a listed sound whose file has not been recorded yet: a short burst whose pitch
## and grit come from its name, so different cues still sound different.
func _build_placeholder(sfx_id: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sfx_id)
	var pitch := rng.randf_range(140.0, 900.0)
	var grit := rng.randf_range(0.1, 0.6)
	var rate := 22050
	var frames := int(rate * 0.4)
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in range(frames):
		var t := float(i) / float(rate)
		var sample := lerpf(sin(TAU * pitch * t), rng.randf_range(-1.0, 1.0), grit) * exp(-t * 9.0) * 0.5
		data.encode_s16(i * 2, int(sample * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func play_sfx(sfx_id: String, pitch_jitter: float = 0.05) -> bool:
	return _play_on_bus(sfx_id, &"UI" if sfx_id == "ui_click" else &"SFX", 0.0, pitch_jitter)

## Plays a sound panned to a kitchen wall ("LEFT", "CENTER" or "RIGHT").
func play_cue(sfx_id: String, wall: String, volume_db: float = 0.0, pitch_jitter: float = 0.04) -> bool:
	return _play_on_bus(sfx_id, WALL_BUSES.get(wall, &"SFX"), volume_db, pitch_jitter)

func _play_on_bus(sfx_id: String, bus: StringName, volume_db: float, pitch_jitter: float) -> bool:
	var stream := _get_sfx(sfx_id)
	if stream == null:
		return false
	var player := _sfx_pool[0]
	for p in _sfx_pool:
		if not p.playing:
			player = p
			break
	player.bus = bus
	player.volume_db = volume_db
	player.stream = stream
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()
	return true

## Starts a sustained sound such as the heater hum. Calling it again only updates the volume.
func start_loop(sfx_id: String, wall: String, volume_db: float = 0.0) -> bool:
	if not _loop_players.has(sfx_id):
		var stream := _get_loop(sfx_id)
		if stream == null:
			return false
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.bus = WALL_BUSES.get(wall, &"SFX")
		add_child(player)
		_loop_players[sfx_id] = player
		player.volume_db = volume_db
		player.play()
	else:
		_loop_players[sfx_id].volume_db = volume_db
	return true

func stop_loop(sfx_id: String) -> void:
	var player: AudioStreamPlayer = _loop_players.get(sfx_id)
	if player == null:
		return
	_loop_players.erase(sfx_id)
	player.stop()
	player.queue_free()

func stop_all_loops() -> void:
	for sfx_id in _loop_players.keys():
		stop_loop(sfx_id)

func is_loop_playing(sfx_id: String) -> bool:
	return _loop_players.has(sfx_id)

func _get_loop(sfx_id: String) -> AudioStream:
	if _loop_cache.has(sfx_id):
		return _loop_cache[sfx_id]
	var source := _get_sfx(sfx_id)
	if source == null:
		return null
	var looped := source.duplicate() as AudioStream
	if looped is AudioStreamWAV:
		looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
		looped.loop_end = int(looped.get_length() * looped.mix_rate)
	_loop_cache[sfx_id] = looped
	return looped

## Silences everything and drops the streams. A sound that is still playing when the engine
## quits is reported as a leaked object, so call this and wait a few frames before quitting.
func shutdown() -> void:
	stop_all_loops()
	stop_all_ambience()
	for player in _sfx_pool + [_ambience_player, _jumpscare_player]:
		player.stop()
		player.stream = null
	_sfx_cache.clear()
	_loop_cache.clear()
	_ambience_cache.clear()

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
