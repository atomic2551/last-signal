class_name IslandVegetation
extends Node3D
## Scatters pines, dead trees and rocks over the island using MultiMesh for performance.

const KEEP_CLEAR: Array[Vector3] = [
	# x, z, radius
	Vector3(-95.0, -20.0, 16.0),  # technician cabin
	Vector3(55.0, -85.0, 14.0),   # radio tower
	Vector3(-20.0, -110.0, 16.0), # bunker entrance
	Vector3(-70.0, 30.0, 8.0),    # abandoned equipment
]

var terrain: IslandTerrain


func build(t: IslandTerrain) -> void:
	terrain = t
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var pines: Array[Transform3D] = []
	var dead: Array[Transform3D] = []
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
			if rng.randf() < 0.08:
				dead.append(xf)
			else:
				pines.append(xf)
			_add_trunk(trunks, Vector3(px, h, pz), 0.25 * s)
		z += step
	_add_multimesh("Pines", Props.pine_mesh(), pines)
	_add_multimesh("DeadTrees", Props.dead_tree_mesh(), dead)
	_scatter_rocks(rng)


func _can_place(x: float, z: float, rng: RandomNumberGenerator) -> bool:
	var h := terrain.height_at(x, z)
	if h < 2.2:
		return false
	# Keep the beach path open.
	if absf(x) < 4.5 and z > 40.0:
		return false
	for c in KEEP_CLEAR:
		if Vector2(x - c.x, z - c.y).length() < c.z:
			return false
	# Density varies with noise; edges of the forest are thinner.
	var density := 0.55 + 0.35 * sin(x * 0.05) * cos(z * 0.04)
	if z > 95.0:
		density *= 0.4
	return rng.randf() < density


func _add_trunk(body: StaticBody3D, pos: Vector3, radius: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 4.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos + Vector3(0, 2.0, 0)
	body.add_child(cs)


func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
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
		if h < -1.0 or (absf(x) < 5.0 and z > 40.0):
			continue
		# Keep the chapter 1 beach layout readable; it places its own rocks.
		if z > 125.0 and absf(x) < 50.0:
			continue
		Props.rock(rocks, Vector3(x, h - 0.3, z), rng.randf_range(0.6, 2.2), i, rng.randf() * 360.0)
