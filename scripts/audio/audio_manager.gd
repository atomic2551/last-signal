extends Node
## Audio buses, ambient layers, radio static, sound effects and text-to-speech voices.

const SFX_POOL_SIZE := 16
## Soundtrack per context (original tracks in assets/music, made by tools_src/audio).
const MUSIC := {
	"menu": ["kestrel"],
	"island": ["fog", "kestrel"],
	"bunker": ["beneath"],
	"ending": ["dawn"],
	# The main theme returns when ECHO says your name, and again over the credits.
	"finale": ["kestrel_reprise"],
	"credits": ["kestrel_reprise"],
}
## Silence between tracks, in seconds: music comes and goes, it never nags.
const MUSIC_GAP := {"menu": Vector2(6, 10), "island": Vector2(45, 95), "bunker": Vector2(30, 60), "ending": Vector2(999, 999), "finale": Vector2(999, 999), "credits": Vector2(999, 999)}
const TRACK_DB := -6.0

var _streams: Dictionary = {}
var _sfx_pool: Array[AudioStreamPlayer] = []
var _music: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _waves: AudioStreamPlayer
var _static: AudioStreamPlayer
var _hum: AudioStreamPlayer
var _target_hum := 0.0
var _rain: AudioStreamPlayer
var _target_rain := 0.0
var _tracks: Array[AudioStreamPlayer] = []
var _track_current: AudioStreamPlayer
var _track_fading: AudioStreamPlayer
var _fade_tween: Tween
var _music_context := ""
var _track_index := 0
var _gap_timer := -1.0
var _duck := 1.0
var _track_gain := 0.0
var _radio_sound: AudioStreamPlayer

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
	_hum = _make_loop("hum", "Ambient")
	_rain = _make_loop("rain", "Ambient")
	_radio_sound = AudioStreamPlayer.new()
	_radio_sound.bus = "Radio"
	add_child(_radio_sound)
	for i in 2:
		var tp := AudioStreamPlayer.new()
		tp.bus = "Music"
		tp.volume_db = -80.0
		add_child(tp)
		_tracks.append(tp)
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
	# Master limiter so the summed layers never clip into crackle.
	var master := AudioServer.get_bus_index("Master")
	var has_limiter := false
	for i in AudioServer.get_bus_effect_count(master):
		if AudioServer.get_bus_effect(master, i) is AudioEffectHardLimiter:
			has_limiter = true
	if not has_limiter:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		AudioServer.add_bus_effect(master, limiter)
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


## Designed sounds in assets/sfx win; everything else is synthesized at runtime.
func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := "res://assets/sfx/%s.ogg" % sound
		if ResourceLoader.exists(path):
			var ogg := load(path) as AudioStreamOggVorbis
			ogg.loop = sound == "rain"
			_streams[sound] = ogg
		else:
			_streams[sound] = ProceduralAudio.get_stream(sound)
	return _streams[sound]


func _process(delta: float) -> void:
	_silence_timer = maxf(0.0, _silence_timer - delta)
	var silence := 0.35 if _silence_timer > 0.0 else 1.0
	_fade(_waves, _target_waves * silence, delta)
	_fade(_wind, _target_wind * silence, delta)
	# The drone steps back while a soundtrack piece is playing.
	var track_playing := _track_current != null and _track_current.playing
	# The drone is an A-minor chord; under a soundtrack piece (other keys) it must be silent.
	_fade(_music, 0.0 if track_playing else _target_music * silence, delta * (0.8 if track_playing else 0.3))
	_fade(_hum, _target_hum * silence, delta)
	_fade(_rain, _target_rain, delta * 0.3)
	_update_music(delta, silence)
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


## Underground machinery hum.
func set_hum(level: float) -> void:
	_target_hum = clampf(level, 0.0, 1.0)


