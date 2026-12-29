class_name IslandTerrain
extends Node3D
## Procedural island: flat-shaded low-poly terrain mesh, heightmap collision and sea floor.
## height_at() is deterministic, so props and the map can be placed on the same surface.

const HALF_SIZE := 200
const MESH_STEP := 2.5
const ISLAND_RADIUS := 165.0
## Radio tower hill (north-east) and bunker clearing (north).
const TOWER_HILL := Vector2(55.0, -85.0)
const BUNKER_CLEARING := Vector2(-20.0, -110.0)

var _noise := FastNoiseLite.new()
var _detail := FastNoiseLite.new()


func _init() -> void:
	_noise.seed = 1987
	_noise.frequency = 0.006
	_noise.fractal_octaves = 3
	_detail.seed = 2037
	_detail.frequency = 0.04


func build() -> void:
	_build_mesh()
	_build_collision()


func height_at(x: float, z: float) -> float:
	var south := clampf(z / ISLAND_RADIUS, 0.0, 1.0)
	var radius := ISLAND_RADIUS + _noise.get_noise_2d(x, z) * 30.0 * (1.0 - south * 0.85)
	var d := Vector2(x, z).length()
	var t := 1.0 - d / radius
	if t <= 0.0:
		return maxf(-9.0, t * 70.0) - 0.4
	var beach_w := lerpf(0.07, 0.22, south)
	var h := smoothstep(0.0, beach_w, t) * 1.6
	var inland := clampf((t - beach_w) / (1.0 - beach_w), 0.0, 1.0)
	var hills := _noise.get_noise_2d(x * 1.7 + 300.0, z * 1.7) * 0.5 + 0.5
	h += smoothstep(0.0, 0.6, inland) * (7.0 + hills * 12.0)
	h += 20.0 * _gauss(x, z, TOWER_HILL, 32.0)
	h += _detail.get_noise_2d(x, z) * 1.1 * inland
	# Flatten the bunker clearing and the beach path a little.
	var clearing := _gauss(x, z, BUNKER_CLEARING, 18.0)
	h = lerpf(h, 9.0, clearing * 0.8)
	var path := exp(-x * x / 18.0) * smoothstep(60.0, 120.0, z)
	h -= path * 0.35
	return h


func _gauss(x: float, z: float, c: Vector2, sigma: float) -> float:
	return exp(-(Vector2(x, z) - c).length_squared() / (2.0 * sigma * sigma))


func is_land(x: float, z: float) -> bool:
	return height_at(x, z) > 0.05


func surface_color(x: float, z: float, h: float, slope: float) -> Color:
	var sand := Color(0.42, 0.39, 0.33)
	var wet_sand := Color(0.23, 0.22, 0.2)
	var grass := Color(0.17, 0.22, 0.15)
	var moss := Color(0.12, 0.16, 0.11)
	var rock := Color(0.26, 0.26, 0.27)
	var seabed := Color(0.08, 0.1, 0.11)
	if h < -0.2:
		return seabed
	var c: Color
	if h < 0.35:
		c = wet_sand
	elif h < 1.7:
		c = sand.lerp(grass, smoothstep(1.2, 1.7, h))
	else:
		c = grass.lerp(moss, clampf(_detail.get_noise_2d(x * 2.0, z * 2.0) + 0.5, 0.0, 1.0))
	# Dirt path from the beach into the forest.
	var path := exp(-x * x / 10.0) * smoothstep(60.0, 110.0, z) * (1.0 - smoothstep(140.0, 150.0, z))
	c = c.lerp(Color(0.24, 0.2, 0.15), path * 0.8)
	return c.lerp(rock, smoothstep(0.55, 0.85, slope))


func _build_mesh() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var n := int(HALF_SIZE * 2 / MESH_STEP)
	var heights := PackedFloat32Array()
	heights.resize((n + 1) * (n + 1))
	for iz in n + 1:
		for ix in n + 1:
			var x := -HALF_SIZE + ix * MESH_STEP
			var z := -HALF_SIZE + iz * MESH_STEP
			heights[iz * (n + 1) + ix] = height_at(x, z)
	for iz in n:
		for ix in n:
			var x0 := -HALF_SIZE + ix * MESH_STEP
			var z0 := -HALF_SIZE + iz * MESH_STEP
			var x1 := x0 + MESH_STEP
			var z1 := z0 + MESH_STEP
			var h00 := heights[iz * (n + 1) + ix]
			var h10 := heights[iz * (n + 1) + ix + 1]
			var h01 := heights[(iz + 1) * (n + 1) + ix]
			var h11 := heights[(iz + 1) * (n + 1) + ix + 1]
			if maxf(maxf(h00, h10), maxf(h01, h11)) < -8.5:
				continue
			var a := Vector3(x0, h00, z0)
			var b := Vector3(x1, h10, z0)
			var c := Vector3(x0, h01, z1)
			var d := Vector3(x1, h11, z1)
			_tri(st, a, b, c)
			_tri(st, b, d, c)
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "TerrainMesh"
	mi.mesh = mesh
	add_child(mi)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var slope := 1.0 - absf(normal.y)
	var center := (a + b + c) / 3.0
	st.set_color(surface_color(center.x, center.z, center.y, slope))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _build_collision() -> void:
	var width := HALF_SIZE * 2 + 1
	var data := PackedFloat32Array()
	data.resize(width * width)
	for iz in width:
		for ix in width:
			data[iz * width + ix] = height_at(ix - HALF_SIZE, iz - HALF_SIZE)
	var shape := HeightMapShape3D.new()
	shape.map_width = width
	shape.map_depth = width
	shape.map_data = data
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
