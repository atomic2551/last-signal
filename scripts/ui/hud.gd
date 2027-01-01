extends Control
## Minimal in-game HUD: crosshair, interaction prompt, objective, messages,
## subtitles, dialogue choices, battery/stamina, incoming calls and chapter cards.

var _crosshair: ColorRect
var _prompt: Label
var _objective_box: VBoxContainer
var _objective_label: Label
var _messages: VBoxContainer
var _subtitle: Label
var _speaker: Label
var _subtitle_box: VBoxContainer
var _choices: VBoxContainer
var _battery: Label
var _stamina: ProgressBar
var _call: Label
var _card: VBoxContainer
var _card_small: Label
var _card_big: Label
var _saving: Label
var _objective_tween: Tween
var _subtitle_timer := 0.0
var _battery_timer := 0.0
var _call_timer := 0.0
var _player: Node
var _compass: Control


func _ready() -> void:
	add_to_group("hud")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UITheme.get_theme()
	_build()
	QuestSystem.objective_changed.connect(func(_id: String, text: String) -> void: show_objective(text))
	DialogueSystem.line_shown.connect(_on_line)
	DialogueSystem.choices_shown.connect(_on_choices)
	DialogueSystem.choices_cleared.connect(_clear_choices)
	DialogueSystem.dialogue_finished.connect(func(_id: String) -> void: _subtitle_timer = minf(_subtitle_timer, 1.5))
	DialogueSystem.dialogue_interrupted.connect(func(_id: String) -> void: _show_subtitle("", "— signal lost —", 1.5))
	RadioSystem.incoming_call.connect(_on_call)
	RadioSystem.radio_toggled.connect(func(on: bool) -> void:
		if on:
			_call_timer = 0.0)
	SaveManager.saved.connect(func(_slot: String) -> void: _flash_saving())


func _build() -> void:
	_crosshair = ColorRect.new()
	_crosshair.color = Color(1, 1, 1, 0.35)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_crosshair.offset_left = -2
	_crosshair.offset_top = -2
	_crosshair.offset_right = 2
	_crosshair.offset_bottom = 2
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_crosshair)

	_prompt = UITheme.label("", 18, UITheme.TEXT, UITheme.mono_font())
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_prompt.offset_top = 26
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)

	_compass = preload("res://scripts/ui/compass.gd").new()
	add_child(_compass)

	_objective_box = VBoxContainer.new()
	_objective_box.position = Vector2(36, 68)
	_objective_box.modulate.a = 0.0
	add_child(_objective_box)
	_objective_box.add_child(UITheme.label("OBJECTIVE", 12, UITheme.GREEN_DIM, UITheme.mono_font()))
	_objective_label = UITheme.label("", 19, UITheme.TEXT, UITheme.title_font())
	_objective_box.add_child(_objective_label)

	_messages = VBoxContainer.new()
	_messages.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_messages.offset_top = 132
	_messages.offset_left = -380
	_messages.offset_right = 380
	_messages.alignment = BoxContainer.ALIGNMENT_BEGIN
	add_child(_messages)

	_subtitle_box = VBoxContainer.new()
	_subtitle_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_subtitle_box.offset_top = -330
	_subtitle_box.offset_bottom = -212
	_subtitle_box.offset_left = -330
	_subtitle_box.offset_right = 330
	_subtitle_box.alignment = BoxContainer.ALIGNMENT_END
	add_child(_subtitle_box)
	_speaker = UITheme.label("", 14, UITheme.GREEN, UITheme.mono_font())
	_speaker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_box.add_child(_speaker)
	_subtitle = UITheme.label("", 22, Color(0.92, 0.95, 0.92), UITheme.body_font())
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_subtitle.add_theme_constant_override("outline_size", 6)
	_subtitle_box.add_child(_subtitle)

	_choices = VBoxContainer.new()
	_choices.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	# Above the subtitles and the radio panel, so every answer stays visible.
	_choices.offset_top = -150
	_choices.offset_left = -260
	_choices.offset_right = 260
	add_child(_choices)

	_battery = UITheme.label("", 15, UITheme.GREEN_DIM, UITheme.mono_font())
	_battery.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_battery.offset_left = -220
	_battery.offset_top = -50
	_battery.offset_right = -30
	_battery.offset_bottom = -24
	_battery.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_battery.modulate.a = 0.0
	add_child(_battery)

	_stamina = ProgressBar.new()
	_stamina.show_percentage = false
	_stamina.max_value = 100.0
	_stamina.value = 100.0
	_stamina.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_stamina.offset_left = -80
	_stamina.offset_right = 80
	_stamina.offset_top = -14
	_stamina.offset_bottom = -10
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(1, 1, 1, 0.08)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color(0.8, 0.85, 0.8, 0.5)
	_stamina.add_theme_stylebox_override("background", sb_bg)
	_stamina.add_theme_stylebox_override("fill", sb_fill)
	_stamina.visible = false
	add_child(_stamina)

	_call = UITheme.label("", 16, UITheme.GREEN, UITheme.mono_font())
	_call.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_call.offset_left = -420
	_call.offset_right = -30
	_call.offset_top = 30
	_call.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_call)

	_card = VBoxContainer.new()
	_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_card.offset_left = -500
	_card.offset_right = 500
	_card.offset_top = -120
	_card.offset_bottom = -20
	_card.modulate.a = 0.0
	add_child(_card)
	_card_small = UITheme.label("", 16, UITheme.GREEN_DIM, UITheme.mono_font())
	_card_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_small)
	_card_big = UITheme.label("", 46, UITheme.TEXT, UITheme.title_font())
	_card_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_card_big)

	_saving = UITheme.label("◌  saving", 13, UITheme.GREEN_DIM, UITheme.mono_font())
	_saving.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_saving.offset_left = 30
	_saving.offset_top = -44
	_saving.modulate.a = 0.0
	add_child(_saving)


