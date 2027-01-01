class_name Chapter1Beach
extends Node3D
## Chapter 1 — Arrival. The rocky beach, the disabled boat, the old dock,
## the station supply crate with the radio, and the wreck of evacuation boat KS-02.

const SPAWN := Vector3(1.0, 0.0, 151.0)
const BOAT_POS := Vector3(7.0, 0.0, 160.0)
const CRATE_POS := Vector3(-28.0, 0.0, 150.0)
const WRECK_POS := Vector3(36.0, 0.0, 157.0)
const BOTTLE_POS := Vector3(45.0, 0.0, 147.5)
const SIGN_POS := Vector3(2.5, 0.0, 128.0)
const GATE_Z := 117.0
const CHAPTER_END := Vector3(0.0, 0.0, 106.0)

var terrain: IslandTerrain
var _gate: StaticBody3D


func build(t: IslandTerrain) -> void:
	terrain = t
	_build_boat()
	_build_dock()
	_build_supply_crate()
	_build_wreck()
	_build_beach_details()
	_build_sign()
	_build_gate()
	_build_story_triggers()


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height_at(x, z), z)


func spawn_point() -> Vector3:
	return ground(SPAWN.x, SPAWN.z) + Vector3(0, 0.1, 0)


# --- The player's boat ---------------------------------------------------------

