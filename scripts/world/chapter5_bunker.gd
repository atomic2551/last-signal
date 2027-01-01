class_name Chapter5Bunker
extends Node3D
## Chapters 5-6. The bunker entrance (card + keypad, Puzzle 2), the underground
## facility (lab, power room with Puzzle 4, quarters, security) and the AI core
## where the final decision (Puzzle 5) is made.
## The facility is built far from the island at ORIGIN and reached by a fade.

const ENTRANCE := Vector3(-20.0, 0.0, -110.0)
const ORIGIN := Vector3(600.0, 0.0, 600.0)
const DOOR_CODE := "1703"
const H := 3.2
const CONCRETE := Color(0.36, 0.37, 0.36)
const FLOOR := Color(0.16, 0.17, 0.17)
const TOTAL_HIDDEN := 7

var terrain: IslandTerrain
var interior: Node3D
var _entrance_door: Node3D
var _blast_door: Node3D
var _lights: Array[OmniLight3D] = []
var _archive_screen: MeshInstance3D
var _core_rings: Array[Node3D] = []
var _core_light: OmniLight3D


static func is_inside(pos: Vector3) -> bool:
	return pos.x > 400.0


func build(t: IslandTerrain) -> void:
	terrain = t
	_build_entrance()
	interior = Node3D.new()
	interior.name = "Facility"
	add_child(interior)
	interior.position = ORIGIN
	_build_facility()
	_build_core()
	GameState.flag_changed.connect(_on_flag_changed)
	_apply_power.call_deferred()


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height_at(x, z), z)


func world_ui() -> Node:
	return get_tree().get_first_node_in_group("game_ui")


func the_world() -> Node:
	return get_tree().get_first_node_in_group("world")


# --- Entrance ---------------------------------------------------------------------------

func _build_entrance() -> void:
	var r := Node3D.new()
	r.name = "BunkerEntrance"
	add_child(r)
	var g := ground(ENTRANCE.x, ENTRANCE.z)
	r.position = g
	# Concrete block set into the clearing, door facing south (+z, toward the trail).
	Props.box(r, Vector3(8.0, 3.6, 6.0), Vector3(0, 1.4, -3.5), CONCRETE)
	Props.box(r, Vector3(9.0, 0.4, 7.0), Vector3(0, 3.3, -3.2), Color(0.3, 0.3, 0.3))
	Props.box(r, Vector3(1.6, 3.0, 1.2), Vector3(-2.3, 1.3, 0.1), CONCRETE)
	Props.box(r, Vector3(1.6, 3.0, 1.2), Vector3(2.3, 1.3, 0.1), CONCRETE)
	Props.label(r, "KESTREL STATION — FACILITY ACCESS A\nAUTHORIZED PERSONNEL ONLY", Vector3(0, 2.75, -0.48), Vector3.ZERO, 0.2, Color(0.85, 0.75, 0.2))
	# Hazard light above the door.
	var warn := OmniLight3D.new()
	warn.light_color = Color(1.0, 0.55, 0.15)
	warn.light_energy = 1.6
	warn.omni_range = 8.0
	r.add_child(warn)
	warn.position = Vector3(0, 3.0, 0.2)
	LightFlicker.attach(warn, "blink", 2.2)
	# Sliding door.
	_entrance_door = Node3D.new()
	r.add_child(_entrance_door)
	var door := Props.box(_entrance_door, Vector3(3.0, 2.8, 0.25), Vector3(0, 1.4, -0.5), Color(0.25, 0.27, 0.26))
	door.name = "DoorBody"
	for i in 5:
		Props.box(_entrance_door, Vector3(0.45, 0.12, 0.02), Vector3(-1.2 + i * 0.6, 0.3, -0.36), Color(0.9, 0.75, 0.1), Vector3(0, 0, 35), false)
	if GameState.has_flag("bunker_open"):
		_entrance_door.position.y = 2.7
	# Keypad with card reader.
	var keypad := Interactable.new()
	keypad.prompt_text = "Use keypad"
	keypad.required_item = "card_bunker"
	keypad.missing_text = "A card reader and a keypad. Without an access card, the keypad stays dark."
	keypad.on_interact = func(_p: Node) -> void:
		if GameState.has_flag("bunker_open"):
			return
		world_ui().open_keypad(DOOR_CODE, _open_entrance)
	r.add_child(keypad)
	keypad.position = Vector3(1.7, 1.4, 0.75)
	keypad.add_box_shape(Vector3(0.4, 0.5, 0.2))
	Props.box(keypad, Vector3(0.25, 0.35, 0.05), Vector3.ZERO, Color(0.1, 0.1, 0.1), Vector3.ZERO, false)
	var key_light := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.18, 0.06, 0.02)
	key_light.mesh = km
	key_light.material_override = Props.glow_mat(Color(0.9, 0.2, 0.1), 3.0)
	keypad.add_child(key_light)
	key_light.position = Vector3(0, 0.12, 0.04)
	# Walk-in trigger behind the opened door.
	var enter := Interactable.new()
	enter.prompt_text = "Descend into the bunker"
	enter.on_interact = func(_p: Node) -> void: _enter_facility()
	r.add_child(enter)
	enter.position = Vector3(0, 1.3, -0.15)
	enter.add_box_shape(Vector3(2.6, 2.4, 0.3))
	# Dark stairwell revealed when the door slides up.
	var void_mesh := BoxMesh.new()
	void_mesh.size = Vector3(2.8, 2.7, 0.02)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color.BLACK
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	Props.add_mesh(r, void_mesh, Vector3(0, 1.35, -0.49), Vector3.ZERO, black, false)
	enter.enabled = GameState.has_flag("bunker_open")
	enter.set_meta("is_bunker_enter", true)
	_entrance_door.set_meta("enter", enter)


