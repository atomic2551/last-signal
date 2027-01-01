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
const KEYPAD := preload("res://scripts/ui/keypad_panel.gd")
const POWER := preload("res://scripts/ui/power_panel.gd")
const CONFIRM := preload("res://scripts/ui/confirm_panel.gd")

# Untyped on purpose: these scripts have no class_name, members are accessed dynamically.
var hud
var radio_panel
var inventory
var reader
var map_panel
var pause_menu
var intro
var keypad
var power
var confirm
var _stack: Array[ModalPanel] = []
var _fade_rect: ColorRect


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
	keypad = KEYPAD.new()
	power = POWER.new()
	confirm = CONFIRM.new()
	add_to_group("game_ui")
	for p: ModalPanel in [inventory, map_panel, reader, keypad, power, confirm, pause_menu]:
		add_child(p)
		p.close_requested.connect(close_panel)
	reader.open_requested.connect(open_panel)
	_fade_rect = ColorRect.new()
	_fade_rect.color = Color.BLACK
	_fade_rect.modulate.a = 0.0
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro = INTRO.new()
	add_child(intro)
	add_child(_fade_rect)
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
		hud.show_objective(QuestSystem.current_text())
		hud.show_controls()
		hud.show_message("Your boat is right in front of you. Walk up to it and look for supplies."))


func open_keypad(code: String, on_success: Callable) -> void:
	keypad.setup(code, on_success)
	open_panel(keypad)


func open_power() -> void:
	open_panel(power)


func open_confirm(title: String, body: String, confirm_text: String, callback: Callable, enabled: bool = true) -> void:
	confirm.setup(title, body, confirm_text, callback, enabled)
	open_panel(confirm)


## Fades the screen to `alpha` over `time` seconds. Await the returned signal.
func fade(alpha: float, time: float) -> Signal:
	var tw := create_tween()
	tw.tween_property(_fade_rect, "modulate:a", alpha, time)
	return tw.finished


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
			# Escape pauses; it no longer switches the radio off mid-transmission.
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
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and _stack.is_empty() and not intro.visible and not has_meta("no_autopause") \
			and get_tree().current_scene and get_tree().current_scene.name == "Island":
		open_panel(pause_menu)
