class_name Chapter3Power
extends Node3D
## Chapter 3 — Power Restoration and Chapter 4's tower.
## Generator puzzle: seat three fuses, then close breakers GREEN → RED → BLUE.
## Power lights the cabin and the pole lamps leading to the radio tower; the tower
## uplink console (with the frequency and door-code clues) starts Chapter 4.

const SHED := Vector3(-87.0, 0.0, -27.0)
const TOWER := Vector3(55.0, 0.0, -85.0)
const HUT := Vector3(48.0, 0.0, -78.0)
const BREAKER_ORDER: Array[String] = ["green", "red", "blue"]
const BREAKER_COLORS := {
	"red": Color(0.75, 0.12, 0.1),
	"green": Color(0.15, 0.6, 0.2),
	"blue": Color(0.12, 0.25, 0.75),
}

var terrain: IslandTerrain
var _fuse_panel: Interactable
var _socket_meshes: Array[MeshInstance3D] = []
var _levers: Dictionary = {}
var _sequence: Array[String] = []
var _generator_sound: AudioStreamPlayer3D
var _tower_light: OmniLight3D
var _tower_bulb: MeshInstance3D
var _generator_root: Node3D


func build(t: IslandTerrain) -> void:
	terrain = t
	_build_shed()
	_build_poles()
	_build_tower()
	_build_hut()
	GameState.flag_changed.connect(_on_flag_changed)
	_apply_power.call_deferred()


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, terrain.height_at(x, z), z)


func fuses_inserted() -> int:
	return int(GameState.get_flag("fuses_inserted", 0))


# --- Generator shed ------------------------------------------------------------------

func _build_shed() -> void:
	_generator_root = Node3D.new()
	_generator_root.name = "GeneratorShed"
	add_child(_generator_root)
	var r := _generator_root
	r.position = ground(SHED.x, SHED.z)
	r.rotation_degrees.y = 90.0
	# Open-front lean-to.
	Props.box(r, Vector3(3.2, 0.1, 2.4), Vector3(0, 0.05, 0), Color(0.3, 0.3, 0.29)).set_meta("surface", "wood")
	Props.box(r, Vector3(3.2, 2.4, 0.15), Vector3(0, 1.2, -1.2), Color(0.28, 0.22, 0.16))
	Props.box(r, Vector3(0.15, 2.4, 2.4), Vector3(-1.6, 1.2, 0), Color(0.28, 0.22, 0.16))
	Props.box(r, Vector3(0.15, 2.4, 2.4), Vector3(1.6, 1.2, 0), Color(0.28, 0.22, 0.16))
	Props.box(r, Vector3(3.5, 0.1, 2.8), Vector3(0, 2.45, 0.1), Color(0.2, 0.2, 0.22), Vector3(-8, 0, 0))
	# Generator.
	Props.box(r, Vector3(1.4, 0.9, 0.8), Vector3(-0.6, 0.55, -0.4), Color(0.55, 0.45, 0.12))
	Props.cylinder(r, 0.3, 0.9, Vector3(-0.6, 0.55, -0.4), Color(0.2, 0.2, 0.2), Vector3(0, 0, 90), false, 10)
	Props.cylinder(r, 0.05, 1.8, Vector3(-1.1, 1.6, -0.8), Color(0.15, 0.15, 0.15), Vector3.ZERO, false, 6)
	_generator_sound = AudioManager.attach_loop(r, "generator", -4.0)
	_generator_sound.position = Vector3(-0.6, 0.6, -0.4)
	_generator_sound.autoplay = false
	# Fuse panel on the back wall: three colored sockets.
	Props.box(r, Vector3(0.9, 0.7, 0.08), Vector3(0.8, 1.5, -1.1), Color(0.35, 0.37, 0.36), Vector3.ZERO, false)
	var colors: Array[Color] = [BREAKER_COLORS["red"], BREAKER_COLORS["green"], BREAKER_COLORS["blue"]]
	for i in 3:
		var frame := BoxMesh.new()
		frame.size = Vector3(0.16, 0.36, 0.04)
		Props.add_mesh(r, frame, Vector3(0.55 + i * 0.25, 1.5, -1.05), Vector3.ZERO, Props.mat(colors[i]), false)
		var socket := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.07, 0.24, 0.07)
		socket.mesh = sm
		socket.material_override = Props.mat(Color(0.85, 0.82, 0.75))
		r.add_child(socket)
		socket.position = Vector3(0.55 + i * 0.25, 1.5, -1.0)
		socket.visible = i < fuses_inserted()
		_socket_meshes.append(socket)
	_fuse_panel = Interactable.new()
	_fuse_panel.on_interact = _on_fuse_panel
	r.add_child(_fuse_panel)
	_fuse_panel.position = Vector3(0.8, 1.5, -1.0)
	_fuse_panel.add_box_shape(Vector3(0.9, 0.7, 0.2))
	_update_panel_prompt()
	# Breaker levers below the panel.
	var names: Array[String] = ["red", "green", "blue"]
	for i in 3:
		var lever := Interactable.new()
		var key := names[i]
		lever.prompt_text = "Close %s breaker"
		lever.prompt_args = [key.to_upper()]
		lever.on_interact = func(p: Node) -> void: _on_breaker(key, p)
		r.add_child(lever)
		lever.position = Vector3(0.55 + i * 0.25, 0.95, -1.05)
		lever.add_box_shape(Vector3(0.2, 0.3, 0.2))
		var handle := Props.box(lever, Vector3(0.06, 0.22, 0.06), Vector3(0, 0.05, 0.05), BREAKER_COLORS[key], Vector3(-30, 0, 0), false)
		_levers[key] = handle


