class_name Pickup
extends Interactable
## An item lying in the world. Adds itself to the inventory and disappears.
## `pickup_id` makes the pickup stay collected after loading a save.

@export var item_id: String = ""
@export var count: int = 1
@export var pickup_id: String = ""


func _ready() -> void:
	if prompt_text == "Examine":
		prompt_text = ""
	if pickup_id != "" and GameState.has_flag("picked_" + pickup_id):
		queue_free()


func get_prompt() -> String:
	if prompt_text == "":
		return "[E]  " + tr("Pick up %s") % tr(ItemDB.item_name(item_id))
	return super()


func _on_interact(player: Node) -> void:
	Inventory.add_item(item_id, count)
	if pickup_id != "":
		GameState.set_flag("picked_" + pickup_id)
	var label := tr(ItemDB.item_name(item_id))
	if count > 1:
		label += " ×%d" % count
	if ItemDB.is_readable(item_id):
		AudioManager.play_sfx("paper")
		AudioManager.play_sfx("discover", -8.0)
		get_tree().call_group("document_reader", "open_item", item_id)
	else:
		AudioManager.play_sfx("pickup", -4.0)
	player.show_message(tr("Picked up: %s") % label)
	enabled = false
	queue_free()
