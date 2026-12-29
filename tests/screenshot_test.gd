extends Node
## Renders a few views of Chapter 1 to build/screens/*.png for visual review. Run (not headless):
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


func place(player: Node3D, world: Node, x: float, z: float, look: Vector3) -> void:
	var h: float = world.terrain.height_at(x, z)
	player.global_position = Vector3(x, h + 0.1, z)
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
	await frames(60)
	await shot("01_intro")
	world.ui.intro._finish()
	await frames(200)
	await shot("02_spawn_dark")
	Inventory.add_item("flashlight")
	player.set_flashlight(true)
	await frames(30)
	await shot("03_boat_flashlight")
	place(player, world, -24.0, 146.0, Chapter1Beach.CRATE_POS + Vector3(0, 0.6, 0))
	await frames(30)
	await shot("04_supply_crate")
	place(player, world, -6.0, 152.0, Vector3(-14.0, 1.5, 184.0))
	await frames(30)
	await shot("05_dock_beacon")
	place(player, world, 28.0, 150.0, Chapter1Beach.WRECK_POS + Vector3(0, 1.0, 0))
	await frames(30)
	await shot("06_wreck")
	place(player, world, 0.0, 132.0, Vector3(0.0, 4.0, 100.0))
	Inventory.add_item("radio")
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(88.4)
	await frames(30)
	await shot("07_path_radio")
	RadioSystem.set_on(false)
	world.ui.open_panel(world.ui.inventory)
	await frames(10)
	await shot("08_inventory")
	world.ui.close_all()
	world.ui.open_panel(world.ui.map_panel)
	await frames(10)
	await shot("09_map")
	world.ui.close_all()
	get_tree().quit()
