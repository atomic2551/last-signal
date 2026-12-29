extends Node
## Uzbek UI screenshots to build/screens/uz_*.png (windowed).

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
	img.save_png(ProjectSettings.globalize_path("res://build/screens/uz_%s.png" % name))
	print("saved ", name)


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	SettingsManager.data["language"] = "uz"
	SettingsManager.apply_language()
	SettingsManager.first_launch = true
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	await frames(30)
	await shot("0_language_picker")
	SettingsManager.first_launch = false
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	await frames(30)
	await shot("1_main_menu")
	GameState.new_game()
	await frames(10)
	var world := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player")
	world.ui.intro._finish()
	world.ui._on_intro_finished()
	await frames(220)
	await shot("2_start_controls")
	QuestSystem.set_objective("find_help")
	player.look_at_point(player.global_position + Vector3(0, 0, -10))
	await frames(10)
	await shot("2b_compass_turn")
	world.ui.open_panel(world.ui.map_panel)
	await frames(10)
	await shot("2c_map")
	world.ui.close_all()
	Inventory.add_item("radio")
	Inventory.add_item("doc_dispatch")
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(88.4)
	await frames(90)
	await shot("3_radio_subtitles")
	RadioSystem.set_on(false)
	world.ui.open_panel(world.ui.inventory)
	await frames(10)
	await shot("4_inventory")
	world.ui.close_all()
	get_tree().call_group("document_reader", "open_item", "doc_dispatch")
	await frames(10)
	await shot("5_document")
	get_tree().quit()
