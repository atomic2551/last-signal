class_name Interactable
extends StaticBody3D
## Base for anything the player can use with [E]. Sits on physics layer 2.
## Logic can be added by subclassing (_on_interact) or by assigning `on_interact`.

signal interacted(player: Node)

@export var prompt_text: String = "Examine"
## Shown when interacted with (and the item requirement is met).
@export_multiline var examine_text: String = ""
@export var required_item: String = ""
@export var consume_item: bool = false
@export var missing_text: String = "Something is missing."
## Flag set after a successful interaction. Also used to restore state on load.
@export var set_flag: String = ""
@export var objective: String = ""
@export var one_shot: bool = false
@export var sound: String = ""

var enabled: bool = true
var on_interact: Callable


func _init() -> void:
	collision_layer = 2
	collision_mask = 0


func can_interact() -> bool:
	return enabled


func get_prompt() -> String:
	return "[E]  " + prompt_text


func interact(player: Node) -> void:
	if not enabled:
		return
	if required_item != "" and not Inventory.has_item(required_item):
		player.show_message(missing_text)
		return
	if required_item != "" and consume_item:
		Inventory.remove_item(required_item)
	if sound != "":
		AudioManager.play_sfx(sound)
	if examine_text != "":
		player.show_message(examine_text)
	_on_interact(player)
	if on_interact.is_valid():
		on_interact.call(player)
	if set_flag != "":
		GameState.set_flag(set_flag)
	if objective != "":
		QuestSystem.set_objective(objective)
	if one_shot:
		enabled = false
	interacted.emit(player)


## Override in subclasses.
func _on_interact(_player: Node) -> void:
	pass


## Adds a box collision shape sized to the visual.
func add_box_shape(size: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = offset
	add_child(cs)