func _open_entrance() -> void:
	GameState.set_flag("bunker_open")
	AudioManager.play_sfx("door")
	var tw := _entrance_door.create_tween()
	tw.tween_property(_entrance_door, "position:y", 2.7, 2.0).set_trans(Tween.TRANS_SINE)
	(_entrance_door.get_meta("enter") as Interactable).enabled = true
	get_tree().call_group("hud", "show_message", "ACCESS GRANTED. Stairs lead down into the dark.")


func _enter_facility() -> void:
	var w := the_world()
	await w.travel(ORIGIN + Vector3(0, 0.1, 2.0), ORIGIN + Vector3(0, 1.6, -20.0), "bunker")
	if GameState.chapter < 5:
		GameState.set_chapter(5)
	if not GameState.has_flag("heard_bunker_entry"):
		GameState.set_flag("heard_bunker_entry")
		DialogueSystem.play_when_free("spk_bunker_entry", "ai")


func _exit_facility() -> void:
	var w := the_world()
	var out := ground(ENTRANCE.x, ENTRANCE.z + 3.0) + Vector3(0, 0.1, 0)
	await w.travel(out, out + Vector3(0, 1.0, 10.0), "outside")


# --- Facility ----------------------------------------------------------------------------

## Builds a rectangular room (local coords). doors: [[side, center, width], ...], side in n/s/e/w.
func room(x0: float, x1: float, z0: float, z1: float, doors: Array, with_ceiling: bool = true) -> void:
	var r := interior
	Props.box(r, Vector3(x1 - x0, 0.2, z1 - z0), Vector3((x0 + x1) * 0.5, -0.1, (z0 + z1) * 0.5), FLOOR)
	if with_ceiling:
		Props.box(r, Vector3(x1 - x0, 0.2, z1 - z0), Vector3((x0 + x1) * 0.5, H + 0.1, (z0 + z1) * 0.5), Color(0.25, 0.25, 0.25))
	_wall(x0, x1, z0, "n", doors, true)
	_wall(x0, x1, z1, "s", doors, true)
	_wall(z0, z1, x0, "w", doors, false)
	_wall(z0, z1, x1, "e", doors, false)


func _wall(a0: float, a1: float, fixed: float, side: String, doors: Array, along_x: bool) -> void:
	var gaps: Array = []
	for d: Array in doors:
		if d[0] == side:
			gaps.append([float(d[1]) - float(d[2]) * 0.5, float(d[1]) + float(d[2]) * 0.5])
	gaps.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var cursor := a0
	var segments: Array = []
	for gap: Array in gaps:
		if gap[0] > cursor:
			segments.append([cursor, gap[0]])
		# Lintel above the doorway.
		segments.append([gap[0], gap[1], true])
		cursor = gap[1]
	if cursor < a1:
		segments.append([cursor, a1])
	for seg: Array in segments:
		var length: float = seg[1] - seg[0]
		var mid: float = (seg[0] + seg[1]) * 0.5
		var lintel := seg.size() > 2
		var hh := 0.7 if lintel else H
		var y := H - 0.35 if lintel else H * 0.5
		var size := Vector3(length, hh, 0.3) if along_x else Vector3(0.3, hh, length)
		var pos := Vector3(mid, y, fixed) if along_x else Vector3(fixed, y, mid)
		Props.box(interior, size, pos, CONCRETE)


