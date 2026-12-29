extends Node
## Persists player settings, applies them to the engine and registers input actions.

signal settings_changed

const PATH := "user://settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]
## Locale codes and their names, shown in their own language.
const LANGUAGES: Array[String] = ["en", "uz"]
const LANGUAGE_NAMES: Array[String] = ["English", "O‘zbekcha"]

## True when no settings file existed yet (first launch shows a language picker).
var first_launch := false

## Action name -> list of physical keys. Mouse buttons are handled separately.
const KEY_ACTIONS := {
	"move_forward": [KEY_W],
	"move_back": [KEY_S],
	"move_left": [KEY_A],
	"move_right": [KEY_D],
	"sprint": [KEY_SHIFT],
	"crouch": [KEY_CTRL, KEY_C],
	"interact": [KEY_E],
	"flashlight": [KEY_F],
	"radio": [KEY_R],
	"inventory": [KEY_I, KEY_TAB],
	"map": [KEY_M],
	"pause": [KEY_ESCAPE],
	"tune_up": [KEY_RIGHT],
	"tune_down": [KEY_LEFT],
	"tune_up_fast": [KEY_UP],
	"tune_down_fast": [KEY_DOWN],
	"choice_1": [KEY_1],
	"choice_2": [KEY_2],
	"choice_3": [KEY_3],
	"skip": [KEY_SPACE, KEY_ENTER],
}

var data := {
	"graphics_quality": 1,
	"resolution_index": 0,
	"fullscreen": false,
	"master_volume": 0.8,
	"music_volume": 0.6,
	"sfx_volume": 0.85,
	"voice_volume": 0.9,
	"mouse_sensitivity": 0.35,
	"subtitles": true,
	"radio_tts": true,
	"language": "en",
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_input()
	_register_translations()
	load_settings()
	apply_language()
	# Window changes must wait until the main window exists.
	apply_display.call_deferred()


func _register_input() -> void:
	for action: String in KEY_ACTIONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key: int in KEY_ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)


func get_value(key: String) -> Variant:
	return data.get(key)


func set_value(key: String, value: Variant) -> void:
	data[key] = value
	save_settings()
	apply_audio()
	if key in ["resolution_index", "fullscreen"]:
		apply_display()
	if key == "language":
		apply_language()
	settings_changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		first_launch = true
		data["language"] = "uz" if OS.get_locale_language() == "uz" else "en"
		return
	# Settings saved before languages existed: still ask once.
	if not cfg.has_section_key("settings", "language"):
		first_launch = true
	for key: String in data.keys():
		var v: Variant = cfg.get_value("settings", key, data[key])
		# Guard against hand-edited files with the wrong type.
		if typeof(v) == typeof(data[key]) or (typeof(data[key]) == TYPE_FLOAT and typeof(v) == TYPE_INT):
			data[key] = v


func save_settings() -> void:
	var cfg := ConfigFile.new()
	for key: String in data.keys():
		cfg.set_value("settings", key, data[key])
	cfg.save(PATH)


func _register_translations() -> void:
	var t := Translation.new()
	t.locale = "uz"
	var text := LocaleUz.all()
	for src: String in text:
		t.add_message(src, text[src])
	TranslationServer.add_translation(t)


func apply_language() -> void:
	var lang: String = data.get("language", "en")
	if lang not in LANGUAGES:
		lang = "en"
	TranslationServer.set_locale(lang)


func language_index() -> int:
	return maxi(0, LANGUAGES.find(str(data.get("language", "en"))))


func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if data["fullscreen"]:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var idx: int = clampi(data["resolution_index"], 0, RESOLUTIONS.size() - 1)
		var size := RESOLUTIONS[idx]
		var screen := DisplayServer.screen_get_size()
		size = Vector2i(mini(size.x, screen.x), mini(size.y, screen.y))
		DisplayServer.window_set_size(size)
		DisplayServer.window_set_position((screen - size) / 2)


func apply_audio() -> void:
	_set_bus("Master", data["master_volume"])
	_set_bus("Music", data["music_volume"])
	_set_bus("SFX", data["sfx_volume"])
	_set_bus("Ambient", data["sfx_volume"])
	_set_bus("Radio", data["voice_volume"])


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


func mouse_sensitivity() -> float:
	# Radians per pixel of mouse motion.
	return float(data["mouse_sensitivity"]) * 0.006
