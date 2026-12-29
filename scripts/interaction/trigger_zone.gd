class_name TriggerZone
extends Area3D
## Fires once (or every time) the player enters. Used for checkpoints, story beats and boundaries.

signal triggered(player: Node)

@export var once: bool = true
## Flag set when triggered; if already set at load time the zone stays dormant.
@export var set_flag: String = ""
@export var checkpoint_id: String = ""

var on_enter: Callable
## Optional gate: return false to ignore the player this time.
var condition: Callable
var _fired := false


func _init() -> void:
	collision_layer = 0
	collision_mask = 1
	monitorable = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	if once and set_flag != "" and GameState.has_flag(set_flag):
		_fired = true


static func create_sphere(parent: Node, pos: Vector3, radius: float) -> TriggerZone:
	var z := TriggerZone.new()
	var shape := SphereShape3D.new()
	shape.radius = radius
	var cs := CollisionShape3D.new()
	cs.shape = shape
	z.add_child(cs)
	parent.add_child(z)
	z.global_position = pos
	return z


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player"):
		return
	if once and _fired:
		return
	if condition.is_valid() and not condition.call():
		return
	_fired = true
	if set_flag != "":
		GameState.set_flag(set_flag)
	if on_enter.is_valid():
		on_enter.call(body)
	if checkpoint_id != "":
		SaveManager.autosave(checkpoint_id)
	triggered.emit(body)
