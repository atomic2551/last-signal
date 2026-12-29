extends Node
## Starts an ending sequence and remembers which endings the player has seen.

const SCENE := "res://scenes/ending/ending.tscn"
const PATH := "user://endings.cfg"
const TITLES := {
	"escape": "THE ESCAPE",
	"transmission": "THE TRANSMISSION",
	"truth": "THE TRUTH",
}

var current: String = ""


func play(id: String) -> void:
	current = id
	GameState.set_flag("ending", id)
	_remember(id)
	DialogueSystem.clear_queue()
	DialogueSystem.stop()
	RadioSystem.set_on(false)
	AudioManager.stop_voice()
	AudioManager.stop_all_ambient()
	GameState.ui_block_count = 0
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().change_scene_to_file(SCENE)


func _remember(id: String) -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	cfg.set_value("seen", id, true)
	cfg.save(PATH)


func seen() -> Array[String]:
	var out: Array[String] = []
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return out
	for id: String in TITLES:
		if cfg.get_value("seen", id, false):
			out.append(id)
	return out