func _build_boat() -> void:
	var boat := Node3D.new()
	boat.name = "Boat"
	add_child(boat)
	var base := ground(BOAT_POS.x, BOAT_POS.z)
	boat.position = Vector3(base.x, maxf(base.y, -0.2) - 0.1, base.z)
	boat.rotation_degrees = Vector3(4.0, -18.0, -7.0)

	var hull_col := Color(0.62, 0.63, 0.6)
	var stripe := Color(0.7, 0.3, 0.1)
	Props.box(boat, Vector3(2.4, 0.9, 5.2), Vector3(0, 0.45, 0.4), hull_col)
	Props.prism(boat, Vector3(2.4, 1.6, 0.9), Vector3(0, 0.45, -3.0), hull_col, Vector3(-90, 0, 0))
	Props.box(boat, Vector3(2.45, 0.12, 5.25), Vector3(0, 0.62, 0.4), stripe, Vector3.ZERO, false)
	Props.box(boat, Vector3(2.1, 0.08, 4.8), Vector3(0, 0.82, 0.5), Color(0.35, 0.3, 0.24), Vector3.ZERO, false)
	var name_label := Props.label(boat, "MSA-7", Vector3(1.23, 0.42, 0.6), Vector3(0, 90, 0), 0.6, Color(0.15, 0.15, 0.15))
	name_label.font_size = 96

	# Wheelhouse with dead console.
	Props.box(boat, Vector3(1.6, 1.3, 0.1), Vector3(0, 1.5, 1.6), hull_col)
	Props.box(boat, Vector3(0.1, 1.3, 1.2), Vector3(-0.78, 1.5, 1.0), hull_col)
	Props.box(boat, Vector3(0.1, 1.3, 1.2), Vector3(0.78, 1.5, 1.0), hull_col)
	Props.box(boat, Vector3(1.7, 0.08, 1.4), Vector3(0, 2.18, 1.0), hull_col)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.08, 0.09)
	glass.roughness = 0.05
	glass.metallic = 0.6
	var window := BoxMesh.new()
	window.size = Vector3(1.4, 0.5, 0.05)
	Props.add_mesh(boat, window, Vector3(0, 1.8, 0.4), Vector3(-15, 0, 0), glass, false)

	var console := Interactable.new()
	console.prompt_text = "Check boat radio"
	console.examine_text = "Salt water flooded the console. The boat radio is dead."
	console.set_flag = "checked_boat_radio"
	console.on_interact = func(_p: Node) -> void:
		AudioManager.play_sfx("drop", -6.0)
		if Inventory.has_item("flashlight"):
			QuestSystem.set_objective("find_help")
	boat.add_child(console)
	console.position = Vector3(0, 1.05, 1.35)
	console.add_box_shape(Vector3(1.2, 0.5, 0.4))
	Props.box(console, Vector3(1.2, 0.5, 0.4), Vector3.ZERO, Color(0.12, 0.13, 0.13), Vector3.ZERO, false)

	# Dying cabin light: the first thing the player notices in the dark.
	var cabin_light := OmniLight3D.new()
	cabin_light.light_color = Color(1.0, 0.75, 0.45)
	cabin_light.light_energy = 1.2
	cabin_light.omni_range = 5.0
	cabin_light.shadow_enabled = true
	boat.add_child(cabin_light)
	cabin_light.position = Vector3(0, 2.0, 1.0)
	LightFlicker.attach(cabin_light, "flicker")

	# Locker with the flashlight.
	if not GameState.has_flag("picked_boat_locker"):
		var locker := Interactable.new()
		locker.prompt_text = "Open storage locker"
		locker.one_shot = true
		locker.set_flag = "picked_boat_locker"
		locker.on_interact = func(p: Node) -> void:
			Inventory.add_item("flashlight")
			Inventory.add_item("battery")
			AudioManager.play_sfx("pickup", -4.0)
			p.show_message("Picked up: Flashlight, Battery\nPress [F] to toggle the flashlight.")
			QuestSystem.set_objective("find_help" if GameState.has_flag("checked_boat_radio") else "search_boat")
			if not GameState.has_flag("checked_boat_radio"):
				p.show_message("Check the boat radio.")
			locker.queue_free()
		boat.add_child(locker)
		locker.position = Vector3(0.75, 1.1, -0.9)
		locker.add_box_shape(Vector3(0.7, 0.55, 0.6))
		Props.box(locker, Vector3(0.7, 0.55, 0.6), Vector3.ZERO, Color(0.3, 0.33, 0.3), Vector3.ZERO, false)
	else:
		Props.box(boat, Vector3(0.7, 0.55, 0.6), Vector3(0.75, 1.1, -0.9), Color(0.3, 0.33, 0.3), Vector3.ZERO, false)

	var orders := Pickup.new()
	orders.item_id = "doc_dispatch"
	orders.pickup_id = "dispatch"
	orders.prompt_text = "Read dispatch orders"
	boat.add_child(orders)
	orders.position = Vector3(-0.6, 0.92, 0.3)
	orders.add_box_shape(Vector3(0.4, 0.15, 0.5))
	Props.box(orders, Vector3(0.3, 0.02, 0.4), Vector3.ZERO, Color(0.85, 0.82, 0.72), Vector3(0, 20, 0), false)

	# Outboard engine with smoke.
	var engine := Interactable.new()
	engine.prompt_text = "Inspect engine"
	engine.examine_text = "It coughed and died two hundred meters out. Something is wound around the propeller — copper cable, freshly cut."
	engine.set_flag = "inspected_engine"
	engine.sound = "engine_fail"
	boat.add_child(engine)
	engine.position = Vector3(0, 0.9, 3.2)
	engine.add_box_shape(Vector3(0.6, 1.2, 0.6))
	Props.box(engine, Vector3(0.5, 0.7, 0.6), Vector3(0, 0.25, 0), Color(0.1, 0.1, 0.11), Vector3.ZERO, false)
	Props.cylinder(engine, 0.08, 1.0, Vector3(0, -0.5, 0.1), Color(0.2, 0.2, 0.2), Vector3.ZERO, false)
	engine.add_child(_smoke())


func _smoke() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 20
	p.lifetime = 4.0
	p.position = Vector3(0, 0.6, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.2, 1, 0)
	pm.spread = 15.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.6
	pm.gravity = Vector3(0.15, 0.25, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	p.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.3, 0.3, 0.3, 0.35)
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad.material = m
	p.draw_pass_1 = quad
	return p


# --- Old supply dock -----------------------------------------------------------

