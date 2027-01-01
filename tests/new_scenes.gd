extends Node
## Screenshots of the story scenes added last (Uzbek UI), without playing through.
##   godot --path . res://tests/new_scenes_runner.tscn   ->  build/screens/new_*.png

var _last_text := ""
var world: Node
var player: Node3D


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
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://build/screens/new_%s.png" % name))
	print("saved ", name)


## Plays a dialogue node and takes a screenshot when a line containing `needle` is shown.
func scene(node: String, needle: String, name: String, voice: String = "ai") -> void:
	_last_text = ""
	DialogueSystem.stop()
	DialogueSystem.start(node, voice)
	for i in 3000:
		if needle == "" and DialogueSystem.is_waiting_choice():
			break
		if needle != "" and _last_text.contains(needle):
			break
		await get_tree().process_frame
	await frames(20)
	await shot(name)


func place(pos: Vector3, look: Vector3) -> void:
	player.global_position = pos
	player.reset_physics_interpolation()
	player.look_at_point(look)


func _run() -> void:
	DisplayServer.window_set_size(Vector2i(1280, 720))
	# A capture run: the window never takes focus or clicks, and never auto-pauses.
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	get_viewport().gui_disable_input = true
	SettingsManager.data["language"] = "uz"
	SettingsManager.apply_language()
	SettingsManager.data["radio_tts"] = false
	DialogueSystem.line_shown.connect(func(_s: String, t: String, _d: float) -> void: _last_text = t)
	GameState.new_game()
	await frames(10)
	world = get_tree().current_scene
	player = get_tree().get_first_node_in_group("player")
	world.ui.intro._finish()
	world.ui.set_meta("no_autopause", true)
	Engine.time_scale = 4.0
	Inventory.add_item("flashlight")
	Inventory.add_item("radio")
	player.set_flashlight(true)
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(100.0)

	# Hints that you are Adrian.
	await scene("ai_tag", "always yours", "1_receiver_hint")
	await scene("ai_power_on", "Adrian", "2_name_slip")
	# The lullaby: ECHO hums the theme, then you answer.
	var hut: Vector3 = world.chapter3.get_node("TowerHut").global_position
	place(hut + Vector3(0, 0.3, 6), Vector3(55, hut.y + 20, -85))
	await scene("ai_lullaby", "♪", "3_lullaby_hum")
	await scene("ai_lullaby", "", "4_lullaby_choice")
	# Tell ECHO about the card, or lie.
	await scene("ai_card_ask", "", "5_card_choice")
	# Inside: someone answers ECHO on 108.0.
	world.set_zone("bunker")
	place(Chapter5Bunker.ORIGIN + Vector3(0, 0.1, -30), Chapter5Bunker.ORIGIN + Vector3(0, 1.5, -40))
	await scene("sec_2", "Received", "6_reply_108", "okafor")
	await scene("sec_2", "open the core himself", "7_reply_108b", "okafor")
	DialogueSystem.stop()
	RadioSystem.set_on(false)
	# Mira: the drawing and the personnel file.
	place(Chapter5Bunker.ORIGIN + Vector3(-8.5, 0.1, -27.2), Chapter5Bunker.ORIGIN + Vector3(-10.5, 1.2, -27.2))
	player.show_message(tr("A child's drawing taped above a bunk: a tower, a house, and a stick figure labeled 'DAD AT WORK'. On the back, in crayon: 'MIRA, AGE 9'."))
	await frames(30)
	await shot("8_drawing")
	get_tree().call_group("document_reader", "open_item", "doc_personnel_rowan")
	await frames(15)
	await shot("9_personnel_file")
	world.ui.close_all()
	# The core remembers your choices.
	for f in ["heard_lullaby", "told_echo_card", "echo_trusts", "core_door_open", "identity_revealed"]:
		GameState.set_flag(f)
	DialogueSystem.stop()
	place(Chapter5Bunker.ORIGIN + Vector3(0, 0.1, -43), Chapter5Bunker.ORIGIN + Vector3(0, 3, -53))
	# Entering the core starts the reveal; answer, then catch ECHO's callback lines.
	for i in 600:
		if DialogueSystem.is_waiting_choice():
			break
		await get_tree().process_frame
	DialogueSystem.choose(1)
	for pair: Array in [["song", "10_core_song"], ["truth about her card", "11_core_card"], ["kind to me", "12_core_kind"]]:
		for i in 3000:
			if _last_text.contains(pair[0]):
				break
			await get_tree().process_frame
		await frames(20)
		await shot(pair[1])
	DialogueSystem.stop()
	# The Truth ending: Mira comes back.
	EndingManager.play("truth")
	for i in 6000:
		var s := get_tree().current_scene
		if s and s.name == "Ending" and s._card_big.text.contains("Mira") and s._card_small.get_parent().modulate.a > 0.9:
			break
		await get_tree().process_frame
	await shot("13_truth_mira")
	Engine.time_scale = 1.0
	get_tree().quit()