## Looping positional sound attached to a world node (generators, the AI core).
func attach_loop(parent: Node3D, sound: String, volume_db: float = 0.0, unit_size: float = 6.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream(sound)
	p.bus = "SFX"
	p.volume_db = volume_db
	p.unit_size = unit_size
	p.max_distance = 60.0
	p.autoplay = true
	parent.add_child(p)
	return p


func set_music(level: float) -> void:
	_target_music = clampf(level, 0.0, 1.0)


## A sound heard through the radio speaker (ECHO humming, recordings).
func play_radio_sound(sound: String) -> void:
	var s := stream(sound)
	if s == null:
		return
	_radio_sound.stream = s
	_radio_sound.volume_db = 2.0
	_radio_sound.play()


func stop_radio_sound() -> void:
	_radio_sound.stop()


func set_weather(rain: float) -> void:
	_target_rain = clampf(rain, 0.0, 1.0)


## Recorded footsteps (CC0, see assets/sfx/CREDITS.md): variations per surface.
const STEP_COUNTS := {"sand": 6, "grass": 5, "wood": 3, "metal": 7}
var _last_step := {}


func play_step(surface: String, volume_db: float) -> void:
	var count: int = STEP_COUNTS.get(surface, 1)
	var pick := randi_range(1, count)
	# Never the same sample twice in a row, so walking doesn't sound mechanical.
	if count > 1 and pick == int(_last_step.get(surface, 0)):
		pick = pick % count + 1
	_last_step[surface] = pick
	play_sfx("step_%s_%d" % [surface, pick], volume_db, 0.06)


# --- Soundtrack -----------------------------------------------------------------------

func music_context_name() -> String:
	return _music_context


## Switch soundtrack context ("menu", "island", "bunker", "ending", or "" for none).
func music_context(context: String, first_delay: float = 2.0) -> void:
	if context == _music_context:
		return
	_music_context = context
	_track_index = 0
	if _track_current and _track_current.playing:
		if _fade_tween and _fade_tween.is_valid():
			_fade_tween.kill()
			if _track_fading:
				_track_fading.stop()
		var old := _track_current
		_track_fading = old
		_fade_tween = create_tween()
		_fade_tween.tween_property(old, "volume_db", -60.0, 3.0)
		_fade_tween.tween_callback(old.stop)
	_track_current = null
	_gap_timer = first_delay if context != "" else -1.0


func _start_next_track() -> void:
	var list: Array = MUSIC.get(_music_context, [])
	if list.is_empty():
		return
	var name: String = list[_track_index % list.size()]
	_track_index += 1
	var s := load("res://assets/music/%s.ogg" % name) as AudioStreamOggVorbis
	if s == null:
		return
	s.loop = false
	var p := _tracks[0] if _tracks[0] != _track_fading else _tracks[1]
	if p == _track_fading:
		p.stop()
	p.stream = s
	p.volume_db = -60.0
	p.play()
	_track_current = p
	_track_gain = 0.0


func _update_music(delta: float, silence: float) -> void:
	if _music_context == "":
		return
	if _track_current == null or not _track_current.playing:
		if _gap_timer < 0.0 and _track_current != null:
			var gap: Vector2 = MUSIC_GAP.get(_music_context, Vector2(60, 90))
			_gap_timer = randf_range(gap.x, gap.y)
			_track_current = null
		if _gap_timer >= 0.0:
			_gap_timer -= delta
			if _gap_timer < 0.0:
				_start_next_track()
		return
	# Fade in over a few seconds; duck under dialogue and scripted silences.
	_track_gain = minf(1.0, _track_gain + delta / 4.0)
	var want := 0.45 if DialogueSystem.is_active() else 1.0
	_duck = move_toward(_duck, want * silence, delta * 0.6)
	_track_current.volume_db = TRACK_DB + linear_to_db(maxf(0.0001, _track_gain * _duck))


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
	_target_hum = 0.0
	_target_rain = 0.0
	_radio_active = false


func play_sfx(sound: String, volume_db: float = 0.0, pitch_variation: float = 0.0) -> void:
	var s := stream(sound)
	if s == null:
		return
	# Use a free player, or steal the one that has played longest.
	var target: AudioStreamPlayer = _sfx_pool[0]
	var best_pos := -1.0
	for p in _sfx_pool:
		if not p.playing:
			target = p
			break
		var pos := p.get_playback_position()
		if pos > best_pos:
			best_pos = pos
			target = p
	target.stream = s
	target.volume_db = volume_db
	target.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	target.play()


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
# Windows drops utterances queued behind another one, so lines are spoken one at a
# time with `interrupt`, and the speaking state is tracked through utterance callbacks.

var _voices_by_profile: Dictionary = {}
var _voice_player: AudioStreamPlayer
var _utterance := 0
var _speaking_id := -1


func _voice_available() -> bool:
	if DisplayServer.get_name() == "headless" or not SettingsManager.data.get("radio_tts", true):
		return false
	if not _tts_checked:
		_tts_checked = true
		_pick_voices()
	return not _voices_by_profile.is_empty()


## Chooses an installed voice per profile by name preference (female voices for ECHO and Okafor).
func _pick_voices() -> void:
	var voices := DisplayServer.tts_get_voices()
	var english: Array[Dictionary] = []
	for v: Dictionary in voices:
		if str(v.get("language", "")).begins_with("en"):
			english.append(v)
	if english.is_empty():
		return
	for profile: String in RadioDB.VOICES:
		var prefs: Array = RadioDB.VOICES[profile]["prefer"]
		var chosen: Dictionary = english[0]
		var found := false
		for pref: String in prefs:
			for v in english:
				if str(v["name"]).to_lower().contains(pref.to_lower()):
					chosen = v
					found = true
					break
			if found:
				break
		_voices_by_profile[profile] = str(chosen["id"])
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_STARTED, _on_utterance_started)
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _on_utterance_done)
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _on_utterance_done)
	_tts_voice = str(_voices_by_profile.values()[0])