func _build_dock() -> void:
	var dock := Node3D.new()
	dock.name = "OldDock"
	add_child(dock)
	var start := ground(-14.0, 146.0)
	var end := Vector3(-14.0, 0.9, 184.0)
	var mid := (start + end) * 0.5
	var length := start.distance_to(end)
	var pitch := rad_to_deg(atan2(end.y - start.y, end.z - start.z))
	var wood := Color(0.27, 0.22, 0.17)
	Props.box(dock, Vector3(2.4, 0.15, length), mid + Vector3(0, 0.05, 0), wood, Vector3(-pitch, 0, 0)).set_meta("surface", "wood")
	var z := start.z + 3.0
	while z < end.z:
		var y := lerpf(start.y, end.y, (z - start.z) / (end.z - start.z))
		for side: float in [-1.15, 1.15]:
			Props.cylinder(dock, 0.12, 4.0, Vector3(-14.0 + side, y - 1.9, z), Color(0.18, 0.15, 0.12), Vector3.ZERO, false, 6)
		z += 4.0
	# A plank is missing near the end; the beacon still blinks.
	var beacon_post := Vector3(-13.0, end.y + 0.9, end.z - 0.5)
	Props.cylinder(dock, 0.06, 1.8, beacon_post - Vector3(0, 0.6, 0), Color(0.2, 0.2, 0.2), Vector3.ZERO, false)
	var bulb := SphereMesh.new()
	bulb.radius = 0.12
	bulb.height = 0.24
	Props.add_mesh(dock, bulb, beacon_post + Vector3(0, 0.35, 0), Vector3.ZERO, Props.glow_mat(Color(1, 0.1, 0.05), 3.0), false)
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.12, 0.06)
	beacon.light_energy = 3.0
	beacon.omni_range = 9.0
	dock.add_child(beacon)
	beacon.position = beacon_post + Vector3(0, 0.35, 0)
	LightFlicker.attach(beacon, "blink", 2.5)
	Props.label(dock, "KESTREL STATION\nSUPPLY DOCK 2", start + Vector3(1.4, 1.4, 1.0), Vector3(0, 180, 0), 0.4)
	Props.cylinder(dock, 0.05, 1.6, start + Vector3(1.4, 0.8, 1.05), Color(0.2, 0.18, 0.15), Vector3.ZERO, false)

	# Mooring with a cut rope and a supply crate at the end.
	var rope := Interactable.new()
	rope.prompt_text = "Examine mooring"
	rope.examine_text = "A mooring rope, cut clean. Whoever left last did not want anyone to follow."
	dock.add_child(rope)
	rope.position = end + Vector3(-0.9, 0.3, -3.0)
	rope.add_box_shape(Vector3(0.4, 0.5, 0.4))
	Props.cylinder(rope, 0.12, 0.5, Vector3.ZERO, Color(0.15, 0.13, 0.11), Vector3.ZERO, false, 6)

	Props.box(dock, Vector3(0.9, 0.6, 0.7), end + Vector3(0.4, 0.4, -2.0), Color(0.3, 0.26, 0.18))
	var bat := Pickup.new()
	bat.item_id = "battery"
	bat.pickup_id = "dock_battery"
	dock.add_child(bat)
	bat.position = end + Vector3(0.4, 0.78, -2.0)
	bat.add_box_shape(Vector3(0.3, 0.2, 0.3))
	Props.box(bat, Vector3(0.08, 0.12, 0.08), Vector3.ZERO, Color(0.8, 0.6, 0.1), Vector3.ZERO, false)


# --- Station supply crate with the radio ----------------------------------------

