extends Node
## JSON save slots plus an autosave used by checkpoints.

signal saved(slot: String)

const DIR := "user://saves"
const SLOTS: Array[String] = ["auto", "slot1", "slot2", "slot3"]
const VERSION := 1


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)


func slot_path(slot: String) -> String:
	return "%s/%s.json" % [DIR, slot]


## Gathers state from every system and the player. Returns false if not in the world.
func save_game(slot: String, checkpoint: String = "") -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or not player.has_method("to_dict"):
		return false
	var data := {
		"version": VERSION,
		"meta": {
			"timestamp": Time.get_datetime_string_from_system(false, true),
			"chapter": GameState.chapter,
			"chapter_title": GameState.CHAPTER_TITLES.get(GameState.chapter, ""),
			"objective": QuestSystem.current_text(),
			"playtime": GameState.playtime,
			"checkpoint": checkpoint,
		},
		"game_state": GameState.to_dict(),
		"inventory": Inventory.to_dict(),
		"quests": QuestSystem.to_dict(),
		"radio": RadioSystem.to_dict(),
		"player": player.to_dict(),
	}
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		push_error("Could not write save: %s" % slot_path(slot))
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	saved.emit(slot)
	return true


func autosave(checkpoint: String) -> void:
	save_game("auto", checkpoint)


func read_slot(slot: String) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Corrupt save ignored: %s" % path)
		return {}
	return parsed


func has_slot(slot: String) -> bool:
	return not read_slot(slot).is_empty()


func load_game(slot: String) -> bool:
	var data := read_slot(slot)
	if data.is_empty():
		return false
	GameState.start_from_save(data)
	return true


## Most recently written slot, for "Continue".
func latest_slot() -> String:
	var best := ""
	var best_time := -1
	for slot in SLOTS:
		var path := slot_path(slot)
		if FileAccess.file_exists(path):
			var t := FileAccess.get_modified_time(path)
			if t > best_time and has_slot(slot):
				best_time = t
				best = slot
	return best


func delete_slot(slot: String) -> void:
	if FileAccess.file_exists(slot_path(slot)):
		DirAccess.remove_absolute(slot_path(slot))


## Human-readable one-line description of a slot.
func describe(slot: String) -> String:
	var data := read_slot(slot)
	if data.is_empty():
		return tr("— empty —")
	var meta: Dictionary = data.get("meta", {})
	var minutes := int(float(meta.get("playtime", 0.0)) / 60.0)
	return tr("Ch.%d %s  ·  %s  ·  %d min") % [
		int(meta.get("chapter", 1)), tr(str(meta.get("chapter_title", ""))),
		str(meta.get("timestamp", "")), minutes,
	]