func _update_panel_prompt() -> void:
	var n := fuses_inserted()
	_fuse_panel.enabled = n < 3
	_fuse_panel.prompt_text = "Insert fuse (%d/3 seated)"
	_fuse_panel.prompt_args = [n]


func _on_fuse_panel(p: Node) -> void:
	if not Inventory.has_item("fuse"):
		p.show_message("Three empty fuse sockets: red, green, blue. You need fuses.")
		QuestSystem.set_objective("find_fuses")
		return
	Inventory.remove_item("fuse")
	var n := fuses_inserted() + 1
	GameState.set_flag("fuses_inserted", n)
	_socket_meshes[n - 1].visible = true
	AudioManager.play_sfx("breaker", -6.0)
	_update_panel_prompt()
	if n >= 3:
		p.show_message("All three fuses seated. Now the breakers.")
		QuestSystem.set_objective("start_generator")
	else:
		p.show_message(tr("Fuse seated (%d/3).") % n)


func _on_breaker(key: String, p: Node) -> void:
	if GameState.has_flag("power_restored"):
		p.show_message("The generator is running.")
		return
	if fuses_inserted() < 3:
		p.show_message("Nothing happens. The fuse sockets are empty.")
		return
	if key in _sequence:
		return
	_sequence.append(key)
	(_levers[key] as Node3D).rotation_degrees.x = 30.0
	AudioManager.play_sfx("breaker", -4.0)
	var step := _sequence.size() - 1
	if _sequence[step] != BREAKER_ORDER[step]:
		AudioManager.play_sfx("spark", -2.0)
		p.show_message("Sparks. The bus trips and every breaker snaps open.")
		_sequence.clear()
		for k: String in _levers:
			(_levers[k] as Node3D).rotation_degrees.x = -30.0
		GameState.set_flag("generator_tripped")
		return
	if _sequence.size() == 3:
		GameState.set_flag("power_restored")
		AudioManager.play_sfx("engine_fail", -6.0, 0.0)
		p.show_message("The generator coughs, catches, and roars. Lights flicker on through the trees.")
		QuestSystem.set_objective("activate_tower")


# --- Power lines --------------------------------------------------------------------