func _build_supply_crate() -> void:
	var g := ground(CRATE_POS.x, CRATE_POS.z)
	var crate_root := Node3D.new()
	crate_root.name = "SupplyCrate"
	add_child(crate_root)
	crate_root.position = g
	crate_root.rotation_degrees = Vector3(6, 25, -4)
	var green := Color(0.16, 0.22, 0.16)
	Props.box(crate_root, Vector3(1.1, 0.7, 0.75), Vector3(0, 0.3, 0), green)
	Props.box(crate_root, Vector3(1.15, 0.08, 0.8), Vector3(0.9, 0.05, 0.6), green, Vector3(0, 40, 12))
	Props.label(crate_root, "KS-TECH  //  #07", Vector3(0, 0.35, 0.38), Vector3.ZERO, 0.3, Color(0.75, 0.75, 0.6))

	# Rocks wedge the crate in.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 14:
		# West half only, so the crate and its LED stay visible from the beach.
		var a := rng.randf_range(PI * 0.55, PI * 1.45)
		var r := rng.randf_range(3.0, 8.0)
		var x := CRATE_POS.x + cos(a) * r
		var z := CRATE_POS.z + sin(a) * r
		Props.rock(self, ground(x, z) - Vector3(0, 0.4, 0), rng.randf_range(0.8, 2.4), i, rng.randf() * 360.0)

	if GameState.has_flag("picked_supply_crate"):
		return
	var radio := Interactable.new()
	radio.prompt_text = "Take portable radio"
	radio.one_shot = true
	radio.set_flag = "picked_supply_crate"
	radio.on_interact = func(p: Node) -> void:
		Inventory.add_item("radio")
		Inventory.add_item("note_receiver_tag")
		AudioManager.play_sfx("pickup", -4.0)
		p.show_message("Picked up: Portable Radio\nPress [R] to open the radio.")
		get_tree().call_group("document_reader", "open_item", "note_receiver_tag")
		QuestSystem.set_objective("tune_radio")
		SaveManager.autosave("radio_found")
		radio.queue_free()
	crate_root.add_child(radio)
	radio.position = Vector3(0, 0.75, 0)
	radio.add_box_shape(Vector3(0.6, 0.4, 0.5))
	Props.box(radio, Vector3(0.32, 0.2, 0.12), Vector3.ZERO, Color(0.1, 0.11, 0.1), Vector3.ZERO, false)
	Props.cylinder(radio, 0.008, 0.45, Vector3(0.12, 0.3, 0), Color(0.5, 0.5, 0.5), Vector3(0, 0, -15), false, 4)
	var led_mesh := SphereMesh.new()
	led_mesh.radius = 0.015
	led_mesh.height = 0.03
	Props.add_mesh(radio, led_mesh, Vector3(-0.1, 0.06, 0.065), Vector3.ZERO, Props.glow_mat(Color(0.3, 1, 0.5), 6.0), false)
	var led := OmniLight3D.new()
	led.light_color = Color(0.3, 1.0, 0.5)
	led.light_energy = 1.5
	led.omni_range = 3.5
	radio.add_child(led)
	led.position = Vector3(-0.1, 0.1, 0.1)
	LightFlicker.attach(led, "blink", 1.6)


# --- Wreck of evacuation boat KS-02 ----------------------------------------------

