extends Node
## Windowed FPS benchmark at fixed viewpoints. Run (not headless):
##   godot --path . res://tests/benchmark_runner.tscn

const VIEWS := [
	["beach", 1.0, 151.0, Vector3(7, 1, 160)],
	["path_to_forest", 0.0, 125.0, Vector3(0, 5, 60)],
	["forest_center", -30.0, 20.0, Vector3(-60, 8, -20)],
	["hilltop", 55.0, -70.0, Vector3(0, 5, 60)],
]


func _ready() -> void:
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("is_runner", true)
	if not has_meta("is_runner"):
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_msec()
	GameState.new_game()
	await get_tree().process_frame
	await get_tree().process_frame
	print("world build: %d ms" % (Time.get_ticks_msec() - t0))
	var world := get_tree().current_scene
	world.ui.intro._finish()
	var player := get_tree().get_first_node_in_group("player")
	Inventory.add_item("flashlight")
	player.set_flashlight(true)
	for q in [1, 2]:
		SettingsManager.data["graphics_quality"] = q
		world.apply_quality()
		for v: Array in VIEWS:
			var h: float = world.terrain.height_at(v[1], v[2])
			player.global_position = Vector3(v[1], h + 0.1, v[2])
			player.look_at_point(v[3])
			for i in 30:
				await get_tree().process_frame
			var frames := 0
			var worst := 0.0
			var start := Time.get_ticks_usec()
			var last := start
			while Time.get_ticks_usec() - start < 2000000:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				worst = maxf(worst, (now - last) / 1000.0)
				last = now
				frames += 1
			var avg_ms := (Time.get_ticks_usec() - start) / 1000.0 / frames
			print("q%d %-15s avg %5.1f fps (%.2f ms)  worst %.1f ms  draws %d  prims %dk" % [q, v[0], 1000.0 / avg_ms, avg_ms, worst,
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	get_tree().quit()
