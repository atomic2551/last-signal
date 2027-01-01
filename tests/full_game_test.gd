extends Node
## Headless playthrough of the whole game, chapters 1-6, puzzles and the secret ending.
##   godot --headless --path . res://tests/full_game_runner.tscn

var _failures: Array[String] = []
var _checks := 0
var world: Node
var player: CharacterBody3D


func _ready() -> void:
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("is_runner", true)
	if not has_meta("is_runner"):
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	_checks += 1
	print("  ok   " if cond else "  FAIL ", label)
	if not cond:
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


func find(prompt_start: String) -> Interactable:
	for n in world.find_children("*", "StaticBody3D", true, false):
		if n is Interactable and (n as Interactable).source_prompt().begins_with(prompt_start) and (n as Interactable).enabled:
			return n
	return null


func use(prompt_start: String) -> bool:
	var it := find(prompt_start)
	if it == null:
		print("       (missing interactable: %s)" % prompt_start)
		return false
	it.interact(player)
	return true


func go(x: float, z: float) -> void:
	player.global_position = Vector3(x, world.terrain.height_at(x, z) + 0.3, z)
	player.velocity = Vector3.ZERO
	await frames(4)


func go_local(local: Vector3) -> void:
	player.global_position = Chapter5Bunker.ORIGIN + local + Vector3(0, 0.2, 0)
	player.velocity = Vector3.ZERO
	await frames(4)


func listen(freq: float, done: Callable, label: String) -> void:
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(freq)
	var ok := await wait_until(func() -> bool:
		if DialogueSystem.is_waiting_choice():
			DialogueSystem.choose(0)
		return done.call(), 6000)
	check(ok, label)
	await wait_until(func() -> bool: return not DialogueSystem.is_active(), 3000)
	RadioSystem.set_on(false)


func close_ui() -> void:
	world.ui.close_all()
	await frames(2)