func _on_utterance_started(id: int) -> void:
	_speaking_id = id


func _on_utterance_done(id: int) -> void:
	if id == _speaking_id or id == _utterance:
		_speaking_id = -1


func speak(text: String, voice_profile: String) -> void:
	if DisplayServer.get_name() == "headless" or not SettingsManager.data.get("radio_tts", true):
		return
	# Pre-rendered neural voice (tools_src/audio/render_voices.py); OS TTS is only the fallback.
	var voice_path := "res://assets/voice/%s.ogg" % text.md5_text().left(12)
	if ResourceLoader.exists(voice_path):
		if _tts_voice != "":
			_speaking_id = -1
			DisplayServer.tts_stop()
		if _voice_player == null:
			_voice_player = AudioStreamPlayer.new()
			_voice_player.name = "VoicePlayer"
			add_child(_voice_player)
		_voice_player.stream = load(voice_path)
		_voice_player.volume_db = linear_to_db(clampf(float(SettingsManager.data["voice_volume"]), 0.05, 1.0))
		_voice_player.play()
		return
	if not _voice_available():
		return
	var profile: Dictionary = RadioDB.VOICES.get(voice_profile, RadioDB.VOICES["scientist"])
	var voice_id: String = _voices_by_profile.get(voice_profile, _tts_voice)
	var vol := float(SettingsManager.data["voice_volume"]) * float(SettingsManager.data["master_volume"])
	_utterance += 1
	_speaking_id = _utterance
	DisplayServer.tts_speak(text, voice_id, clampi(int(vol * 100.0), 0, 100),
		float(profile["pitch"]), float(profile["rate"]), _utterance, true)


func stop_voice() -> void:
	if _radio_sound:
		_radio_sound.stop()
	if _voice_player:
		_voice_player.stop()
	if _tts_voice != "" and DisplayServer.get_name() != "headless":
		_speaking_id = -1
		DisplayServer.tts_stop()


func is_voice_speaking() -> bool:
	if _voice_player and _voice_player.playing:
		return true
	if _tts_voice == "" or DisplayServer.get_name() == "headless":
		return false
	return _speaking_id != -1 or DisplayServer.tts_is_speaking()