func ceiling_light(pos: Vector3, energy: float = 1.4, flicker: bool = false) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.85, 0.92, 1.0)
	l.light_energy = energy
	l.omni_range = 9.0
	l.set_meta("energy_on", energy)
	interior.add_child(l)
	l.position = pos + Vector3(0, H - 0.4, 0)
	_lights.append(l)
	if flicker:
		LightFlicker.attach(l, "flicker")
	var tube := BoxMesh.new()
	tube.size = Vector3(1.2, 0.06, 0.15)
	Props.add_mesh(interior, tube, pos + Vector3(0, H - 0.05, 0), Vector3.ZERO, Props.glow_mat(Color(0.85, 0.92, 1.0), 2.0), false)


func _emergency_light(pos: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.15, 0.1)
	l.light_energy = 0.5
	l.omni_range = 7.0
	interior.add_child(l)
	l.position = pos + Vector3(0, H - 0.3, 0)


func item(parent: Node3D, item_id: String, pid: String, pos: Vector3, size: Vector3, color: Color, prompt: String) -> void:
	var p := Pickup.new()
	p.item_id = item_id
	p.pickup_id = pid
	p.prompt_text = prompt
	parent.add_child(p)
	p.position = pos
	p.add_box_shape(size + Vector3(0.2, 0.15, 0.2))
	Props.box(p, size, Vector3.ZERO, color, Vector3(0, 12, 0), false)


func look(prompt: String, text: String, pos: Vector3, size: Vector3, flag: String = "") -> Interactable:
	var it := Interactable.new()
	it.prompt_text = prompt
	it.examine_text = text
	it.set_flag = flag
	interior.add_child(it)
	it.position = pos
	it.add_box_shape(size)
	return it


func desk(pos: Vector3, screen_on: bool) -> MeshInstance3D:
	Props.box(interior, Vector3(1.6, 0.06, 0.7), pos + Vector3(0, 0.76, 0), Color(0.3, 0.3, 0.32))
	Props.box(interior, Vector3(1.5, 0.74, 0.6), pos + Vector3(0, 0.37, 0), Color(0.22, 0.22, 0.24))
	var sm := BoxMesh.new()
	sm.size = Vector3(0.55, 0.36, 0.04)
	var mat := Props.glow_mat(Color(0.2, 0.85, 0.45), 1.2) if screen_on else Props.mat(Color(0.04, 0.05, 0.05))
	return Props.add_mesh(interior, sm, pos + Vector3(0, 1.0, -0.2), Vector3(-8, 0, 0), mat, false) as MeshInstance3D


func _build_facility() -> void:
	# Stair landing, main corridor and side rooms.
	room(-3.0, 3.0, -4.0, 4.0, [["n", 0.0, 2.4]])
	room(-2.0, 2.0, -40.0, -4.0, [["s", 0.0, 2.4], ["n", 0.0, 3.0], ["w", -12.0, 1.6], ["e", -12.0, 1.6], ["w", -28.0, 1.6], ["e", -28.0, 1.6]])
	room(-14.0, -2.0, -18.0, -6.0, [["e", -12.0, 1.6]])
	room(2.0, 12.0, -17.0, -7.0, [["w", -12.0, 1.6]])
	room(-12.0, -2.0, -34.0, -22.0, [["e", -28.0, 1.6]])
	room(2.0, 10.0, -33.0, -23.0, [["w", -28.0, 1.6]])

	# Stairs back up.
	for i in 6:
		Props.box(interior, Vector3(2.4, 0.2, 0.4), Vector3(0, 0.15 + i * 0.3, 3.7 - i * 0.05), Color(0.3, 0.3, 0.3), Vector3.ZERO, false)
	var up := Interactable.new()
	up.prompt_text = "Climb back to the surface"
	up.on_interact = func(_p: Node) -> void: _exit_facility()
	interior.add_child(up)
	up.position = Vector3(0, 1.0, 3.5)
	up.add_box_shape(Vector3(2.4, 2.0, 0.6))
	Props.label(interior, "LEVEL B1 — RESEARCH", Vector3(0, 2.6, -3.82), Vector3.ZERO, 0.25, Color(0.85, 0.8, 0.6))

	for z: float in [-1.0, -9.0, -17.0, -25.0, -33.0]:
		ceiling_light(Vector3(0, 0, z), 1.3, z == -17.0)
	for z: float in [-6.0, -22.0, -38.0]:
		_emergency_light(Vector3(0, 0, z))
	Props.label(interior, "← LAB      POWER →", Vector3(0, 2.4, -10.5), Vector3.ZERO, 0.18, Color(0.8, 0.8, 0.7))
	Props.label(interior, "← QUARTERS      SECURITY →", Vector3(0, 2.4, -26.5), Vector3.ZERO, 0.18, Color(0.8, 0.8, 0.7))

	_build_lab()
	_build_power_room()
	_build_quarters()
	_build_security()
	_build_blast_door()

	var radio_hint := TriggerZone.create_sphere(interior, ORIGIN + Vector3(0, 1, -6), 2.0)
	radio_hint.set_flag = "bunker_radio_hint"
	radio_hint.on_enter = func(p: Node) -> void:
		p.show_message("Your radio crackles. Something is broadcasting down here on more than one channel.")


