extends Node
## Tracks the current objective and completed objectives.

signal objective_changed(id: String, text: String)

var current: String = ""
var completed: Array[String] = []


func reset() -> void:
	current = ""
	completed.clear()


func set_objective(id: String) -> void:
	if id == current or id in completed:
		return
	if current != "":
		completed.append(current)
	current = id
	objective_changed.emit(id, QuestDB.text(id))


func current_text() -> String:
	return QuestDB.text(current)


func to_dict() -> Dictionary:
	return {"current": current, "completed": completed.duplicate()}


func from_dict(d: Dictionary) -> void:
	current = str(d.get("current", ""))
	completed.clear()
	for id: Variant in d.get("completed", []):
		completed.append(str(id))