func _run() -> void:
	Engine.time_scale = 10.0
	print("== LAST SIGNAL full game test ==")
	# Play the whole game in Uzbek so every translated format string runs (not saved to settings).
	SettingsManager.data["language"] = "uz"
	SettingsManager.apply_language()
	check(tr("New Game") == "Yangi o‘yin", "Uzbek translation active")
	GameState.new_game()
	await frames(10)
	world = get_tree().current_scene
	player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	world.ui.intro._finish()
	await frames(5)

	# --- Chapter 1 (condensed) ---
	use("Open storage locker")
	use("Take portable radio")
	await close_ui()
	await go(1.0, 150.0)
	await listen(88.4, func() -> bool: return GameState.has_flag("ai_instructed"), "ch1: first transmission and instructions")
	await go(Chapter1Beach.BOTTLE_POS.x, Chapter1Beach.BOTTLE_POS.z + 1.0)
	use("Take bottle")
	await close_ui()
	await go(Chapter1Beach.WRECK_POS.x - 3.0, Chapter1Beach.WRECK_POS.z - 3.5)
	use("Read logbook")
	await close_ui()
	await listen(96.2, func() -> bool: return Inventory.has_item("rec_warning_1"), "ch1: 96.2 warning near the wreck")
	await wait_until(func() -> bool: return not DialogueSystem.is_active(), 3000)
	await go(0.0, 106.0)
	check(GameState.chapter == 2, "ch1 -> ch2 at the forest edge")

	# --- Chapter 2: camp, cabin, mast ---
	await go(Chapter2Forest.CAMP.x + 1.5, Chapter2Forest.CAMP.z + 1.5)
	check(use("Read survey log"), "camp: survey log")
	await close_ui()
	use("Take key ring")
	use("Take fuse")
	check(Inventory.has_item("key_cabin") and Inventory.count_of("fuse") == 1, "camp: key and first fuse")
	await go(Chapter2Forest.CABIN.x, Chapter2Forest.CABIN.z + 4.5)
	check(use("Open door"), "cabin door opens with the key")
	await frames(30)
	check(GameState.has_flag("cabin_unlocked"), "cabin unlocked")
	player.global_position = world.chapter2.cabin_root.global_position + Vector3(0, 0.3, -0.5)
	await frames(6)
	check(GameState.chapter == 3, "entering the cabin starts chapter 3")
	use("Search drawer")
	use("Read start-up card")
	await close_ui()
	use("Lift the mattress")
	await close_ui()
	use("Read calendar")
	await close_ui()
	check(Inventory.count_of("fuse") == 2 and Inventory.has_item("photo_team"), "cabin: fuse, manual, hidden photo")
	await go(Chapter2Forest.MAST.x, Chapter2Forest.MAST.z + 1.5)
	use("Open mast box")
	check(Inventory.count_of("fuse") == 3, "mast: third fuse")

	# --- Chapter 3: generator puzzle ---
	await go(Chapter3Power.SHED.x + 2.0, Chapter3Power.SHED.z)
	for i in 3:
		use("Insert fuse")
	check(int(GameState.get_flag("fuses_inserted", 0)) == 3, "three fuses seated")
	use("Close RED breaker")
	check(GameState.has_flag("generator_tripped") and not GameState.has_flag("power_restored"), "wrong breaker order trips the bus")
	use("Close GREEN breaker")
	use("Close RED breaker")
	use("Close BLUE breaker")
	check(GameState.has_flag("power_restored"), "GREEN-RED-BLUE restores power")
	await frames(240)
	var lit := 0
	for l in get_tree().get_nodes_in_group("powered_light"):
		if (l as Light3D).light_energy > 0.1:
			lit += 1
	check(lit >= 4, "powered lamps switched on (%d)" % lit)

	# --- Chapter 4: tower and the hidden frequency ---
	await go(Chapter3Power.HUT.x, Chapter3Power.HUT.z + 3.5)
	player.global_position = world.chapter3.get_node("TowerHut").global_position + Vector3(0, 0.3, 0.3)
	await frames(4)
	check(use("Use uplink console"), "uplink console")
	check(GameState.has_flag("tower_active") and GameState.chapter == 4, "tower active, chapter 4")
	use("Take notebook page")
	await close_ui()
	use("Read sticky note")
	await close_ui()
	await listen(91.7, func() -> bool: return "arch_1" in RadioSystem.played, "91.7 archive loop plays")
	await listen(96.2, func() -> bool: return GameState.has_flag("heard_relay"), "96.2 relay (hidden warning) found")
	check(Inventory.has_item("rec_okafor_relay") and QuestSystem.current == "get_card", "relay recording and next objective")
	await listen(88.4, func() -> bool: return GameState.has_flag("knows_ai"), "ECHO confrontation")
	check(GameState.has_flag("echo_slip_tag") and GameState.has_flag("heard_lullaby") and GameState.has_flag("kind_to_echo"), "receiver hint and the lullaby (kind answer)")
	await listen(88.4, func() -> bool: return GameState.has_flag("told_echo_card"), "ECHO asks about the card (told the truth)")
	await go(-18.0, 134.0)
	use("Examine stone cairn")
	check(Inventory.has_item("card_bunker"), "access card from the cairn")

	# --- Chapter 5: bunker ---
	await go(Chapter5Bunker.ENTRANCE.x, Chapter5Bunker.ENTRANCE.z + 2.5)
	use("Use keypad")
	await frames(2)
	for d in "1234":
		world.ui.keypad._press(d)
	world.ui.keypad._press("OK")
	check(not GameState.has_flag("bunker_open"), "wrong code rejected")
	for d in Chapter5Bunker.DOOR_CODE:
		world.ui.keypad._press(d)
	world.ui.keypad._press("OK")
	await wait_until(func() -> bool: return GameState.has_flag("bunker_open"), 200)
	check(GameState.has_flag("bunker_open"), "code 1703 opens the bunker")
	await frames(60)
	check(use("Descend into the bunker"), "descend interactable")
	await wait_until(func() -> bool: return world.zone == "bunker" and not player.frozen, 600)
	check(world.zone == "bunker" and GameState.chapter == 5, "inside the facility, chapter 5")
	await wait_until(func() -> bool: return not DialogueSystem.is_active(), 3000)
	await go_local(Vector3(-7.5, 0, -9.0))
	use("Read proposal")
	await close_ui()
	await go_local(Vector3(7.0, 0, -15.5))
	use("Read memo")
	await close_ui()
	GameState.set_flag("power_alloc", {"lights": true, "ventilation": false, "archive": true, "door": false})
	await go_local(Vector3(-11.5, 0, -14.6))
	use("Use archive terminal")
	await close_ui()
	check(Inventory.has_item("doc_lethe_protocol"), "archive power -> LETHE protocol")
	await go_local(Vector3(-3.2, 0, -32.0))
	use("Open locker: ROWAN")
	await close_ui()
	check(Inventory.has_item("doc_personnel_rowan"), "personnel file found")
	await go_local(Vector3(0, 0, -36.0))
	await listen(108.0, func() -> bool: return Inventory.has_item("rec_secret_108"), "108.0 secret transmission")
	await listen(108.0, func() -> bool: return GameState.has_flag("heard_reply"), "someone answers ECHO on 108.0")
	await go_local(Vector3(1.0, 0, -38.0))
	GameState.set_flag("power_alloc", {"lights": true, "ventilation": false, "archive": false, "door": true})
	use("Open core blast door")
	check(not GameState.has_flag("core_door_open"), "interlock holds without ventilation")
	GameState.set_flag("power_alloc", {"lights": false, "ventilation": true, "archive": false, "door": true})
	use("Open core blast door")
	check(GameState.has_flag("core_door_open"), "door opens with door + ventilation")
	await wait_until(func() -> bool: return not DialogueSystem.is_active(), 3000)

	# --- Chapter 6: the core ---
	await go_local(Vector3(0, 0, -43.0))
	await wait_until(func() -> bool:
		if DialogueSystem.is_waiting_choice():
			DialogueSystem.choose(1)
		return GameState.has_flag("identity_revealed"), 6000)
	check(GameState.chapter == 6 and GameState.has_flag("identity_revealed"), "core reveal, chapter 6")
	check(AudioManager.music_context_name() == "finale", "main theme returns for the finale")
	check(GameState.has_flag("echo_trusts"), "ECHO remembers the player's kindness (trust %d)" % GameState.ai_trust)
	check(Chapter5Bunker.hidden_found() == Chapter5Bunker.TOTAL_HIDDEN, "all hidden records: %d / %d (%s)" % [Chapter5Bunker.hidden_found(), Chapter5Bunker.TOTAL_HIDDEN, str(GameState.documents_found)])
	check(SaveManager.save_game("slot3"), "save inside the core")
	await go_local(Vector3(4.0, 0, -45.5))
	use("Use LETHE REVERSAL console")
	await frames(2)
	check(not world.ui.confirm._confirm.disabled, "secret ending unlocked")
	world.ui.confirm._on_confirm()
	await frames(30)
	var ending := get_tree().current_scene
	check(ending != null and ending.name == "Ending" and ending.ending == "truth", "truth ending cinematic running")
	var reached_menu := await wait_until(func() -> bool:
		var s := get_tree().current_scene
		if s and s.name == "Ending":
			s._skip = true
		return s != null and s.name == "MainMenu", 4000)
	check(reached_menu, "ending -> credits -> teaser -> main menu")

	# Load the core save and check the other two endings start.
	for id in ["escape", "transmission"]:
		SaveManager.load_game("slot3")
		await frames(15)
		world = get_tree().current_scene
		check(world.zone == "bunker", "save restored inside the facility")
		EndingManager.play(id)
		await frames(40)
		var s := get_tree().current_scene
		check(s != null and s.name == "Ending" and s.ending == id, "%s ending cinematic running" % id)
		await frames(120)
	SaveManager.delete_slot("slot3")
	print("== %d checks, %d failed ==" % [_checks, _failures.size()])
	Engine.time_scale = 1.0
	get_tree().quit(1 if _failures.size() > 0 else 0)