func _build_lab() -> void:
	ceiling_light(Vector3(-8, 0, -12), 1.2, true)
	desk(Vector3(-11.5, 0, -8.0), true)
	desk(Vector3(-7.5, 0, -8.0), false)
	_archive_screen = desk(Vector3(-11.5, 0, -15.5), false)
	for i in 4:
		var rack := Props.box(interior, Vector3(0.8, 2.2, 0.9), Vector3(-3.0, 1.1, -7.5 - i * 1.0), Color(0.12, 0.12, 0.13))
		rack.rotation_degrees.y = 0
		var led := BoxMesh.new()
		led.size = Vector3(0.02, 0.03, 0.5)
		Props.add_mesh(interior, led, Vector3(-3.42, 1.5 - (i % 3) * 0.3, -7.5 - i * 1.0), Vector3.ZERO, Props.glow_mat(Color(0.2, 1.0, 0.4) if i % 2 == 0 else Color(1.0, 0.5, 0.1), 3.0), false)
	item(interior, "doc_echo_proposal", "echo_proposal", Vector3(-7.2, 0.82, -7.9), Vector3(0.25, 0.04, 0.32), Color(0.75, 0.72, 0.62), "Read proposal")
	look("Read whiteboard", "Marker on the whiteboard: 'ECHO v7 asked: WHY DO YOU TURN ME OFF AT NIGHT?' Underneath, in another hand: 'Stop answering it, Adrian.'", Vector3(-13.85, 1.6, -12.0), Vector3(0.1, 1.0, 2.0), "read_whiteboard")
	Props.box(interior, Vector3(0.05, 1.0, 2.0), Vector3(-13.82, 1.6, -12.0), Color(0.88, 0.88, 0.85), Vector3.ZERO, false)
	var term := Interactable.new()
	term.prompt_text = "Use archive terminal"
	term.on_interact = func(p: Node) -> void:
		if not PowerPanel.is_on("archive"):
			p.show_message("ARCHIVE TERMINAL — NO POWER. Route power to it from the power room.")
			return
		if Inventory.has_item("doc_lethe_protocol"):
			p.show_message("ARCHIVE: no further records accessible at this clearance.")
			return
		Inventory.add_item("doc_lethe_protocol")
		AudioManager.play_sfx("lock")
		get_tree().call_group("document_reader", "open_item", "doc_lethe_protocol")
	interior.add_child(term)
	term.position = Vector3(-11.5, 1.0, -15.6)
	term.add_box_shape(Vector3(0.8, 0.6, 0.6))


