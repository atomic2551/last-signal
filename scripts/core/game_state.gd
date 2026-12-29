extends Node
## Global story state: flags, chapter, AI trust, discovered documents and scene routing.

signal flag_changed(flag: String, value: Variant)
signal chapter_changed(chapter: int)
signal trust_changed(value: int)

const WORLD_SCENE := "res://scenes/world/island.tscn"
const MENU_SCENE := "res://scenes/main/main_menu.tscn"

const CHAPTER_TITLES := {
	1: "ARRIVAL",
	2: "THE FOREST",
	3: "POWER RESTORATION",
	4: "THE HIDDEN FREQUENCY",
	5: "THE UNDERGROUND FACILITY",
	6: "THE LAST SIGNAL",
}

var flags: Dictionary = {}
var chapter: int = 1
## Positive = player trusts / obeys the voice. Negative = suspicion.
var ai_trust: int = 0
var documents_found: Array[String] = []
var playtime: float = 0.0
## Save data waiting to be applied by the world after a scene change.
var pending_load: Dictionary = {}
## Counts open UI layers that should block player input.
var ui_block_count: int = 0


func _process(delta: float) -> void:
	if get_tree().current_scene and get_tree().current_scene.name == "Island" and not get_tree().paused:
		playtime += delta


# --- Flags -------------------------------------------------------------------

func set_flag(flag: String, value: Variant = true) -> void:
	if flags.get(flag) == value:
		return
	flags[flag] = value
	flag_changed.emit(flag, value)


func has_flag(flag: String) -> bool:
	return bool(flags.get(flag, false))


func get_flag(flag: String, default: Variant = null) -> Variant:
	return flags.get(flag, default)


func check_conditions(requires: Array, excludes: Array) -> bool:
	for f: String in requires:
		if not has_flag(f):
			return false
	for f: String in excludes:
		if has_flag(f):
			return false
	return true


func add_trust(amount: int) -> void:
	if amount == 0:
		return
	ai_trust += amount
	trust_changed.emit(ai_trust)


func set_chapter(value: int) -> void:
	if value == chapter:
		return
	chapter = value
	chapter_changed.emit(chapter)


func register_document(id: String) -> void:
	if id not in documents_found:
		documents_found.append(id)
		set_flag("read_" + id)


func is_input_blocked() -> bool:
	return ui_block_count > 0


func push_ui_block() -> void:
	ui_block_count += 1


func pop_ui_block() -> void:
	ui_block_count = maxi(0, ui_block_count - 1)


# --- Scene routing -----------------------------------------------------------

func reset() -> void:
	flags.clear()
	chapter = 1
	ai_trust = 0
	documents_found.clear()
	playtime = 0.0
	pending_load = {}
	ui_block_count = 0
	Inventory.reset()
	QuestSystem.reset()
	RadioSystem.reset()
	DialogueSystem.clear_queue()
	DialogueSystem.stop()


func new_game() -> void:
	reset()
	_change_to(WORLD_SCENE)


func start_from_save(save_data: Dictionary) -> void:
	reset()
	from_dict(save_data.get("game_state", {}))
	Inventory.from_dict(save_data.get("inventory", {}))
	QuestSystem.from_dict(save_data.get("quests", {}))
	RadioSystem.from_dict(save_data.get("radio", {}))
	pending_load = save_data
	_change_to(WORLD_SCENE)


func go_to_main_menu() -> void:
	reset()
	_change_to(MENU_SCENE)


func _change_to(path: String) -> void:
	get_tree().paused = false
	AudioManager.stop_voice()
	get_tree().change_scene_to_file(path)


# --- Serialization -----------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"flags": flags.duplicate(),
		"chapter": chapter,
		"ai_trust": ai_trust,
		"documents_found": documents_found.duplicate(),
		"playtime": playtime,
	}


func from_dict(d: Dictionary) -> void:
	flags = d.get("flags", {}).duplicate()
	chapter = int(d.get("chapter", 1))
	ai_trust = int(d.get("ai_trust", 0))
	documents_found.clear()
	for id: Variant in d.get("documents_found", []):
		documents_found.append(str(id))
	playtime = float(d.get("playtime", 0.0))
