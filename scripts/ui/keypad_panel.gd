extends ModalPanel
## Four-digit security keypad (Puzzle 2). Opened by GameUI.open_keypad(code, callback).

var _display: Label
var _status: Label
var _entry := ""
var _code := ""
var _on_success: Callable


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(340, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UITheme.label("KESTREL SECURITY  //  BUNKER A", 13, UITheme.GREEN_DIM, UITheme.mono_font()))
	_display = UITheme.label("____", 46, UITheme.GREEN, UITheme.mono_font())
	_display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_display)
	_status = UITheme.label("ENTER CODE", 13, UITheme.TEXT_DIM, UITheme.mono_font())
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_status)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for key: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "C", "0", "OK"]:
		var b := Button.new()
		b.text = key
		b.custom_minimum_size = Vector2(90, 54)
		b.add_theme_font_override("font", UITheme.mono_font())
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.08, 0.11, 0.09)
		style.border_color = UITheme.GREEN_DIM
		style.set_border_width_all(1)
		b.add_theme_stylebox_override("normal", style)
		b.pressed.connect(_press.bind(key))
		grid.add_child(b)
	v.add_child(UITheme.label("[Esc] back      keys 0-9, Enter, Backspace", 11, UITheme.TEXT_DIM, UITheme.mono_font()))


func setup(code: String, on_success: Callable) -> void:
	_code = code
	_on_success = on_success
	_entry = ""
	_refresh("ENTER CODE", UITheme.TEXT_DIM)


func _press(key: String) -> void:
	AudioManager.play_sfx("tick", -2.0)
	match key:
		"C":
			_entry = ""
			_refresh("ENTER CODE", UITheme.TEXT_DIM)
		"OK":
			_submit()
		_:
			if _entry.length() < 4:
				_entry += key
				_refresh("ENTER CODE", UITheme.TEXT_DIM)


func _submit() -> void:
	if _entry == _code:
		_refresh("ACCESS GRANTED", UITheme.GREEN)
		AudioManager.play_sfx("lock")
		var cb := _on_success
		get_tree().create_timer(0.6, true).timeout.connect(func() -> void:
			request_close()
			if cb.is_valid():
				cb.call())
	else:
		_refresh("ACCESS DENIED", Color(0.9, 0.35, 0.3))
		AudioManager.play_sfx("drop")
		GameState.set_flag("keypad_attempts", int(GameState.get_flag("keypad_attempts", 0)) + 1)
		_entry = ""


func _refresh(status: String, color: Color) -> void:
	_display.text = _entry + "_".repeat(4 - _entry.length())
	_status.text = status
	_status.add_theme_color_override("font_color", color)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.keycode >= KEY_0 and k.keycode <= KEY_9:
		_press(str(k.keycode - KEY_0))
	elif k.keycode >= KEY_KP_0 and k.keycode <= KEY_KP_9:
		_press(str(k.keycode - KEY_KP_0))
	elif k.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		_press("OK")
	elif k.keycode == KEY_BACKSPACE:
		_entry = _entry.left(maxi(0, _entry.length() - 1))
		_refresh("ENTER CODE", UITheme.TEXT_DIM)
	else:
		return
	get_viewport().set_input_as_handled()