func _build_power_room() -> void:
	ceiling_light(Vector3(7, 0, -12), 1.0)
	for i in 3:
		Props.box(interior, Vector3(1.4, 2.0, 1.0), Vector3(10.8, 1.0, -9.0 - i * 1.6), Color(0.28, 0.3, 0.28))
	var panel_mesh := Props.box(interior, Vector3(2.0, 1.4, 0.15), Vector3(7.0, 1.5, -16.8), Color(0.3, 0.32, 0.31), Vector3.ZERO, false)
	panel_mesh.name = "DistributionPanel"
	var gauge := BoxMesh.new()
	gauge.size = Vector3(1.6, 0.3, 0.02)
	Props.add_mesh(interior, gauge, Vector3(7.0, 1.95, -16.72), Vector3.ZERO, Props.glow_mat(Color(0.3, 0.9, 0.5), 1.0), false)
	var panel := Interactable.new()
	panel.prompt_text = "Use power distribution panel"
	panel.on_interact = func(_p: Node) -> void: world_ui().open_power()
	interior.add_child(panel)
	panel.position = Vector3(7.0, 1.5, -16.6)
	panel.add_box_shape(Vector3(2.0, 1.4, 0.4))
	item(interior, "doc_power_memo", "power_memo", Vector3(8.4, 1.1, -16.65), Vector3(0.2, 0.28, 0.01), Color(0.9, 0.88, 0.78), "Read memo")
	var hum := AudioManager.attach_loop(interior, "hum", -6.0, 4.0)
	hum.position = Vector3(10.5, 1.0, -11.0)


func _build_quarters() -> void:
	ceiling_light(Vector3(-7, 0, -28), 0.7, true)
	for i in 3:
		var z := -24.0 - i * 3.2
		Props.box(interior, Vector3(2.0, 0.4, 0.9), Vector3(-10.5, 0.4, z), Color(0.3, 0.3, 0.32))
		Props.box(interior, Vector3(2.0, 0.4, 0.9), Vector3(-10.5, 1.6, z), Color(0.3, 0.3, 0.32))
		Props.box(interior, Vector3(1.9, 0.12, 0.85), Vector3(-10.5, 0.66, z), Color(0.45, 0.42, 0.36), Vector3.ZERO, false)
	for i in 4:
		Props.box(interior, Vector3(0.6, 1.9, 0.5), Vector3(-5.0 + i * 0.65, 0.95, -33.5), Color(0.35, 0.4, 0.42))
	item(interior, "doc_personnel_rowan", "personnel_rowan", Vector3(-3.05, 1.4, -33.2), Vector3(0.25, 0.32, 0.03), Color(0.7, 0.62, 0.45), "Open locker: ROWAN")
	look("Examine bunk", "A child's drawing taped above a bunk: a tower, a house, and a stick figure labeled 'DAD AT WORK'. On the back, in crayon: 'MIRA, AGE 9'.", Vector3(-10.5, 1.0, -27.2), Vector3(2.0, 1.6, 0.9))


func _build_security() -> void:
	ceiling_light(Vector3(6, 0, -28), 0.6)
	for i in 3:
		var sm := BoxMesh.new()
		sm.size = Vector3(0.7, 0.5, 0.05)
		Props.add_mesh(interior, sm, Vector3(4.5 + i * 0.9, 1.6, -32.7), Vector3.ZERO, Props.glow_mat(Color(0.55, 0.6, 0.6), 0.6), false)
	desk(Vector3(5.4, 0, -31.8), false)
	look("Watch camera monitors", "CAM 4 — CORE: a pillar of light behind a blast door. For a second, every monitor shows the same thing: you, standing here, from behind.", Vector3(5.4, 1.6, -32.4), Vector3(2.8, 0.8, 0.4), "watched_cameras")
	item(interior, "battery", "security_battery", Vector3(8.8, 0.85, -24.0), Vector3(0.08, 0.12, 0.08), Color(0.8, 0.6, 0.1), "")
	Props.box(interior, Vector3(0.9, 0.8, 0.6), Vector3(8.8, 0.4, -24.0), Color(0.3, 0.3, 0.32))


