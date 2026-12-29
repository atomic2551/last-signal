class_name IslandVegetation
extends Node3D
## Scatters pines, dead trees, ground clutter and rocks over the island.
## Instances are grouped per CHUNK-sized cell into MultiMeshes so whole cells are
## frustum-culled and faded out by distance (the fog hides them anyway).

const CHUNK := 50.0
const TREE_RANGE := 170.0
const CLUTTER_RANGE := 55.0
const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")

const KEEP_CLEAR: Array[Vector3] = [
	# x, z, radius
	Vector3(-95.0, -20.0, 18.0),  # technician cabin
	Vector3(55.0, -85.0, 16.0),   # radio tower
	Vector3(-20.0, -110.0, 18.0), # bunker entrance
	Vector3(-70.0, 30.0, 10.0),   # survey camp
	Vector3(-58.0, -52.0, 8.0),   # weather mast
]

var terrain: IslandTerrain
var _cells: Dictionary = {}


func build(t: IslandTerrain) -> void:
	terrain = t
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var trunks := StaticBody3D.new()
	trunks.name = "TreeTrunks"
	add_child(trunks)
	var step := 6.0
	var z := -190.0
	while z < 190.0:
		var x := -190.0
		while x < 190.0:
			var px := x + rng.randf_range(-2.5, 2.5)
			var pz := z + rng.randf_range(-2.5, 2.5)
			x += step
			if not _can_place(px, pz, rng):
				continue
			var h := terrain.height_at(px, pz)
			var s := rng.randf_range(0.8, 1.5)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
			var xf := Transform3D(basis, Vector3(px, h - 0.2, pz))
			_cell_list(px, pz, "dead" if rng.randf() < 0.08 else "pine").append(xf)
			_add_trunk(trunks, Vector3(px, h, pz), 0.25 * s)
		z += step
	_scatter_clutter(rng)
	_build_multimeshes()
	_scatter_rocks(rng)


func _cell_list(x: float, z: float, kind: String) -> Array:
	var key := Vector3i(floori(x / CHUNK), floori(z / CHUNK), 0)
	if not _cells.has(key):
		_cells[key] = {"pine": [], "dead": [], "fern": [], "grass": []}
	return _cells[key][kind]


func _can_place(x: float, z: float, rng: RandomNumberGenerator) -> bool:
	var h := terrain.height_at(x, z)
	if h < 2.2:
		return false
	if _on_path(x, z):
		return false
	for c in KEEP_CLEAR:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return false
	var density := 0.55 + 0.35 * sin(x * 0.05) * cos(z * 0.04)
	if z > 95.0:
		density *= 0.4
	return rng.randf() < density


## Keeps the trails open: beach path north, then branches to the cabin, tower and bunker.
static func _on_path(x: float, z: float) -> bool:
	if absf(x) < 4.5 and z > 40.0:
		return true
	return ForestTrails.distance_to_trail(x, z) < 3.5


func _add_trunk(body: StaticBody3D, pos: Vector3, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 4.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos + Vector3(0, 2.0, 0)
	body.add_child(cs)


func _scatter_clutter(rng: RandomNumberGenerator) -> void:
	for i in 5000:
		var x := rng.randf_range(-170.0, 170.0)
		var z := rng.randf_range(-170.0, 170.0)
		var h := terrain.height_at(x, z)
		if h < 1.3 or _on_path(x, z):
			continue
		var s := rng.randf_range(0.6, 1.3)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, h - 0.05, z))
		_cell_list(x, z, "grass" if h < 2.6 or rng.randf() < 0.5 else "fern").append(xf)


func _build_multimeshes() -> void:
	var meshes := {
		"pine": Props.pine_mesh(),
		"dead": Props.dead_tree_mesh(),
		"fern": Props.fern_mesh(),
		"grass": Props.grass_mesh(),
	}
	var tree_mat := ShaderMaterial.new()
	tree_mat.shader = FOLIAGE_SHADER
	tree_mat.set_shader_parameter("sway", 0.12)
	var low_mat := ShaderMaterial.new()
	low_mat.shader = FOLIAGE_SHADER
	low_mat.set_shader_parameter("sway", 0.5)
	low_mat.set_shader_parameter("sway_start", 0.0)
	for key: Vector3i in _cells:
		var cell: Dictionary = _cells[key]
		for kind: String in cell:
			var list: Array = cell[kind]
			if list.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[kind]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			var small: bool = kind in ["fern", "grass"]
			mmi.material_override = low_mat if small else tree_mat
			mmi.visibility_range_end = CLUTTER_RANGE if small else TREE_RANGE
			mmi.visibility_range_end_margin = 10.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if small:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)


func _scatter_rocks(rng: RandomNumberGenerator) -> void:
	var rocks := Node3D.new()
	rocks.name = "Rocks"
	add_child(rocks)
	for i in 120:
		var a := rng.randf() * TAU
		var r := rng.randf_range(20.0, 175.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var h := terrain.height_at(x, z)
		if h < -1.0 or _on_path(x, z):
			continue
		# Keep the chapter 1 beach layout readable; it places its own rocks.
		if z > 125.0 and absf(x) < 50.0:
			continue
		var skip := false
		for c in KEEP_CLEAR:
			if Vector2(x - c.x, z - c.y).length() < c.z:
				skip = true
		if skip:
			continue
		var body := Props.rock(rocks, Vector3(x, h - 0.3, z), rng.randf_range(0.6, 2.2), i, rng.randf() * 360.0)
		var mi := body.get_child(0) as MeshInstance3D
		mi.visibility_range_end = 130.0