func _build_poles() -> void:
	var root := Node3D.new()
	root.name = "PowerLines"
	add_child(root)
	var start := Vector2(SHED.x + 3.0, SHED.z)
	var end := Vector2(HUT.x - 3.0, HUT.z + 2.0)
	var count := 9
	var prev_top := Vector3.ZERO
	for i in count + 1:
		var t := float(i) / count
		var p2 := start.lerp(end, t) + Vector2(0, sin(t * PI * 3.0) * 6.0)
		var g := ground(p2.x, p2.y)
		var top := g + Vector3(0, 6.5, 0)
		Props.cylinder(root, 0.12, 6.8, g + Vector3(0, 3.3, 0), Color(0.22, 0.18, 0.14), Vector3(0, 0, randf_range(-3, 3)), true, 6)
		Props.box(root, Vector3(1.4, 0.1, 0.1), top, Color(0.22, 0.18, 0.14), Vector3(0, rad_to_deg(atan2(end.x - start.x, end.y - start.y)), 0), false)
		if i > 0:
			_wire(root, prev_top, top)
		if i % 2 == 1:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.78, 0.5)
			lamp.light_energy = 0.0
			lamp.omni_range = 12.0
			lamp.add_to_group("powered_light")
			lamp.set_meta("energy_on", 2.2)
			root.add_child(lamp)
			lamp.position = top + Vector3(0, -0.6, 0)
			var bulb := Props.add_mesh(root, SphereMesh.new(), top + Vector3(0, -0.45, 0), Vector3.ZERO, Props.mat(Color(0.3, 0.28, 0.25)), false) as MeshInstance3D
			bulb.scale = Vector3.ONE * 0.22
			bulb.add_to_group("powered_bulb")
		prev_top = top


func _wire(root: Node3D, a: Vector3, b: Vector3) -> void:
	var mid := (a + b) * 0.5 - Vector3(0, 0.8, 0)
	for seg: Array in [[a, mid], [mid, b]]:
		var p: Vector3 = seg[0]
		var q: Vector3 = seg[1]
		var m := CylinderMesh.new()
		m.top_radius = 0.015
		m.bottom_radius = 0.015
		m.height = p.distance_to(q)
		m.radial_segments = 4
		m.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = Props.mat(Color(0.08, 0.08, 0.08))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = (p + q) * 0.5
		var dir := (q - p).normalized()
		mi.global_basis = Basis(Quaternion(Vector3.UP, dir))


func _apply_power() -> void:
	var on := GameState.has_flag("power_restored")
	for l in get_tree().get_nodes_in_group("powered_light"):
		var light := l as Light3D
		var energy: float = light.get_meta("energy_on", 1.5)
		if on and light.light_energy < 0.01:
			# Stagger the lamps so they flicker on one by one.
			var tw := light.create_tween()
			tw.tween_interval(randf_range(0.2, 2.5))
			tw.tween_property(light, "light_energy", energy * 0.3, 0.05)
			tw.tween_property(light, "light_energy", 0.0, 0.08)
			tw.tween_property(light, "light_energy", energy, 0.2)
		elif not on:
			light.light_energy = 0.0
	for b in get_tree().get_nodes_in_group("powered_bulb"):
		(b as MeshInstance3D).material_override = Props.glow_mat(Color(1.0, 0.8, 0.5), 4.0) if on else Props.mat(Color(0.3, 0.28, 0.25))
	if on and not _generator_sound.playing:
		_generator_sound.play()
	for k: String in _levers:
		(_levers[k] as Node3D).rotation_degrees.x = 30.0 if on else -30.0
	_apply_tower()


func _apply_tower() -> void:
	var active := GameState.has_flag("tower_active")
	_tower_light.visible = active
	_tower_bulb.material_override = Props.glow_mat(Color(1.0, 0.1, 0.05), 6.0) if active else Props.mat(Color(0.25, 0.05, 0.05))


func _on_flag_changed(flag: String, _value: Variant) -> void:
	if flag == "power_restored":
		_apply_power()
	elif flag == "tower_active":
		_apply_tower()


# --- Radio tower -----------------------------------------------------------------------

