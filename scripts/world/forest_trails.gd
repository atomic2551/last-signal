class_name ForestTrails
## Footpaths through the forest. Trees avoid them, the terrain darkens along them
## and marker posts with faded ribbons guide the player.

const TRAILS := [
	# Beach path north to the bunker clearing.
	[Vector2(0, 112), Vector2(0, 60), Vector2(-5, 20), Vector2(-15, -20), Vector2(-18, -60), Vector2(-20, -96)],
	# Branch west: survey camp, then the technician cabin.
	[Vector2(-5, 20), Vector2(-40, 26), Vector2(-70, 30), Vector2(-84, 4), Vector2(-94, -10)],
	# Branch to the weather mast.
	[Vector2(-15, -20), Vector2(-40, -38), Vector2(-56, -50)],
	# Branch north-east up to the radio tower.
	[Vector2(-5, 20), Vector2(18, -8), Vector2(38, -48), Vector2(50, -74)],
]


static func distance_to_trail(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := INF
	for trail: Array in TRAILS:
		for i in trail.size() - 1:
			var a: Vector2 = trail[i]
			var b: Vector2 = trail[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


## Marker posts every ~18 m along each trail, alternating sides.
static func build_markers(parent: Node3D, terrain: IslandTerrain) -> void:
	var root := Node3D.new()
	root.name = "TrailMarkers"
	parent.add_child(root)
	var ribbon := Props.glow_mat(Color(0.75, 0.3, 0.08), 0.15)
	var side := 1.0
	for trail: Array in TRAILS:
		for i in trail.size() - 1:
			var a: Vector2 = trail[i]
			var b: Vector2 = trail[i + 1]
			var length := a.distance_to(b)
			var dir := (b - a) / length
			var normal := Vector2(-dir.y, dir.x)
			var d := 9.0
			while d < length:
				var p := a + dir * d + normal * 2.6 * side
				side = -side
				var h := terrain.height_at(p.x, p.y)
				if h > 1.5:
					var post := Props.cylinder(root, 0.05, 1.3, Vector3(p.x, h + 0.6, p.y), Color(0.25, 0.2, 0.15), Vector3(0, 0, randf_range(-6, 6)), false, 5)
					post.visibility_range_end = 60.0
					var m := BoxMesh.new()
					m.size = Vector3(0.03, 0.25, 0.12)
					var tag := Props.add_mesh(root, m, Vector3(p.x, h + 1.15, p.y), Vector3(0, randf() * 90.0, 8), ribbon, false)
					(tag as GeometryInstance3D).visibility_range_end = 60.0
				d += 18.0