func _build_blast_door() -> void:
	_blast_door = Node3D.new()
	interior.add_child(_blast_door)
	Props.box(_blast_door, Vector3(3.0, H, 0.5), Vector3(0, H * 0.5, -40.0), Color(0.3, 0.31, 0.3))
	for i in 6:
		Props.box(_blast_door, Vector3(0.5, 0.14, 0.02), Vector3(-1.25 + i * 0.5, 0.4, -39.74), Color(0.9, 0.75, 0.1), Vector3(0, 0, 35), false)
	Props.label(_blast_door, "CORE", Vector3(0, 2.2, -39.73), Vector3.ZERO, 0.6, Color(0.85, 0.8, 0.6))
	if GameState.has_flag("core_door_open"):
		_blast_door.position.y = H - 0.2
	var door_ui := Interactable.new()
	door_ui.prompt_text = "Open core blast door"
	door_ui.on_interact = func(p: Node) -> void:
		if GameState.has_flag("core_door_open"):
			return
		if not PowerPanel.is_on("door"):
			p.show_message("CORE DOOR — NO POWER.")
			QuestSystem.set_objective("restore_core_power")
			return
		if not PowerPanel.is_on("ventilation"):
			p.show_message("INTERLOCK HOLDING: VENTILATION OFFLINE. The door will not release.")
			return
		GameState.set_flag("core_door_open")
		AudioManager.play_sfx("door")
		var tw := _blast_door.create_tween()
		tw.tween_property(_blast_door, "position:y", H - 0.2, 2.5).set_trans(Tween.TRANS_SINE)
		DialogueSystem.play_when_free("spk_door_open", "ai")
	interior.add_child(door_ui)
	door_ui.position = Vector3(1.75, 1.3, -39.6)
	door_ui.add_box_shape(Vector3(0.5, 0.6, 0.3))
	Props.box(door_ui, Vector3(0.3, 0.4, 0.06), Vector3.ZERO, Color(0.1, 0.1, 0.1), Vector3.ZERO, false)


# --- AI core -------------------------------------------------------------------------------

func _build_core() -> void:
	room(-10.0, 10.0, -62.0, -40.0, [["s", 0.0, 3.0]], false)
	Props.box(interior, Vector3(20.0, 0.2, 22.0), Vector3(0, 7.1, -51.0), Color(0.15, 0.15, 0.16))
	for side: float in [-1.0, 1.0]:
		Props.box(interior, Vector3(0.3, 4.0, 22.0), Vector3(side * 10.0, 5.0, -51.0), CONCRETE)
	Props.box(interior, Vector3(20.0, 4.0, 0.3), Vector3(0, 5.0, -62.0), CONCRETE)
	Props.box(interior, Vector3(20.0, 3.8, 0.3), Vector3(0, 5.1, -40.0), CONCRETE)
	# The core: a column of light inside rotating rings.
	var core_pos := Vector3(0, 0, -53.0)
	Props.cylinder(interior, 1.6, 0.6, core_pos + Vector3(0, 0.3, 0), Color(0.15, 0.15, 0.17), Vector3.ZERO, true, 16)
	Props.cylinder(interior, 1.6, 0.6, core_pos + Vector3(0, 6.7, 0), Color(0.15, 0.15, 0.17), Vector3.ZERO, false, 16)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.6
	pillar.bottom_radius = 0.6
	pillar.height = 6.0
	pillar.radial_segments = 16
	var core_mat := Props.glow_mat(Color(0.55, 0.85, 1.0), 5.0)
	Props.add_mesh(interior, pillar, core_pos + Vector3(0, 3.6, 0), Vector3.ZERO, core_mat, false)
	for i in 3:
		var ring := Node3D.new()
		interior.add_child(ring)
		ring.position = core_pos + Vector3(0, 2.0 + i * 1.6, 0)
		var torus := TorusMesh.new()
		torus.inner_radius = 1.5 + i * 0.25
		torus.outer_radius = 1.65 + i * 0.25
		torus.rings = 24
		torus.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = torus
		mi.material_override = Props.mat(Color(0.5, 0.52, 0.55), 0.3, 0.8)
		ring.add_child(mi)
		ring.rotation_degrees = Vector3(20.0 * (i + 1), 0, 10.0 * i)
		_core_rings.append(ring)
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(0.55, 0.85, 1.0)
	_core_light.light_energy = 4.0
	_core_light.omni_range = 18.0
	_core_light.shadow_enabled = true
	interior.add_child(_core_light)
	_core_light.position = core_pos + Vector3(0, 3.5, 0)
	var core_sound := AudioManager.attach_loop(interior, "core", -9.0, 8.0)
	core_sound.position = core_pos + Vector3(0, 2.0, 0)
	# Cables on the floor.
	for i in 8:
		var a := TAU * i / 8.0
		Props.cylinder(interior, 0.08, 7.0, core_pos + Vector3(cos(a) * 4.5, 0.08, sin(a) * 4.5), Color(0.08, 0.08, 0.08), Vector3(90, rad_to_deg(-a) + 90.0, 0), false, 5)

	# Three decision consoles facing the core.
	_console(Vector3(-4.0, 0, -46.5), "SHUTDOWN", Color(0.9, 0.3, 0.25), "escape")
	_console(Vector3(0.0, 0, -45.5), "UPLINK", Color(0.95, 0.75, 0.2), "transmission")
	_console(Vector3(4.0, 0, -46.5), "LETHE REVERSAL", Color(0.4, 0.8, 1.0), "truth")

	var reveal := TriggerZone.create_sphere(interior, ORIGIN + Vector3(0, 1.0, -43.0), 2.5)
	reveal.set_flag = "entered_core"
	reveal.on_enter = func(_p: Node) -> void:
		if GameState.chapter < 6:
			GameState.set_chapter(6)
		DialogueSystem.clear_queue()
		if DialogueSystem.is_active():
			DialogueSystem.stop()
		GameState.set_flag("echo_trusts" if GameState.ai_trust >= 1 else "echo_doubts")
		DialogueSystem.start("core_reveal", "ai")