func _build_tower() -> void:
	var root := Node3D.new()
	root.name = "RadioTower"
	add_child(root)
	root.position = ground(TOWER.x, TOWER.z) - Vector3(0, 0.3, 0)
	var height := 30.0
	var base := 2.4
	var top := 0.5
	var steel := Color(0.4, 0.38, 0.36)
	var corners: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	var levels := 7
	for c in corners:
		_beam(root, Vector3(c.x * base, 0, c.y * base), Vector3(c.x * top, height, c.y * top), 0.09, steel)
	for lv in range(1, levels):
		var y := height * lv / levels
		var s := lerpf(base, top, float(lv) / levels)
		var y2 := height * (lv + 1) / levels
		var s2 := lerpf(base, top, float(lv + 1) / levels)
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			_beam(root, Vector3(a.x * s, y, a.y * s), Vector3(b.x * s, y, b.y * s), 0.04, steel)
			_beam(root, Vector3(a.x * s, y, a.y * s), Vector3(b.x * s2, y2, b.y * s2), 0.03, steel)
	# Dishes and antenna.
	for i in 3:
		var dish := Props.cylinder(root, 0.6, 0.15, Vector3(cos(i * 2.1) * 0.8, height - 3.0 - i * 2.0, sin(i * 2.1) * 0.8), Color(0.75, 0.75, 0.72), Vector3(90, rad_to_deg(i * 2.1), 0), false, 10)
		dish.scale = Vector3(1, 1, 1)
	Props.cylinder(root, 0.04, 5.0, Vector3(0, height + 2.5, 0), steel, Vector3.ZERO, false, 4)
	var collision := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(base * 2.0, 3.0, base * 2.0)
	cs.shape = shape
	cs.position.y = 1.5
	collision.add_child(cs)
	root.add_child(collision)
	_tower_bulb = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.25
	bm.height = 0.5
	_tower_bulb.mesh = bm
	root.add_child(_tower_bulb)
	_tower_bulb.position = Vector3(0, height + 5.1, 0)
	_tower_light = OmniLight3D.new()
	_tower_light.light_color = Color(1.0, 0.1, 0.05)
	_tower_light.light_energy = 6.0
	_tower_light.omni_range = 30.0
	root.add_child(_tower_light)
	_tower_light.position = Vector3(0, height + 5.1, 0)
	LightFlicker.attach(_tower_light, "blink", 1.8)


func _beam(root: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = a.distance_to(b)
	m.radial_segments = 4
	m.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = Props.mat(color, 0.6, 0.5)
	root.add_child(mi)
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))


# --- Tower hut ---------------------------------------------------------------------------

