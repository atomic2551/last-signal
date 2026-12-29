extends Node
## Audio buses, ambient layers, radio static, sound effects and text-to-speech voices.

const SFX_POOL_SIZE := 8

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _waves: AudioStreamPlayer
var _static: AudioStreamPlayer

var _target_waves := 0.0
var _target_wind := 0.0
var _target_music := 0.0
var _radio_active := false
var _radio_clarity := 0.0
var _silence_timer := 0.0
var _tts_voice := ""
var _tts_checked := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_buses()
	SettingsManager.apply_audio()
	_music = _make_loop("drone", "Music")
	_wind = _make_loop("wind", "Ambient")
	_waves = _make_loop("waves", "Ambient")
	_static = _make_loop("static", "Radio")
	for i in SFX_POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_sfx_pool.append(p)


func _setup_buses() -> void:
	for bus_name: String in ["Music", "SFX", "Ambient", "Radio"]:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")
	# Radio bus sounds like a small speaker.
	var radio := AudioServer.get_bus_index("Radio")
	var band := AudioEffectBandPassFilter.new()
	band.cutoff_hz = 1800.0
	band.resonance = 0.6
	AudioServer.add_bus_effect(radio, band)
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_LOFI
	dist.drive = 0.25
	AudioServer.add_bus_effect(radio, dist)
	# Ambient bus gets a large, foggy space.
	var ambient := AudioServer.get_bus_index("Ambient")
	var reverb := AudioEffectReverb.new()
	reverb.room_size = 0.9
	reverb.wet = 0.25
	AudioServer.add_bus_effect(ambient, reverb)


func _make_loop(sound: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream(sound)
	p.bus = bus
	p.volume_db = -80.0
	add_child(p)
	return p


func stream(sound: String) -> AudioStreamWAV:
	if not _streams.has(sound):
		_streams[sound] = ProceduralAudio.get_stream(sound)
	return _streams[sound]


func _process(delta: float) -> void:
	_silence_timer = maxf(0.0, _silence_timer - delta)
	var silence := 0.08 if _silence_timer > 0.0 else 1.0
	_fade(_waves, _target_waves * silence, delta)
	_fade(_wind, _target_wind * silence, delta)
	_fade(_music, _target_music * silence, delta * 0.3)
	var static_level := 0.0
	if _radio_active:
		static_level = 0.06 + (1.0 - _radio_clarity) * 0.75
	_fade(_static, static_level, delta * 4.0)


func _fade(p: AudioStreamPlayer, target_linear: float, delta: float) -> void:
	var current := db_to_linear(p.volume_db) if p.playing else 0.0
	var v := move_toward(current, target_linear, delta * 0.8)
	if v <= 0.001:
		if p.playing:
			p.stop()
		p.volume_db = -80.0
		return
	if not p.playing:
		p.play()
	p.volume_db = linear_to_db(v)


# --- Public API ----------------------------------------------------------------

func set_ambient(waves: float, wind: float) -> void:
	_target_waves = clampf(waves, 0.0, 1.0)
	_target_wind = clampf(wind, 0.0, 1.0)


func set_music(level: float) -> void:
	_target_music = clampf(level, 0.0, 1.0)


## A carefully placed moment of near-silence.
func silence(seconds: float) -> void:
	_silence_timer = seconds


func set_radio_active(on: bool) -> void:
	_radio_active = on
	if not on:
		_radio_clarity = 0.0


func set_radio_clarity(c: float) -> void:
	_radio_clarity = c


func stop_all_ambient() -> void:
	_target_waves = 0.0
	_target_wind = 0.0
	_target_music = 0.0
	_radio_active = false


func play_sfx(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var s := stream(sound)
	if s == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = s
			p.volume_db = volume_db
			p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
			p.play()
			return


## Positional one-shot, used for distant footsteps and world sounds.
func play_at(sound: String, position: Vector3, volume_db: float = 0.0) -> void:
	var tree := get_tree()
	if tree.current_scene == null or not (tree.current_scene is Node3D):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.unit_size = 12.0
	p.max_distance = 120.0
	tree.current_scene.add_child(p)
	p.global_position = position
	p.finished.connect(p.queue_free)
	p.play()


# --- Voice (offline OS text-to-speech) -----------------------------------------

func _voice_available() -> bool:
	if DisplayServer.get_name() == "headless" or not SettingsManager.data.get("radio_tts", true):
		return false
	if not _tts_checked:
		_tts_checked = true
		var voices := DisplayServer.tts_get_voices_for_language("en")
		if voices.size() > 0:
			_tts_voice = voices[0]
	return _tts_voice != ""


func speak(text: String, voice_profile: String) -> void:
	if not _voice_available():
		return
	var profile: Dictionary = RadioDB.VOICES.get(voice_profile, RadioDB.VOICES["scientist"])
	var vol := float(SettingsManager.data["voice_volume"]) * float(SettingsManager.data["master_volume"])
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(text, _tts_voice, int(vol * 100.0), float(profile["pitch"]), float(profile["rate"]))


func stop_voice() -> void:
	if _tts_voice != "" and DisplayServer.get_name() != "headless":
		DisplayServer.tts_stop()


func is_voice_speaking() -> bool:
	if _tts_voice == "" or DisplayServer.get_name() == "headless":
		return false
	return DisplayServer.tts_is_speaking()
