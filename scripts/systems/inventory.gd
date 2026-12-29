extends Node
## Item storage. Items are counted by id; definitions live in ItemDB.

signal item_added(id: String, count: int)
signal item_removed(id: String, count: int)
signal changed

var items: Dictionary = {}
## Insertion order, so the UI lists items in the order they were found.
var order: Array[String] = []


func reset() -> void:
	items.clear()
	order.clear()
	changed.emit()


func add_item(id: String, count: int = 1) -> void:
	if count <= 0:
		return
	items[id] = int(items.get(id, 0)) + count
	if id not in order:
		order.append(id)
	if ItemDB.is_readable(id):
		GameState.register_document(id)
	GameState.set_flag("has_" + id)
	item_added.emit(id, count)
	changed.emit()


func remove_item(id: String, count: int = 1) -> bool:
	if count_of(id) < count:
		return false
	items[id] = int(items[id]) - count
	if int(items[id]) <= 0:
		items.erase(id)
		order.erase(id)
		GameState.set_flag("has_" + id, false)
	item_removed.emit(id, count)
	changed.emit()
	return true


func has_item(id: String) -> bool:
	return count_of(id) > 0


func count_of(id: String) -> int:
	return int(items.get(id, 0))


func to_dict() -> Dictionary:
	return {"items": items.duplicate(), "order": order.duplicate()}


func from_dict(d: Dictionary) -> void:
	items.clear()
	order.clear()
	var src: Dictionary = d.get("items", {})
	for id: String in src:
		items[id] = int(src[id])
	for id: Variant in d.get("order", []):
		if items.has(str(id)):
			order.append(str(id))
	for id: String in items:
		if id not in order:
			order.append(id)
	changed.emit()
