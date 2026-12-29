extends ModalPanel
## Escape menu: resume, save, load, settings, main menu, quit.

var _main: VBoxContainer
var _settings: SettingsPanel
var _slots: SaveSlotsPanel
var _status: Label


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(700, 0))
	var holder := VBoxContainer.new()
	panel.add_child(holder)

	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 4)
	holder.add_child(_main)
	_main.add_child(UITheme.label("PAUSED", 34, UITheme.TEXT, UITheme.title_font()))
	_status = UITheme.label("", 13, UITheme.GREEN_DIM, UITheme.mono_font())
	_main.add_child(_status)
	_main.add_child(UITheme.button("Resume", request_close))
	_main.add_child(UITheme.button("Save Game", func() -> void: _show_slots(true)))
	_main.add_child(UITheme.button("Load Game", func() -> void: _show_slots(false)))
	_main.add_child(UITheme.button("Settings", func() -> void: _show_page(_settings)))
	_main.add_child(UITheme.button("Main Menu", func() -> void: GameState.go_to_main_menu()))
	_main.add_child(UITheme.button("Quit to Desktop", func() -> void: get_tree().quit()))

	_settings = SettingsPanel.new()
	_settings.back_pressed.connect(func() -> void: _show_page(_main))
	holder.add_child(_settings)

	_slots = SaveSlotsPanel.new()
	_slots.back_pressed.connect(func() -> void: _show_page(_main))
	_slots.slot_chosen.connect(_on_slot)
	holder.add_child(_slots)
	_show_page(_main)


func on_open() -> void:
	_status.text = tr("Chapter %d — %s") % [GameState.chapter, tr(str(GameState.CHAPTER_TITLES.get(GameState.chapter, "")))] \
		+ "      " + tr(QuestSystem.current_text())
	_show_page(_main)


func handle_back() -> bool:
	if not _main.visible:
		_show_page(_main)
		return true
	return false


func _show_page(page: Control) -> void:
	_main.visible = page == _main
	_settings.visible = page == _settings
	_slots.visible = page == _slots


func _show_slots(saving: bool) -> void:
	_slots.saving = saving
	_slots.refresh()
	_show_page(_slots)


func _on_slot(slot: String) -> void:
	if _slots.saving:
		if SaveManager.save_game(slot):
			_status.text = tr("Saved to %s.") % slot
		_show_page(_main)
	else:
		SaveManager.load_game(slot)
