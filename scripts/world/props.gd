class_name Props
## Helpers that build low-poly props from primitives and procedural meshes.

static var _materials: Dictionary = {}
static var _rock_meshes: Array[ArrayMesh] = []


static func mat(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [color.to_html(), roughness, metallic]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	_materials[key] = m
	return m


static func glow_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


## Adds a mesh to `parent`. With `collide`, wraps it in a StaticBody3D (layer 1).
static func add_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot_deg: Vector3, material: Material, collide: bool) -> Node3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	if not collide:
		parent.add_child(mi)
		mi.position = pos
		mi.rotation_degrees = rot_deg
		return mi
	var body := StaticBody3D.new()
	body.collision_layer = 1
	parent.add_child(body)
	body.position = pos
	body.rotation_degrees = rot_deg
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape()
	body.add_child(cs)
	return body


static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true) -> Node3D:
	var m := BoxMesh.new()
	m.size = size
	return add_mesh(parent, m, pos, rot_deg, mat(color), collide)


static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true, sides: int = 8) -> Node3D:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return add_mesh(parent, m, pos, rot_deg, mat(color), collide)


static func prism(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true) -> Node3D:
	var m := PrismMesh.new()
	m.size = size
	return add_mesh(parent, m, pos, rot_deg, mat(color), collide)


static func label(parent: Node3D, text: String, pos: Vector3, rot_deg: Vector3, size: float = 0.05, color: Color = Color(0.85, 0.8, 0.7)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.pixel_size = size * 0.01
	l.font_size = 64
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	parent.add_child(l)
	l.position = pos
	l.rotation_degrees = rot_deg
	return l


# --- Rocks -----------------------------------------------------------------------

## Returns one of several noise-displaced icosahedron rock meshes (flat shaded).
static func rock_mesh(variant: int) -> ArrayMesh:
	if _rock_meshes.is_empty():
		for i in 5:
			_rock_meshes.append(_make_rock(i * 17 + 3))
	return _rock_meshes[variant % _rock_meshes.size()]


static func _make_rock(seed_value: int) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	var faces := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var scale := Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.5, 0.9), rng.randf_range(0.8, 1.3))
	for i in verts.size():
		var v := verts[i].normalized() * rng.randf_range(0.75, 1.15)
		verts[i] = v * scale
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for f: Array in faces:
		# Icosahedron data is counter-clockwise; Godot front faces are clockwise.
		st.add_vertex(verts[f[0]])
		st.add_vertex(verts[f[2]])
		st.add_vertex(verts[f[1]])
	st.generate_normals()
	return st.commit()


static func rock(parent: Node3D, pos: Vector3, size: float, variant: int, yaw: float, color: Color = Color(0.3, 0.3, 0.31)) -> Node3D:
	var body := add_mesh(parent, rock_mesh(variant), pos, Vector3(0, yaw, 0), mat(color, 1.0), true)
	body.scale = Vector3.ONE * size
	return body


# --- Trees -----------------------------------------------------------------------

## Single low-poly pine as one mesh with vertex colors (trunk + 3 cone tiers).
static func pine_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_cone(st, Vector3.ZERO, 0.22, 0.16, 3.0, 6, Color(0.2, 0.15, 0.11))
	var tiers := [[1.8, 2.0, 3.2], [3.4, 1.6, 2.8], [4.8, 1.1, 2.6]]
	for tier: Array in tiers:
		_cone(st, Vector3(0, tier[0], 0), tier[1], 0.0, tier[2], 7, Color(0.09, 0.14, 0.1))
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	return mesh


static func dead_tree_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var c := Color(0.17, 0.15, 0.13)
	_cone(st, Vector3.ZERO, 0.25, 0.08, 6.0, 5, c)
	_cone_dir(st, Vector3(0, 2.5, 0), Vector3(0.8, 1.0, 0.2).normalized(), 0.09, 2.2, c)
	_cone_dir(st, Vector3(0, 3.6, 0), Vector3(-0.7, 1.0, -0.3).normalized(), 0.07, 1.8, c)
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, m)
	return mesh


static func _cone(st: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, sides: int, color: Color) -> void:
	st.set_color(color)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := base + Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var b1 := base + Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var t0 := base + Vector3(cos(a0) * r1, h, sin(a0) * r1)
		var t1 := base + Vector3(cos(a1) * r1, h, sin(a1) * r1)
		# Clockwise when seen from outside (Godot front faces).
		st.add_vertex(b0)
		st.add_vertex(b1)
		st.add_vertex(t0)
		if r1 > 0.0:
			st.add_vertex(b1)
			st.add_vertex(t1)
			st.add_vertex(t0)


static func _cone_dir(st: SurfaceTool, base: Vector3, dir: Vector3, r: float, length: float, color: Color) -> void:
	st.set_color(color)
	var side := dir.cross(Vector3.FORWARD).normalized()
	if side.length() < 0.1:
		side = Vector3.RIGHT
	var up := side.cross(dir).normalized()
	var tip := base + dir * length
	for i in 4:
		var a0 := TAU * i / 4.0
		var a1 := TAU * (i + 1) / 4.0
		var p0 := base + (side * cos(a0) + up * sin(a0)) * r
		var p1 := base + (side * cos(a1) + up * sin(a1)) * r
		st.add_vertex(p0)
		st.add_vertex(tip)
		st.add_vertex(p1)
