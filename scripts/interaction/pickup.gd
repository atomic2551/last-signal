class_name Pickup
extends Interactable
## An item lying in the world. Adds itself to the inventory and disappears.
## `pickup_id` makes the pickup stay collected after loading a save.

@export var item_id: String = ""
@export var count: int = 1
@export var pickup_id: String = ""


func _ready() -> void:
	if prompt_text == "Examine":
		prompt_text = "Pick up " + ItemDB.item_name(item_id)
	if pickup_id != "" and GameState.has_flag("picked_" + pickup_id):
		queue_free()


func _on_interact(player: Node) -> void:
	Inventory.add_item(item_id, count)
	if pickup_id != "":
		GameState.set_flag("picked_" + pickup_id)
	var label := ItemDB.item_name(item_id)
	if count > 1:
		label += " ×%d" % count
	if ItemDB.is_readable(item_id):
		AudioManager.play_sfx("paper")
		get_tree().call_group("document_reader", "open_item", item_id)
	else:
		AudioManager.play_sfx("pickup", -4.0)
	player.show_message("Picked up: " + label)
	enabled = false
	queue_free()
