class_name Chapter2Forest
extends Node3D
## Chapter 2 — The Forest. Abandoned equipment, the survey camp (key, fuse, log),
## the technician cabin (calendar, manual, fuse, hidden photo) and the weather mast (fuse).

const CAMP := Vector3(-70.0, 0.0, 30.0)
const CABIN := Vector3(-95.0, 0.0, -20.0)
const MAST := Vector3(-58.0, 0.0, -52.0)
const EQUIPMENT := Vector3(9.0, 0.0, 42.0)
const WOOD := Color(0.3, 0.23, 0.16)
const WOOD_DARK := Color(0.2, 0.15, 0.11)

var terrain: IslandTerrain
var cabin_root: Node3D


func build(t: IslandTerrain) -> void:
	terrain = t
	_build_equipment()
	_build_camp()
	_build_cabin()
	_build_mast()


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height_at(x, z), z)


## Highest terrain point under a w × d footprint, so floors never sink into a slope.
func max_height(cx: float, cz: float, w: float, d: float) -> float:
	var m := -INF
	for ix in 5:
		for iz in 5:
			m = maxf(m, terrain.height_at(cx - w * 0.5 + w * ix / 4.0, cz - d * 0.5 + d * iz / 4.0))
	return m


## Small helper: Pickup with a simple box visual.
func pickup(parent: Node3D, item: String, id: String, pos: Vector3, size: Vector3, color: Color, prompt: String = "") -> Pickup:
	var p := Pickup.new()
	p.item_id = item
	p.pickup_id = id
	if prompt != "":
		p.prompt_text = prompt
	parent.add_child(p)
	p.position = pos
	p.add_box_shape(size + Vector3(0.2, 0.15, 0.2))
	Props.box(p, size, Vector3.ZERO, color, Vector3(0, randf() * 40.0, 0), false)
	return p


func examine(parent: Node3D, prompt: String, text: String, pos: Vector3, size: Vector3, flag: String = "") -> Interactable:
	var it := Interactable.new()
	it.prompt_text = prompt
	it.examine_text = text
	it.set_flag = flag
	parent.add_child(it)
	it.position = pos
	it.add_box_shape(size)
	return it


# --- Abandoned equipment on the main trail ---------------------------------------

func _build_equipment() -> void:
	var root := Node3D.new()
	root.name = "Equipment"
	add_child(root)
	var g := ground(EQUIPMENT.x, EQUIPMENT.z)
	root.position = g
	# Overturned quad bike.
	Props.box(root, Vector3(1.2, 0.5, 2.0), Vector3(0, 0.5, 0), Color(0.35, 0.12, 0.08), Vector3(0, 30, 160))
	for off: Vector3 in [Vector3(0.7, 0.9, 0.7), Vector3(-0.7, 0.9, 0.7), Vector3(0.7, 0.9, -0.7), Vector3(-0.7, 0.9, -0.7)]:
		Props.cylinder(root, 0.35, 0.3, off.rotated(Vector3.UP, deg_to_rad(30)), Color(0.08, 0.08, 0.08), Vector3(0, 30, 90), false, 8)
	# Cable drum and a spilled crate.
	Props.cylinder(root, 0.8, 1.0, Vector3(3.0, 0.8, -1.0), WOOD_DARK, Vector3(90, 0, 20), true, 10)
	Props.box(root, Vector3(0.8, 0.5, 0.6), Vector3(-2.5, 0.25, 1.0), WOOD, Vector3(0, -20, 0))
	pickup(root, "battery", "equipment_battery", Vector3(-2.5, 0.6, 1.0), Vector3(0.08, 0.12, 0.08), Color(0.8, 0.6, 0.1))
	examine(root, "Examine quad bike", "Keys still in the ignition. The fuel cap is open, the tank bone dry. Claw marks? No — cable burns.", Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 2.2))


# --- Survey camp -------------------------------------------------------------------