func _build_hut() -> void:
	var r := Node3D.new()
	r.name = "TowerHut"
	add_child(r)
	var w := 4.0
	var d := 3.2
	var h := 2.6
	var floor_y := _max_height(HUT.x, HUT.z, w, d) + 0.08
	r.position = Vector3(HUT.x, floor_y, HUT.z)
	var concrete := Color(0.42, 0.42, 0.4)
	Props.box(r, Vector3(w + 0.3, 1.5, d + 0.3), Vector3(0, -0.75, 0), Color(0.3, 0.3, 0.29)).set_meta("surface", "metal")
	Props.box(r, Vector3(w, h, 0.2), Vector3(0, h * 0.5, -d * 0.5), concrete)
	Props.box(r, Vector3(0.2, h, d), Vector3(-w * 0.5, h * 0.5, 0), concrete)
	Props.box(r, Vector3(0.2, h, d), Vector3(w * 0.5, h * 0.5, 0), concrete)
	Props.box(r, Vector3(1.4, h, 0.2), Vector3(-w * 0.5 + 0.7, h * 0.5, d * 0.5), concrete)
	Props.box(r, Vector3(1.4, h, 0.2), Vector3(w * 0.5 - 0.7, h * 0.5, d * 0.5), concrete)
	Props.box(r, Vector3(w + 0.4, 0.2, d + 0.4), Vector3(0, h + 0.1, 0), Color(0.3, 0.3, 0.3))
	Props.ramp(self, r.global_position + Vector3(0, 0, d * 0.5), ground(HUT.x, HUT.z + d * 0.5 + 2.5), 1.2, Color(0.3, 0.3, 0.29))
	Props.label(r, "KESTREL UPLINK 1", Vector3(0, h - 0.4, d * 0.5 + 0.11), Vector3.ZERO, 0.25, Color(0.8, 0.8, 0.7))
	# Desk, terminal and clues.
	Props.box(r, Vector3(2.2, 0.08, 0.8), Vector3(0, 0.85, -d * 0.5 + 0.5), Color(0.25, 0.25, 0.27))
	Props.box(r, Vector3(2.1, 0.82, 0.7), Vector3(0, 0.42, -d * 0.5 + 0.5), Color(0.2, 0.2, 0.22))
	var screen_mat := Props.glow_mat(Color(0.2, 0.9, 0.45), 1.5)
	var screen := BoxMesh.new()
	screen.size = Vector3(0.6, 0.4, 0.05)
	var screen_mesh := Props.add_mesh(r, screen, Vector3(0, 1.2, -d * 0.5 + 0.35), Vector3(-10, 0, 0), Props.mat(Color(0.05, 0.06, 0.06)), false) as MeshInstance3D
	var console := Interactable.new()
	console.prompt_text = "Use uplink console"
	console.on_interact = func(p: Node) -> void:
		if GameState.has_flag("tower_active"):
			p.show_message("UPLINK ACTIVE. Carrier on 88.4 relayed to the mainland: 0%. Waiting for core relay.")
			return
		if not GameState.has_flag("power_restored"):
			p.show_message("The screen is dead. No power — the generator at the cabin must be running.")
			return
		screen_mesh.material_override = screen_mat
		AudioManager.play_sfx("lock")
		AudioManager.play_sfx("door", -10.0)
		GameState.set_flag("tower_active")
		p.show_message("UPLINK ONLINE. Somewhere above you, the tower hums awake.")
		GameState.set_chapter(4)
	r.add_child(console)
	console.position = Vector3(0, 1.1, -d * 0.5 + 0.45)
	console.add_box_shape(Vector3(0.8, 0.6, 0.4))
	if GameState.has_flag("tower_active"):
		screen_mesh.material_override = screen_mat
	var hut_light := OmniLight3D.new()
	hut_light.light_color = Color(0.85, 0.95, 1.0)
	hut_light.light_energy = 0.0
	hut_light.omni_range = 5.0
	hut_light.add_to_group("powered_light")
	hut_light.set_meta("energy_on", 1.2)
	r.add_child(hut_light)
	hut_light.position = Vector3(0, h - 0.3, 0)
	var note := Pickup.new()
	note.item_id = "note_frequencies"
	note.pickup_id = "frequencies"
	note.prompt_text = "Take notebook page"
	r.add_child(note)
	note.position = Vector3(-0.7, 0.92, -d * 0.5 + 0.55)
	note.add_box_shape(Vector3(0.35, 0.15, 0.4))
	Props.box(note, Vector3(0.2, 0.01, 0.28), Vector3.ZERO, Color(0.85, 0.83, 0.72), Vector3(0, 15, 0), false)
	var sticky := Pickup.new()
	sticky.item_id = "note_door_code"
	sticky.pickup_id = "door_code"
	sticky.prompt_text = "Read sticky note"
	r.add_child(sticky)
	sticky.position = Vector3(0.38, 1.25, -d * 0.5 + 0.38)
	sticky.add_box_shape(Vector3(0.2, 0.2, 0.15))
	Props.box(sticky, Vector3(0.08, 0.08, 0.01), Vector3.ZERO, Color(0.95, 0.85, 0.2), Vector3(-10, 0, 0), false)
	var board := Interactable.new()
	board.prompt_text = "Examine chalkboard"
	board.examine_text = "Frequencies crossed out in chalk: 88.4 (X), 103.5 (X). Circled underneath: 'OURS = 88.4 + 7.8'."
	board.set_flag = "examined_chalkboard"
	r.add_child(board)
	board.position = Vector3(-w * 0.5 + 0.12, 1.5, 0)
	board.add_box_shape(Vector3(0.1, 0.9, 1.4))
	Props.box(board, Vector3(0.04, 0.9, 1.4), Vector3.ZERO, Color(0.1, 0.14, 0.12), Vector3.ZERO, false)


func _max_height(cx: float, cz: float, w: float, d: float) -> float:
	var m := -INF
	for ix in 5:
		for iz in 5:
			m = maxf(m, terrain.height_at(cx - w * 0.5 + w * ix / 4.0, cz - d * 0.5 + d * iz / 4.0))
	return m