func _build_wreck() -> void:
	var wreck := Node3D.new()
	wreck.name = "WreckKS02"
	add_child(wreck)
	wreck.position = ground(WRECK_POS.x, WRECK_POS.z) - Vector3(0, 0.4, 0)
	wreck.rotation_degrees = Vector3(-8, 70, 28)
	var rust := Color(0.33, 0.18, 0.1)
	Props.box(wreck, Vector3(2.8, 1.2, 6.5), Vector3(0, 0.6, 0), rust)
	Props.prism(wreck, Vector3(2.8, 1.8, 1.2), Vector3(0, 0.6, -4.15), rust, Vector3(-90, 0, 0))
	Props.box(wreck, Vector3(1.8, 1.5, 1.6), Vector3(0, 1.9, 1.2), Color(0.28, 0.17, 0.11))
	Props.label(wreck, "KS-02", Vector3(1.42, 0.8, 0.0), Vector3(0, 90, 0), 0.7, Color(0.75, 0.7, 0.6))

	for i in 12:
		var a := TAU * i / 12.0
		var r := 5.0 + (i % 3) * 2.5
		var x := WRECK_POS.x + cos(a) * r
		var z := WRECK_POS.z + sin(a) * r * 0.7
		Props.rock(self, ground(x, z) - Vector3(0, 0.5, 0), 1.0 + (i % 4) * 0.5, i + 3, i * 47.0)

	var log_pos := ground(WRECK_POS.x - 3.0, WRECK_POS.z - 2.5)
	var logbook := Pickup.new()
	logbook.item_id = "doc_wreck_log"
	logbook.pickup_id = "wreck_log"
	logbook.prompt_text = "Read logbook"
	add_child(logbook)
	logbook.position = log_pos + Vector3(0, 0.15, 0)
	logbook.add_box_shape(Vector3(0.5, 0.3, 0.5))
	Props.box(logbook, Vector3(0.22, 0.05, 0.3), Vector3.ZERO, Color(0.2, 0.16, 0.12), Vector3(0, 30, 0), false)

	var jacket := Interactable.new()
	jacket.prompt_text = "Examine life jacket"
	jacket.examine_text = "A life jacket, name tag faded: 'OKAFOR'. The straps were never buckled."
	jacket.set_flag = "examined_jacket"
	add_child(jacket)
	jacket.position = ground(WRECK_POS.x + 2.5, WRECK_POS.z - 3.5) + Vector3(0, 0.1, 0)
	jacket.add_box_shape(Vector3(0.7, 0.3, 0.6))
	Props.box(jacket, Vector3(0.6, 0.12, 0.5), Vector3.ZERO, Color(0.6, 0.25, 0.05), Vector3(0, -20, 5), false)

	var bottle := Pickup.new()
	bottle.item_id = "note_bottle"
	bottle.pickup_id = "bottle"
	bottle.prompt_text = "Take bottle"
	add_child(bottle)
	bottle.position = ground(BOTTLE_POS.x, BOTTLE_POS.z) + Vector3(0, 0.1, 0)
	bottle.add_box_shape(Vector3(0.4, 0.3, 0.4))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.15, 0.4, 0.2, 0.7)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	var bm := CylinderMesh.new()
	bm.top_radius = 0.03
	bm.bottom_radius = 0.06
	bm.height = 0.28
	bm.radial_segments = 8
	Props.add_mesh(bottle, bm, Vector3.ZERO, Vector3(80, 0, 20), glass, false)
	Props.rock(self, ground(BOTTLE_POS.x + 1.2, BOTTLE_POS.z - 0.6) - Vector3(0, 0.3, 0), 1.6, 2, 15.0)


# --- Other beach details ---------------------------------------------------------

func _build_beach_details() -> void:
	var crate := ground(-6.0, 141.0)
	Props.box(self, Vector3(0.9, 0.6, 0.7), crate + Vector3(0, 0.25, 0), Color(0.3, 0.26, 0.18), Vector3(0, 15, 3))
	var bat := Pickup.new()
	bat.item_id = "battery"
	bat.pickup_id = "beach_battery"
	add_child(bat)
	bat.position = crate + Vector3(0, 0.62, 0)
	bat.add_box_shape(Vector3(0.3, 0.2, 0.3))
	Props.box(bat, Vector3(0.08, 0.12, 0.08), Vector3.ZERO, Color(0.8, 0.6, 0.1), Vector3.ZERO, false)

	# Driftwood and debris lines along the shore.
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 10:
		var x := rng.randf_range(-45.0, 30.0)
		var z := rng.randf_range(140.0, 158.0)
		if Vector2(x - BOAT_POS.x, z - BOAT_POS.z).length() < 5.0:
			continue
		var g := ground(x, z)
		Props.cylinder(self, rng.randf_range(0.1, 0.2), rng.randf_range(1.5, 3.5), g + Vector3(0, 0.1, 0),
			Color(0.35, 0.31, 0.27), Vector3(90, rng.randf() * 180.0, 0), true, 6)
	for i in 8:
		var x := rng.randf_range(-50.0, 50.0)
		var z := rng.randf_range(128.0, 160.0)
		if absf(x) < 6.0:
			continue
		Props.rock(self, ground(x, z) - Vector3(0, 0.3, 0), rng.randf_range(0.5, 1.4), i, rng.randf() * 360.0)

	# A weathered memorial cairn halfway up the beach.
	var cairn := Interactable.new()
	cairn.prompt_text = "Examine stone cairn"
	cairn.examine_text = "A stone cairn. Twelve flat stones, each scratched with a name. The last one is blank."
	cairn.set_flag = "examined_cairn"
	# Okafor's 96.2 relay reveals her access card is hidden behind the blank stone.
	cairn.on_interact = func(p: Node) -> void:
		if GameState.has_flag("heard_relay") and not Inventory.has_item("card_bunker") and not GameState.has_flag("in_bunker"):
			Inventory.add_item("card_bunker")
			AudioManager.play_sfx("pickup", -4.0)
			p.show_message("Behind the blank stone: a plastic access card. 'M. OKAFOR — LEVEL 1'.")
			QuestSystem.set_objective("enter_bunker")
	add_child(cairn)
	cairn.position = ground(-18.0, 134.0)
	cairn.add_box_shape(Vector3(1.0, 1.2, 1.0), Vector3(0, 0.6, 0))
	for i in 5:
		Props.cylinder(cairn, 0.45 - i * 0.07, 0.22, Vector3(0, 0.11 + i * 0.22, 0), Color(0.35, 0.35, 0.34), Vector3(0, i * 30, 0), false, 7)