func _build_camp() -> void:
	var root := Node3D.new()
	root.name = "SurveyCamp"
	add_child(root)
	root.position = ground(CAMP.x, CAMP.z)
	# Collapsed tent.
	Props.prism(root, Vector3(2.6, 1.0, 2.2), Vector3(-2.5, 0.4, -1.0), Color(0.25, 0.3, 0.2), Vector3(0, 20, 12))
	# Survey tripod.
	for i in 3:
		var a := TAU * i / 3.0
		Props.cylinder(root, 0.03, 1.6, Vector3(2.5 + cos(a) * 0.3, 0.75, 1.5 + sin(a) * 0.3), Color(0.5, 0.45, 0.2), Vector3(cos(a) * 12.0, 0, -sin(a) * 12.0), false, 4)
	Props.box(root, Vector3(0.25, 0.2, 0.35), Vector3(2.5, 1.6, 1.5), Color(0.75, 0.6, 0.1), Vector3.ZERO, false)
	# Fire ring.
	for i in 8:
		var a := TAU * i / 8.0
		Props.rock(root, Vector3(cos(a) * 0.8, 0.0, 2.8 + sin(a) * 0.8), 0.22, i, a * 50.0)
	# Folding table with the kit.
	Props.box(root, Vector3(1.4, 0.06, 0.8), Vector3(0, 0.75, 0), Color(0.45, 0.45, 0.42))
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.32, 0.32]:
			Props.cylinder(root, 0.02, 0.75, Vector3(x, 0.37, z), Color(0.3, 0.3, 0.3), Vector3.ZERO, false, 4)
	pickup(root, "doc_survey_log", "survey_log", Vector3(-0.35, 0.82, 0.05), Vector3(0.22, 0.04, 0.3), Color(0.25, 0.2, 0.15), "Read survey log")
	pickup(root, "key_cabin", "cabin_key", Vector3(0.2, 0.8, -0.15), Vector3(0.12, 0.02, 0.05), Color(0.6, 0.5, 0.3), "Take key ring")
	pickup(root, "fuse", "camp_fuse", Vector3(0.45, 0.82, 0.15), Vector3(0.06, 0.06, 0.16), Color(0.85, 0.82, 0.75), "Take fuse")
	# Lantern still burning on its last oil.
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.6, 0.3)
	lantern.light_energy = 1.4
	lantern.omni_range = 7.0
	root.add_child(lantern)
	lantern.position = Vector3(-0.55, 1.0, -0.2)
	LightFlicker.attach(lantern, "flicker")
	Props.add_mesh(root, SphereMesh.new(), Vector3(-0.55, 0.9, -0.2), Vector3.ZERO, Props.glow_mat(Color(1.0, 0.6, 0.3), 2.0), false).scale = Vector3.ONE * 0.12


# --- Technician cabin ----------------------------------------------------------------

func _build_cabin() -> void:
	cabin_root = Node3D.new()
	cabin_root.name = "Cabin"
	add_child(cabin_root)
	var w := 6.0
	var d := 5.0
	var h := 2.8
	var floor_y := max_height(CABIN.x, CABIN.z, w, d) + 0.08
	cabin_root.position = Vector3(CABIN.x, floor_y, CABIN.z)
	# Floor slab sits on a stone foundation that reaches into the slope.
	Props.box(cabin_root, Vector3(w + 0.4, 1.6, d + 0.4), Vector3(0, -0.8, 0), Color(0.28, 0.28, 0.27))
	Props.box(cabin_root, Vector3(w, 0.1, d), Vector3(0, 0.05, 0), WOOD_DARK).set_meta("surface", "wood")
	# Walls (door gap in the south wall, facing +z), with a window gap on the east.
	Props.box(cabin_root, Vector3(w, h, 0.2), Vector3(0, h * 0.5, -d * 0.5), WOOD)
	Props.box(cabin_root, Vector3(0.2, h, d), Vector3(-w * 0.5, h * 0.5, 0), WOOD)
	Props.box(cabin_root, Vector3(0.2, h, d * 0.35), Vector3(w * 0.5, h * 0.5, -d * 0.325), WOOD)
	Props.box(cabin_root, Vector3(0.2, h, d * 0.35), Vector3(w * 0.5, h * 0.5, d * 0.325), WOOD)
	Props.box(cabin_root, Vector3(0.2, 0.9, d * 0.3), Vector3(w * 0.5, 0.45, 0), WOOD)
	Props.box(cabin_root, Vector3(0.2, 0.6, d * 0.3), Vector3(w * 0.5, h - 0.3, 0), WOOD)
	var door_w := 1.2
	var side := (w - door_w) * 0.5
	Props.box(cabin_root, Vector3(side, h, 0.2), Vector3(-(door_w + side) * 0.5, h * 0.5, d * 0.5), WOOD)
	Props.box(cabin_root, Vector3(side, h, 0.2), Vector3((door_w + side) * 0.5, h * 0.5, d * 0.5), WOOD)
	Props.box(cabin_root, Vector3(door_w, 0.6, 0.2), Vector3(0, h - 0.3, d * 0.5), WOOD)
	Props.prism(cabin_root, Vector3(w + 0.8, 1.4, d + 0.8), Vector3(0, h + 0.7, 0), Color(0.18, 0.16, 0.15))
	# Ramp from the door down to the trail (the controller cannot climb steps).
	var door_out := cabin_root.global_position + Vector3(0, 0.0, d * 0.5)
	Props.ramp(self, door_out, ground(CABIN.x, CABIN.z + d * 0.5 + 3.0), 1.6, WOOD_DARK)

	_build_cabin_door(Vector3(0, 0, d * 0.5), door_w, h)
	_build_cabin_interior(w, d, h)

	var entered := TriggerZone.create_sphere(cabin_root, cabin_root.global_position + Vector3(0, 1.0, -0.5), 1.8)
	entered.set_flag = "entered_cabin"
	entered.on_enter = func(_p: Node) -> void:
		if GameState.chapter < 3:
			GameState.set_chapter(3)
		QuestSystem.set_objective("find_fuses")


