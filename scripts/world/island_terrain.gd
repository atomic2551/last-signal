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
	if h > 1.5:
		var trail := 1.0 - smoothstep(1.2, 3.2, ForestTrails.distance_to_trail(x, z))
		c = c.lerp(Color(0.22, 0.19, 0.15), trail * 0.75)
	return c.lerp(rock, smoothstep(0.55, 0.85, slope))


## Terrain is split into square chunks so the renderer can frustum- and distance-cull them.
const CHUNK_CELLS := 20


func _build_mesh() -> void:
	var n := int(HALF_SIZE * 2 / MESH_STEP)
	var heights := PackedFloat32Array()
	heights.resize((n + 1) * (n + 1))
	for iz in n + 1:
		for ix in n + 1:
			heights[iz * (n + 1) + ix] = height_at(-HALF_SIZE + ix * MESH_STEP, -HALF_SIZE + iz * MESH_STEP)
	var mat := terrain_material()
	var root := Node3D.new()
	root.name = "TerrainChunks"
	add_child(root)
	var cz := 0
	while cz < n:
		var cx := 0
		while cx < n:
			var mesh := _build_chunk(heights, n, cx, cz, mat)
			if mesh:
				var mi := MeshInstance3D.new()
				mi.mesh = mesh
				mi.visibility_range_end = 320.0
				root.add_child(mi)
			cx += CHUNK_CELLS
		cz += CHUNK_CELLS


func _build_chunk(heights: PackedFloat32Array, n: int, cx: int, cz: int, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var any := false
	for iz in range(cz, mini(cz + CHUNK_CELLS, n)):
		for ix in range(cx, mini(cx + CHUNK_CELLS, n)):
			var h00 := heights[iz * (n + 1) + ix]
			var h10 := heights[iz * (n + 1) + ix + 1]
			var h01 := heights[(iz + 1) * (n + 1) + ix]
			var h11 := heights[(iz + 1) * (n + 1) + ix + 1]
			if maxf(maxf(h00, h10), maxf(h01, h11)) < -8.5:
				continue
			any = true
			var x0 := -HALF_SIZE + ix * MESH_STEP
			var z0 := -HALF_SIZE + iz * MESH_STEP
			var a := Vector3(x0, h00, z0)
			var b := Vector3(x0 + MESH_STEP, h10, z0)
			var c := Vector3(x0, h01, z0 + MESH_STEP)
			var d := Vector3(x0 + MESH_STEP, h11, z0 + MESH_STEP)
			_tri(st, a, b, c)
			_tri(st, b, d, c)
	if not any:
		return null
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh


## Vertex-colored, flat-shaded material with triplanar noise for grain and surface relief.
static func terrain_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.35, 0.35, 0.35)
	mat.albedo_texture = detail_albedo()
	mat.normal_enabled = true
	mat.normal_scale = 0.3
	mat.normal_texture = detail_normal()
	return mat


static var _detail_albedo: NoiseTexture2D
static var _detail_normal: NoiseTexture2D


static func detail_albedo() -> NoiseTexture2D:
	if _detail_albedo == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.05
		noise.fractal_octaves = 4
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.86, 0.86, 0.86))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_detail_albedo = NoiseTexture2D.new()
		_detail_albedo.width = 256
		_detail_albedo.height = 256
		_detail_albedo.seamless = true
		_detail_albedo.noise = noise
		_detail_albedo.color_ramp = ramp
	return _detail_albedo


static func detail_normal() -> NoiseTexture2D:
	if _detail_normal == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.08
		noise.fractal_octaves = 3
		_detail_normal = NoiseTexture2D.new()
		_detail_normal.width = 256
		_detail_normal.height = 256
		_detail_normal.seamless = true
		_detail_normal.as_normal_map = true
		_detail_normal.bump_strength = 3.0
		_detail_normal.noise = noise
	return _detail_normal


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