func _build_sign() -> void:
	var g := ground(SIGN_POS.x, SIGN_POS.z)
	var sign_body := Interactable.new()
	sign_body.prompt_text = "Read sign"
	sign_body.examine_text = "Under the sign, scratched into the wood: 'IT HEARS YOU'."
	sign_body.set_flag = "read_sign"
	add_child(sign_body)
	sign_body.position = g
	sign_body.rotation_degrees = Vector3(0, 170, -4)
	sign_body.add_box_shape(Vector3(2.0, 1.2, 0.3), Vector3(0, 1.6, 0))
	Props.cylinder(sign_body, 0.07, 2.2, Vector3(-0.9, 1.1, 0), Color(0.22, 0.2, 0.18), Vector3.ZERO, false, 6)
	Props.cylinder(sign_body, 0.07, 2.2, Vector3(0.9, 1.1, 0), Color(0.22, 0.2, 0.18), Vector3.ZERO, false, 6)
	Props.box(sign_body, Vector3(2.0, 1.1, 0.06), Vector3(0, 1.65, 0), Color(0.55, 0.5, 0.4), Vector3.ZERO, false)
	Props.label(sign_body, "KESTREL RESEARCH STATION\nRESTRICTED AREA\nAuthorized personnel only", Vector3(0, 1.7, -0.04), Vector3(0, 180, 0), 0.16, Color(0.15, 0.1, 0.08))


# --- Gate, triggers and story beats --------------------------------------------

func _build_gate() -> void:
	if GameState.has_flag("ai_instructed"):
		return
	_gate = StaticBody3D.new()
	_gate.name = "FogGate"
	_gate.collision_layer = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(260.0, 12.0, 1.0)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_gate.add_child(cs)
	add_child(_gate)
	_gate.position = Vector3(0, 5.0, GATE_Z)
	var warn := TriggerZone.create_sphere(self, ground(0.0, GATE_Z + 3.0), 4.0)
	warn.once = false
	warn.on_enter = func(p: Node) -> void:
		if not GameState.has_flag("ai_instructed"):
			p.show_message("The fog beyond the trees is total. You need light and a way to call for help first.")
	GameState.flag_changed.connect(_on_flag_changed)


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == "ai_instructed" and is_instance_valid(_gate):
		_gate.queue_free()
		SaveManager.autosave.call_deferred("ai_instructed")
		# Distant footsteps in the forest, once, right after the voice falls quiet.
		get_tree().create_timer(6.0).timeout.connect(func() -> void:
			AudioManager.play_at("thud", ground(-6.0, 100.0), 6.0))


func _build_story_triggers() -> void:
	var wreck_zone := TriggerZone.create_sphere(self, ground(WRECK_POS.x, WRECK_POS.z), 9.0)
	wreck_zone.set_flag = "visited_wreck"
	wreck_zone.on_enter = func(_p: Node) -> void:
		AudioManager.silence(6.0)

	var end_zone := TriggerZone.create_sphere(self, ground(CHAPTER_END.x, CHAPTER_END.z), 7.0)
	end_zone.set_flag = "chapter1_complete"
	end_zone.checkpoint_id = "chapter2_start"
	end_zone.condition = func() -> bool: return GameState.has_flag("ai_instructed")
	end_zone.on_enter = func(_p: Node) -> void:
		GameState.set_chapter(2)
		QuestSystem.set_objective("find_cabin")
		get_tree().call_group("hud", "show_chapter_complete", 1)
