extends Node
## Headless playthrough of Chapter 1. Run:
##   godot --headless --path . res://tests/test_runner.tscn
## Exits with code 0 when every check passes.

var _failures: Array[String] = []
var _checks := 0


func _ready() -> void:
	# Survive the scene change triggered by new_game().
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("is_runner", true)
	if not has_meta("is_runner"):
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("  ok   ", label)
	else:
		print("  FAIL ", label)
		_failures.append(label)


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait_until(cond: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if cond.call():
			return true
		await get_tree().physics_frame
	return false


func find_interactable(root: Node, prompt: String) -> Node:
	for n in root.find_children("*", "StaticBody3D", true, false):
		if n is Interactable and (n as Interactable).prompt_text == prompt:
			return n
	return null


func teleport(player: Node3D, world: Node, x: float, z: float) -> void:
	var h: float = world.terrain.height_at(x, z)
	player.global_position = Vector3(x, h + 0.2, z)
	player.velocity = Vector3.ZERO


func _run() -> void:
	Engine.time_scale = 8.0
	print("== LAST SIGNAL chapter 1 test ==")
	SaveManager.delete_slot("auto")
	SaveManager.delete_slot("slot3")
	GameState.new_game()
	await frames(10)
	var world := get_tree().current_scene
	check(world != null and world.name == "Island", "world scene loaded")
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	check(player != null, "player spawned")
	await frames(60)
	var ground_h: float = world.terrain.height_at(player.global_position.x, player.global_position.z)
	check(player.is_on_floor() and absf(player.global_position.y - ground_h) < 0.6, "player standing on terrain (y=%.2f ground=%.2f)" % [player.global_position.y, ground_h])
	check(QuestSystem.current == "search_boat", "objective: search boat")

	world.ui.intro._finish()
	await frames(5)
	check(not GameState.is_input_blocked(), "input unblocked after intro")

	# Movement.
	var start := player.global_position
	Input.action_press("move_forward")
	await frames(60)
	Input.action_release("move_forward")
	check(player.global_position.distance_to(start) > 1.0, "player walks forward (%.2f m)" % player.global_position.distance_to(start))

	# Boat.
	var locker := find_interactable(world, "Open storage locker")
	check(locker != null, "boat locker exists")
	locker.interact(player)
	check(Inventory.has_item("flashlight") and Inventory.has_item("battery"), "locker gives flashlight + battery")
	var console := find_interactable(world, "Check boat radio")
	console.interact(player)
	check(QuestSystem.current == "find_help", "objective: find help")
	player.toggle_flashlight()
	check(player.flashlight_on, "flashlight on")
	var b0: float = player.battery
	await frames(120)
	check(player.battery < b0, "battery drains (%.1f -> %.1f)" % [b0, player.battery])

	# Radio crate.
	var radio := find_interactable(world, "Take portable radio")
	check(radio != null, "radio in supply crate")
	radio.interact(player)
	await frames(2)
	check(Inventory.has_item("radio"), "picked up radio")
	check(QuestSystem.current == "tune_radio", "objective: tune radio")
	check(SaveManager.has_slot("auto"), "autosave written at radio pickup")
	world.ui.close_all()
	await frames(2)
	check(not get_tree().paused, "document reader closed, game unpaused")

	# First transmission on 88.4.
	teleport(player, world, 1.0, 150.0)
	await frames(5)
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(88.4)
	var started := await wait_until(func() -> bool: return DialogueSystem.is_active(), 120)
	check(started, "88.4 transmission starts (clarity %.2f)" % RadioSystem.clarity)
	var got_choices := await wait_until(func() -> bool: return DialogueSystem.is_waiting_choice(), 3000)
	check(got_choices, "dialogue presents choices")
	DialogueSystem.choose(0)
	var instructed := await wait_until(func() -> bool: return GameState.has_flag("ai_instructed"), 4000)
	check(instructed, "AI gives instructions")
	check(QuestSystem.current == "go_north", "objective: go north")
	await frames(5)
	check(world.get_node_or_null("Chapter1Beach/FogGate") == null, "fog gate removed")

	# Disobey: visit the wreck, find the bottle, catch 96.2.
	var calls := [0]
	RadioSystem.incoming_call.connect(func(_f: float) -> void: calls[0] += 1)
	RadioSystem.set_on(false)
	await wait_until(func() -> bool: return not DialogueSystem.is_active(), 600)
	teleport(player, world, Chapter1Beach.WRECK_POS.x - 2.0, Chapter1Beach.WRECK_POS.z - 5.0)
	await frames(10)
	check(GameState.has_flag("visited_wreck"), "wreck visit flagged")
	check(calls[0] > 0, "AI calls after disobeying")
	var bottle := find_interactable(world, "Take bottle")
	bottle.interact(player)
	world.ui.close_all()
	check(GameState.has_flag("read_note_bottle"), "bottle note read")
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(96.2)
	var warned := await wait_until(func() -> bool: return Inventory.has_item("rec_warning_1"), 4000)
	check(warned, "96.2 hidden warning captured near wreck")
	RadioSystem.set_frequency(88.4)
	var nervous := await wait_until(func() -> bool: return "ai_nervous_bottle" in RadioSystem.played, 4000)
	check(nervous, "AI reacts nervously to the note")

	# Chapter end.
	RadioSystem.set_on(false)
	teleport(player, world, Chapter1Beach.CHAPTER_END.x, Chapter1Beach.CHAPTER_END.z)
	await frames(10)
	check(GameState.has_flag("chapter1_complete") and GameState.chapter == 2, "chapter 1 complete -> chapter 2")

	# Save / load round trip.
	check(SaveManager.save_game("slot3"), "manual save to slot3")
	var docs := GameState.documents_found.size()
	SaveManager.load_game("slot3")
	await frames(15)
	world = get_tree().current_scene
	player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	check(GameState.chapter == 2 and Inventory.has_item("radio"), "load restores chapter and inventory")
	check(GameState.documents_found.size() == docs, "load restores documents")
	check(find_interactable(world, "Open storage locker") == null, "collected locker stays empty after load")
	check(player.global_position.distance_to(Vector3(Chapter1Beach.CHAPTER_END.x, player.global_position.y, Chapter1Beach.CHAPTER_END.z)) < 3.0, "player position restored")

	SaveManager.delete_slot("slot3")
	print("== %d checks, %d failed ==" % [_checks, _failures.size()])
	Engine.time_scale = 1.0
	get_tree().quit(1 if _failures.size() > 0 else 0)