func _build_cabin_door(pos: Vector3, door_w: float, h: float) -> void:
	var hinge := Node3D.new()
	cabin_root.add_child(hinge)
	hinge.position = pos + Vector3(-door_w * 0.5, 0, 0)
	var door := Interactable.new()
	door.prompt_text = "Open door"
	door.required_item = "key_cabin"
	door.missing_text = "Locked. A note is pinned to the door."
	door.collision_layer = 1 | 2
	hinge.add_child(door)
	door.position = Vector3(door_w * 0.5, h * 0.42, 0)
	door.add_box_shape(Vector3(door_w, h * 0.84, 0.1))
	Props.box(door, Vector3(door_w, h * 0.84, 0.08), Vector3.ZERO, Color(0.35, 0.27, 0.18), Vector3.ZERO, false)
	var open_door := func() -> void:
		hinge.rotation_degrees.y = -100.0
		door.enabled = false
		door.collision_layer = 0
	if GameState.has_flag("cabin_unlocked"):
		open_door.call()
	else:
		door.on_interact = func(p: Node) -> void:
			GameState.set_flag("cabin_unlocked")
			AudioManager.play_sfx("door", -12.0)
			p.show_message("The key turns with a grinding click.")
			var tw := hinge.create_tween()
			tw.tween_property(hinge, "rotation_degrees:y", -100.0, 1.2).set_trans(Tween.TRANS_SINE)
			door.enabled = false
			door.collision_layer = 0
		# Without the key, reading the note sets the next objective.
		var note := pickup(cabin_root, "note_cabin_door", "cabin_door_note", pos + Vector3(0.25, 1.5, 0.12), Vector3(0.15, 0.2, 0.01), Color(0.85, 0.82, 0.7), "Read note")
		note.interacted.connect(func(_p: Node) -> void:
			if not Inventory.has_item("key_cabin"):
				QuestSystem.set_objective("find_key"))