func bind_player(p: Node) -> void:
	_player = p
	_compass.player = p
	p.prompt_changed.connect(func(text: String) -> void: _prompt.text = text)
	p.message.connect(show_message)
	p.battery_changed.connect(_on_battery)
	p.flashlight_toggled.connect(func(_on: bool) -> void: _on_battery(p.battery))
	p.stamina_changed.connect(func(v: float) -> void:
		_stamina.value = v
		_stamina.visible = v < 99.0)


# --- Messages and objective ------------------------------------------------------

func show_message(text: String) -> void:
	for child in _messages.get_children():
		if child is Label and (child as Label).text == text:
			return
	var l := UITheme.label(text, 17, UITheme.TEXT, UITheme.body_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	_messages.add_child(l)
	while _messages.get_child_count() > 3:
		_messages.get_child(0).queue_free()
		_messages.remove_child(_messages.get_child(0))
	var tw := l.create_tween()
	tw.tween_interval(3.5 + text.length() * 0.03)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func show_objective(text: String) -> void:
	if text == "":
		return
	_objective_label.text = text
	if _objective_tween:
		_objective_tween.kill()
	_objective_tween = create_tween()
	_objective_tween.tween_property(_objective_box, "modulate:a", 1.0, 0.6)
	_objective_tween.tween_interval(7.0)
	_objective_tween.tween_property(_objective_box, "modulate:a", 0.0, 1.5)


const CONTROLS := [
	["W A S D", "Walk"], ["Mouse", "Look around"], ["Shift", "Run"], ["Ctrl", "Crouch"],
	["E", "Interact / pick up"], ["F", "Flashlight"], ["R", "Radio"], ["I", "Inventory"],
	["M", "Map"], ["Esc", "Pause"],
]


## Short controls card at the start of a new game, so the first minutes are clear.
func show_controls() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	panel.offset_left = -290
	panel.offset_right = -24
	panel.offset_top = -190
	panel.offset_bottom = 190
	add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	panel.add_child(v)
	v.add_child(UITheme.label("CONTROLS", 13, UITheme.GREEN_DIM, UITheme.mono_font()))
	for row: Array in CONTROLS:
		var h := HBoxContainer.new()
		var key := UITheme.label(str(row[0]), 16, UITheme.GREEN, UITheme.mono_font())
		key.custom_minimum_size = Vector2(104, 0)
		h.add_child(key)
		h.add_child(UITheme.label(str(row[1]), 16, UITheme.TEXT, UITheme.body_font()))
		v.add_child(h)
	var tip := UITheme.label("Look at objects: a prompt appears.", 13, UITheme.TEXT_DIM, UITheme.body_font())
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.custom_minimum_size = Vector2(260, 0)
	v.add_child(tip)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.8)
	tw.tween_interval(16.0)
	tw.tween_property(panel, "modulate:a", 0.0, 1.5)
	tw.tween_callback(panel.queue_free)