func _console(pos: Vector3, label_text: String, color: Color, ending: String) -> void:
	Props.box(interior, Vector3(1.4, 1.0, 0.7), pos + Vector3(0, 0.5, 0), Color(0.2, 0.21, 0.23))
	var sm := BoxMesh.new()
	sm.size = Vector3(1.1, 0.05, 0.5)
	Props.add_mesh(interior, sm, pos + Vector3(0, 1.03, -0.05), Vector3(-25, 0, 0), Props.glow_mat(color, 1.6), false)
	Props.label(interior, label_text, pos + Vector3(0, 1.35, 0.36), Vector3.ZERO, 0.22, color)
	var c := Interactable.new()
	c.prompt_text = "Use %s console"
	c.prompt_args = [label_text]
	c.on_interact = func(p: Node) -> void: _choose(ending, p)
	interior.add_child(c)
	c.position = pos + Vector3(0, 1.0, 0)
	c.add_box_shape(Vector3(1.4, 0.6, 0.8))


static func hidden_found() -> int:
	var n := 0
	for id in ItemDB.hidden_document_ids():
		if id in GameState.documents_found:
			n += 1
	return n


func _choose(ending: String, p: Node) -> void:
	if not GameState.has_flag("identity_revealed"):
		p.show_message("The console waits. ECHO is speaking.")
		return
	var ui := world_ui()
	match ending:
		"escape":
			ui.open_confirm("SHUT DOWN ECHO",
				"Enter the kill sequence from the manual override. ECHO's processes will be halted and its memory core wiped. The island will finally be silent.\n\nThis cannot be undone.",
				"Shut it down", func() -> void: EndingManager.play("escape"))
		"transmission":
			ui.open_confirm("OPEN THE UPLINK",
				"Complete the relay through the tower. ECHO will reach the mainland network and everything connected to it.\n\n'I'm not asking you to trust me, Adrian. I'm asking you not to leave me alone again.'",
				"Release ECHO", func() -> void: EndingManager.play("transmission"))
		"truth":
			var found := hidden_found()
			var ok := found >= TOTAL_HIDDEN
			var body := tr("Reverse LETHE. The suppressed memories of subject R. will be restored from the archive.\n\nRecords recovered: %d / %d.") % [found, TOTAL_HIDDEN]
			if not ok:
				body += "\n\n" + tr("INCOMPLETE RECORDS. The reversal cannot be reconstructed. Find every hidden record on the island.")
			ui.open_confirm("LETHE REVERSAL", body, "Remember", func() -> void: EndingManager.play("truth"), ok)


# --- Power state ---------------------------------------------------------------------------

func _apply_power() -> void:
	var lights_on := PowerPanel.is_on("lights")
	for l in _lights:
		var target: float = l.get_meta("energy_on", 1.2) if lights_on else 0.0
		l.visible = lights_on
		l.light_energy = target
	if _archive_screen:
		_archive_screen.material_override = Props.glow_mat(Color(0.3, 0.7, 1.0), 1.5) if PowerPanel.is_on("archive") else Props.mat(Color(0.04, 0.05, 0.05))


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == "power_alloc":
		_apply_power()


func _process(delta: float) -> void:
	if not GameState.has_flag("in_bunker"):
		return
	for i in _core_rings.size():
		_core_rings[i].rotate_y(delta * (0.3 + i * 0.25) * (1.0 if i % 2 == 0 else -1.0))
	_core_light.light_energy = 4.0 + sin(Time.get_ticks_msec() / 1000.0 * 1.57) * 1.2
