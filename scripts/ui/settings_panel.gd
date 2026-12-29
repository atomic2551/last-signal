class_name SettingsPanel
extends VBoxContainer
## Settings page shared by the main menu and the pause menu.

signal back_pressed


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UITheme.label("SETTINGS", 14, UITheme.GREEN_DIM, UITheme.mono_font()))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 30)
	grid.add_theme_constant_override("v_separation", 10)
	add_child(grid)

	_row_label(grid, "Language / Til")
	var lang := OptionButton.new()
	lang.custom_minimum_size = Vector2(260, 34)
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for n in SettingsManager.LANGUAGE_NAMES:
		lang.add_item(n)
	lang.select(SettingsManager.language_index())
	lang.item_selected.connect(func(i: int) -> void: SettingsManager.set_value("language", SettingsManager.LANGUAGES[i]))
	grid.add_child(lang)
	_add_option(grid, "Graphics quality", SettingsManager.QUALITY_NAMES, "graphics_quality")
	var res_names: Array[String] = []
	for r in SettingsManager.RESOLUTIONS:
		res_names.append("%d × %d" % [r.x, r.y])
	_add_option(grid, "Resolution", res_names, "resolution_index")
	_add_check(grid, "Fullscreen", "fullscreen")
	_add_slider(grid, "Master volume", "master_volume", 0.0, 1.0)
	_add_slider(grid, "Music volume", "music_volume", 0.0, 1.0)
	_add_slider(grid, "Effects volume", "sfx_volume", 0.0, 1.0)
	_add_slider(grid, "Radio & voice volume", "voice_volume", 0.0, 1.0)
	_add_slider(grid, "Mouse sensitivity", "mouse_sensitivity", 0.05, 1.0)
	_add_check(grid, "Subtitles", "subtitles")
	_add_check(grid, "Radio voice (offline text-to-speech)", "radio_tts")
	var back := UITheme.button("‹  Back", func() -> void: back_pressed.emit())
	add_child(back)


func _row_label(grid: GridContainer, text: String) -> void:
	var l := UITheme.label(text, 17, UITheme.TEXT, UITheme.body_font())
	l.custom_minimum_size = Vector2(300, 0)
	grid.add_child(l)


func _add_option(grid: GridContainer, text: String, names: Array[String], key: String) -> void:
	_row_label(grid, text)
	var ob := OptionButton.new()
	ob.custom_minimum_size = Vector2(260, 34)
	for n in names:
		ob.add_item(n)
	ob.select(int(SettingsManager.get_value(key)))
	ob.item_selected.connect(func(i: int) -> void: SettingsManager.set_value(key, i))
	grid.add_child(ob)


func _add_check(grid: GridContainer, text: String, key: String) -> void:
	_row_label(grid, text)
	var cb := CheckButton.new()
	cb.button_pressed = bool(SettingsManager.get_value(key))
	cb.toggled.connect(func(on: bool) -> void: SettingsManager.set_value(key, on))
	grid.add_child(cb)


func _add_slider(grid: GridContainer, text: String, key: String, min_v: float, max_v: float) -> void:
	_row_label(grid, text)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = 0.01
	s.value = float(SettingsManager.get_value(key))
	s.custom_minimum_size = Vector2(260, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(func(v: float) -> void: SettingsManager.set_value(key, v))
	grid.add_child(s)
