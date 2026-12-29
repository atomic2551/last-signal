extends Node
## Renders views of every chapter to build/screens/*.png for visual review. Run (not headless):
##   godot --path . res://tests/screenshot_runner.tscn

const OUT := "res://build/screens"


func _ready() -> void:
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("is_runner", true)
	if not has_meta("is_runner"):
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func shot(name: String) -> void:
	await frames(3)
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	img.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUT, name]))
	print("saved ", name)


func place(player: Node3D, world: Node, x: float, z: float, look: Vector3, lift: float = 0.1) -> void:
	var h: float = world.terrain.height_at(x, z)
	player.global_position = Vector3(x, h + lift, z)
	player.look_at_point(look)


func place_abs(player: Node3D, pos: Vector3, look: Vector3) -> void:
	player.global_position = pos
	player.look_at_point(look)


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	await frames(40)
	await shot("00_main_menu")
	GameState.new_game()
	await frames(10)
	var world := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	world.ui.intro._finish()
	await frames(200)
	Inventory.add_item("flashlight")
	player.set_flashlight(true)
	await frames(20)
	await shot("01_boat_flashlight")
	place(player, world, 0.0, 132.0, Vector3(0.0, 4.0, 100.0))
	await frames(30)
	await shot("02_path_forest")
	place(player, world, -66.0, 34.0, Chapter2Forest.CAMP + Vector3(0, 1, 0))
	await frames(30)
	await shot("03_survey_camp")
	GameState.set_flag("power_restored")
	GameState.set_flag("cabin_unlocked")
	await frames(200)
	place(player, world, -95.0, -10.0, Vector3(-95, 2, -20))
	await frames(30)
	await shot("04_cabin_powered")
	place(player, world, -82.0, -27.0, Chapter3Power.SHED + Vector3(0, 1.4, 0))
	await frames(20)
	await shot("05_generator_shed")
	GameState.set_flag("tower_active")
	player.set_flashlight(false)
	place(player, world, 35.0, -62.0, Chapter3Power.TOWER + Vector3(0, 25, 0))
	await frames(40)
	await shot("06_radio_tower")
	place(player, world, -20.0, -100.0, Chapter5Bunker.ENTRANCE + Vector3(0, 1.5, 0))
	await frames(30)
	await shot("07_bunker_entrance")
	world.set_zone("bunker")
	player.set_flashlight(true)
	place_abs(player, Chapter5Bunker.ORIGIN + Vector3(0, 0.1, 1.0), Chapter5Bunker.ORIGIN + Vector3(0, 1.4, -30))
	await frames(40)
	await shot("08_bunker_corridor")
	place_abs(player, Chapter5Bunker.ORIGIN + Vector3(-4.0, 0.1, -9.0), Chapter5Bunker.ORIGIN + Vector3(-12, 1.0, -12))
	await frames(20)
	await shot("09_lab")
	GameState.set_flag("core_door_open")
	place_abs(player, Chapter5Bunker.ORIGIN + Vector3(-1.0, 0.1, -42.0), Chapter5Bunker.ORIGIN + Vector3(0, 3.0, -53))
	await frames(40)
	await shot("10_core")
	world.ui.open_power()
	await frames(10)
	await shot("11_power_panel")
	world.ui.close_all()
	for id in ["escape", "transmission", "truth"]:
		EndingManager.play(id)
		await frames(500)
		await shot("12_ending_" + id)
	get_tree().quit()
