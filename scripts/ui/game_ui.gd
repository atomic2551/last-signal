extends CanvasLayer
## In-game UI root. Owns the HUD, radio panel and modal panels, and routes
## Escape / I / M. While a modal panel is open the tree is paused and the mouse is free.

const HUD := preload("res://scripts/ui/hud.gd")
const RADIO_PANEL := preload("res://scripts/ui/radio_panel.gd")
const INVENTORY := preload("res://scripts/ui/inventory_panel.gd")
const READER := preload("res://scripts/ui/document_reader.gd")
const MAP := preload("res://scripts/ui/map_panel.gd")
const PAUSE := preload("res://scripts/ui/pause_menu.gd")
const INTRO := preload("res://scripts/ui/intro_cinematic.gd")

# Untyped on purpose: these scripts have no class_name, members are accessed dynamically.
var hud
var radio_panel
var inventory
var reader
var map_panel
var pause_menu
var intro
var _stack: Array[ModalPanel] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	hud = HUD.new()
	add_child(hud)
	radio_panel = RADIO_PANEL.new()
	add_child(radio_panel)
	inventory = INVENTORY.new()
	map_panel = MAP.new()
	reader = READER.new()
	pause_menu = PAUSE.new()
	for p: ModalPanel in [inventory, map_panel, reader, pause_menu]:
		add_child(p)
		p.close_requested.connect(close_panel)
	reader.open_requested.connect(open_panel)
	intro = INTRO.new()
	add_child(intro)
	intro.finished.connect(_on_intro_finished)


func bind_player(player: Node) -> void:
	hud.bind_player(player)
	inventory.player = player
	map_panel.player = player
	map_panel.terrain = get_parent().get("terrain")


func play_intro() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	intro.play()


func _on_intro_finished() -> void:
	AudioManager.silence(3.0)
	get_tree().create_timer(2.0).timeout.connect(func() -> void:
		hud.show_chapter_card(1)
		hud.show_objective(QuestSystem.current_text()))


func show_loaded(objective: String) -> void:
	hud.show_message("Game loaded.")
	hud.show_objective(objective)


# --- Modal stack --------------------------------------------------------------------

func open_panel(panel: ModalPanel) -> void:
	if panel in _stack:
		return
	if _stack.is_empty():
		get_tree().paused = true
		GameState.push_ui_block()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_stack.back().visible = false
	_stack.append(panel)
	panel.visible = true
	panel.on_open()


func close_panel(panel: ModalPanel) -> void:
	if panel not in _stack:
		return
	_stack.erase(panel)
	panel.visible = false
	if _stack.is_empty():
		get_tree().paused = false
		GameState.pop_ui_block()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_stack.back().visible = true
		_stack.back().on_open()


func close_all() -> void:
	while not _stack.is_empty():
		close_panel(_stack.back())


func _unhandled_input(event: InputEvent) -> void:
	if intro.visible and GameState.is_input_blocked() and _stack.is_empty():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if _stack.is_empty():
			if RadioSystem.is_on:
				RadioSystem.set_on(false)
			else:
				open_panel(pause_menu)
		elif not _stack.back().handle_back():
			close_panel(_stack.back())
	elif event.is_action_pressed("inventory"):
		get_viewport().set_input_as_handled()
		_toggle(inventory)
	elif event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()
		_toggle(map_panel)


func _toggle(panel: ModalPanel) -> void:
	if not _stack.is_empty() and _stack.back() == panel:
		close_panel(panel)
	elif _stack.is_empty():
		open_panel(panel)


func _notification(what: int) -> void:
	# Pause automatically when the window loses focus.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _stack.is_empty() and not intro.visible \
			and get_tree().current_scene and get_tree().current_scene.name == "Island":
		open_panel(pause_menu)