func _build_cabin_interior(w: float, d: float, h: float) -> void:
	var r := cabin_root
	# Bed with a hidden photograph.
	Props.box(r, Vector3(0.9, 0.4, 2.0), Vector3(-w * 0.5 + 0.6, 0.3, -d * 0.5 + 1.15), WOOD_DARK)
	Props.box(r, Vector3(0.85, 0.15, 1.9), Vector3(-w * 0.5 + 0.6, 0.57, -d * 0.5 + 1.15), Color(0.4, 0.38, 0.33), Vector3.ZERO, false)
	if not GameState.has_flag("picked_photo"):
		var bed := Interactable.new()
		bed.prompt_text = "Lift the mattress"
		bed.one_shot = true
		bed.on_interact = func(p: Node) -> void:
			Inventory.add_item("photo_team")
			GameState.set_flag("picked_photo")
			AudioManager.play_sfx("paper")
			p.show_message("Something was hidden under the mattress.")
			get_tree().call_group("document_reader", "open_item", "photo_team")
			bed.queue_free()
		r.add_child(bed)
		bed.position = Vector3(-w * 0.5 + 0.6, 0.6, -d * 0.5 + 1.15)
		bed.add_box_shape(Vector3(0.9, 0.3, 1.9))
	# Workbench with the generator card.
	Props.box(r, Vector3(2.0, 0.08, 0.7), Vector3(1.2, 0.9, -d * 0.5 + 0.45), WOOD)
	Props.box(r, Vector3(1.9, 0.85, 0.6), Vector3(1.2, 0.43, -d * 0.5 + 0.45), WOOD_DARK)
	pickup(r, "doc_generator_manual", "gen_manual", Vector3(0.7, 0.97, -d * 0.5 + 0.45), Vector3(0.25, 0.01, 0.35), Color(0.8, 0.8, 0.7), "Read start-up card")
	# Drawer with the second fuse.
	if not GameState.has_flag("picked_drawer_fuse"):
		var drawer := Interactable.new()
		drawer.prompt_text = "Search drawer"
		drawer.one_shot = true
		drawer.on_interact = func(p: Node) -> void:
			Inventory.add_item("fuse")
			GameState.set_flag("picked_drawer_fuse")
			AudioManager.play_sfx("pickup", -4.0)
			p.show_message("Picked up: Fuse")
		r.add_child(drawer)
		drawer.position = Vector3(1.8, 0.6, -d * 0.5 + 0.78)
		drawer.add_box_shape(Vector3(0.6, 0.3, 0.15))
	# Old receiver on a shelf, dial taped at 91.7.
	Props.box(r, Vector3(1.2, 0.05, 0.35), Vector3(-1.0, 1.6, -d * 0.5 + 0.25), WOOD)
	Props.box(r, Vector3(0.4, 0.25, 0.2), Vector3(-1.0, 1.76, -d * 0.5 + 0.25), Color(0.12, 0.12, 0.12), Vector3.ZERO, false)
	examine(r, "Examine old receiver", "A station receiver. Its dial is taped at 91.7 MHz. A label: 'ARCHIVE LOOP — needs power.'", Vector3(-1.0, 1.76, -d * 0.5 + 0.3), Vector3(0.5, 0.35, 0.3), "examined_receiver")
	# Calendar on the east wall.
	pickup(r, "note_calendar", "calendar", Vector3(w * 0.5 - 0.13, 1.6, -1.6), Vector3(0.02, 0.5, 0.4), Color(0.85, 0.83, 0.75), "Read calendar")
	# Ceiling lamp, powered by the generator.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.82, 0.6)
	lamp.light_energy = 0.0
	lamp.omni_range = 7.0
	lamp.shadow_enabled = true
	lamp.add_to_group("powered_light")
	lamp.set_meta("energy_on", 1.6)
	r.add_child(lamp)
	lamp.position = Vector3(0, h - 0.4, 0)
	Props.add_mesh(r, SphereMesh.new(), Vector3(0, h - 0.3, 0), Vector3.ZERO, Props.mat(Color(0.9, 0.85, 0.7)), false).scale = Vector3.ONE * 0.15


# --- Weather mast ----------------------------------------------------------------------

func _build_mast() -> void:
	var root := Node3D.new()
	root.name = "WeatherMast"
	add_child(root)
	root.position = ground(MAST.x, MAST.z)
	Props.cylinder(root, 0.08, 9.0, Vector3(0, 4.5, 0), Color(0.5, 0.5, 0.5), Vector3.ZERO, true, 6)
	Props.box(root, Vector3(1.2, 0.05, 0.05), Vector3(0, 8.6, 0), Color(0.5, 0.5, 0.5), Vector3(0, 30, 0), false)
	for i in 3:
		var a := TAU * i / 3.0
		Props.cylinder(root, 0.01, 5.0, Vector3(cos(a) * 1.6, 2.3, sin(a) * 1.6), Color(0.4, 0.4, 0.4), Vector3(sin(a) * 18.0, 0, -cos(a) * 18.0), false, 4)
	Props.box(root, Vector3(1.4, 0.06, 0.9), Vector3(1.2, 1.0, 0), Color(0.1, 0.12, 0.18), Vector3(0, 0, 35))
	Props.box(root, Vector3(0.5, 0.6, 0.3), Vector3(0, 0.8, 0.25), Color(0.35, 0.37, 0.33))
	if not GameState.has_flag("picked_mast_fuse"):
		var box := Interactable.new()
		box.prompt_text = "Open mast box"
		box.one_shot = true
		box.on_interact = func(p: Node) -> void:
			Inventory.add_item("fuse")
			GameState.set_flag("picked_mast_fuse")
			AudioManager.play_sfx("pickup", -4.0)
			p.show_message("Picked up: Fuse\nScratched inside the lid: 'J.L. — it can't see in here.'")
		root.add_child(box)
		box.position = Vector3(0, 0.8, 0.35)
		box.add_box_shape(Vector3(0.6, 0.7, 0.3))