func show_chapter_card(chapter: int) -> void:
	_card_small.text = tr("CHAPTER %d") % chapter
	_card_big.text = str(GameState.CHAPTER_TITLES.get(chapter, ""))
	_play_card(4.0)


func show_chapter_complete(chapter: int) -> void:
	_card_small.text = tr("CHAPTER %d COMPLETE") % chapter
	_card_big.text = tr("Next: %s") % tr(str(GameState.CHAPTER_TITLES.get(chapter + 1, "")))
	AudioManager.silence(4.0)
	_play_card(5.0)


func _play_card(hold: float) -> void:
	var tw := create_tween()
	tw.tween_property(_card, "modulate:a", 1.0, 1.2)
	tw.tween_interval(hold)
	tw.tween_property(_card, "modulate:a", 0.0, 1.5)


func _flash_saving() -> void:
	var tw := create_tween()
	tw.tween_property(_saving, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.2)
	tw.tween_property(_saving, "modulate:a", 0.0, 0.6)


# --- Dialogue --------------------------------------------------------------------

func _on_line(speaker: String, text: String, duration: float) -> void:
	_show_subtitle(speaker, text, duration + 0.5)


func _show_subtitle(speaker: String, text: String, duration: float) -> void:
	if not SettingsManager.data.get("subtitles", true) and speaker != "":
		return
	_speaker.text = speaker
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35) if speaker.begins_with("DISTORTED") else UITheme.GREEN)
	_subtitle.text = text
	_subtitle_timer = duration
	_subtitle_box.modulate.a = 1.0


## Used by the inventory to play back recordings without the radio.
func play_transcript(speaker: String, text: String) -> void:
	_show_subtitle(speaker, text, 3.0 + text.length() * 0.06)


func _on_choices(choices: Array) -> void:
	_clear_choices()
	for i in choices.size():
		var c: Dictionary = choices[i]
		var l := UITheme.label("%d   %s" % [i + 1, tr(str(c.get("text", "")))], 20, UITheme.GREEN, UITheme.mono_font())
		_choices.add_child(l)
	var hint := UITheme.label(tr("press 1–%d to answer") % choices.size(), 12, UITheme.TEXT_DIM, UITheme.mono_font())
	_choices.add_child(hint)


func _clear_choices() -> void:
	for c in _choices.get_children():
		c.queue_free()


func _on_call(freq: float) -> void:
	_call.text = tr("◉  INCOMING SIGNAL  %.1f MHz   [R]") % freq
	_call_timer = 14.0


func _on_battery(value: float) -> void:
	var blocks := int(ceil(value / 25.0))
	_battery.text = "▮".repeat(blocks) + "▯".repeat(4 - blocks) + "  %d%%" % int(value)
	_battery.add_theme_color_override("font_color", Color(0.9, 0.4, 0.3) if value < 15.0 else UITheme.GREEN_DIM)
	_battery_timer = 3.0


func _process(delta: float) -> void:
	# Keep the current line on screen while its voice is still speaking.
	if not (DialogueSystem.is_active() and not DialogueSystem.is_waiting_choice() and AudioManager.is_voice_speaking()):
		_subtitle_timer -= delta
	if _subtitle_timer <= 0.0 and _subtitle_box.modulate.a > 0.0:
		_subtitle_box.modulate.a = maxf(0.0, _subtitle_box.modulate.a - delta * 2.0)
	_call_timer -= delta
	_call.visible = _call_timer > 0.0 and fmod(_call_timer, 1.0) > 0.35
	_battery_timer -= delta
	var show_battery := _battery_timer > 0.0
	if _player and _player.flashlight_on and _player.battery < 25.0:
		show_battery = true
	_battery.modulate.a = move_toward(_battery.modulate.a, 1.0 if show_battery else 0.0, delta * 2.0)
	_crosshair.color.a = 0.8 if _prompt.text != "" else 0.3
