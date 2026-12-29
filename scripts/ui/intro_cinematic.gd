extends Control
## Opening sequence: title cards over black, the first intercepted transmission, then fade in.

signal finished

const CARDS := [
	["", "2037"],
	["", "Twelve years ago, Kestrel Research Station went silent."],
	["", "Three days ago, a voice was detected on 88.4 MHz."],
	["INTERCEPTED — 88.4 MHz", "\"Can anyone hear me? Please hurry. I'm still here.\""],
	["", "You were sent to find its source."],
	["", "Two hundred meters from shore, your engine died.\nThe fog came in before you could call back."],
]

var _bg: ColorRect
var _small: Label
var _big: Label
var _skip: Label
var _tween: Tween
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = Color.BLACK
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var center := VBoxContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left = -520
	center.offset_right = 520
	center.offset_top = -80
	center.offset_bottom = 80
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(center)
	_small = UITheme.label("", 14, UITheme.GREEN, UITheme.mono_font())
	_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_small)
	_big = UITheme.label("", 30, UITheme.TEXT, UITheme.title_font())
	_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center.add_child(_big)
	_skip = UITheme.label("[Space]  skip", 12, UITheme.TEXT_DIM, UITheme.mono_font())
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.offset_left = -160
	_skip.offset_top = -40
	add_child(_skip)
	visible = false


func play() -> void:
	visible = true
	_done = false
	_bg.modulate.a = 1.0
	GameState.push_ui_block()
	_tween = create_tween()
	for card: Array in CARDS:
		var is_signal: bool = card[0] != ""
		_tween.tween_callback(_set_card.bind(card[0], card[1], is_signal))
		_tween.tween_property(_big, "modulate:a", 1.0, 1.0).from(0.0)
		_tween.parallel().tween_property(_small, "modulate:a", 1.0, 1.0).from(0.0)
		_tween.tween_interval(2.4 + str(card[1]).length() * 0.03 + (2.0 if is_signal else 0.0))
		_tween.tween_property(_big, "modulate:a", 0.0, 0.8)
		_tween.parallel().tween_property(_small, "modulate:a", 0.0, 0.8)
		_tween.tween_callback(func() -> void: AudioManager.set_radio_active(false))
	_tween.tween_callback(func() -> void: AudioManager.play_sfx("engine_fail", -4.0))
	_tween.tween_interval(1.5)
	_tween.tween_callback(_finish)


func _set_card(small: String, big: String, is_signal: bool) -> void:
	_small.text = small
	_big.text = big
	if is_signal:
		AudioManager.set_radio_active(true)
		AudioManager.set_radio_clarity(0.55)
		AudioManager.speak("Can anyone hear me? Please hurry. I'm still here.", "ai")


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _done:
		return
	if event.is_action_pressed("skip") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		AudioManager.stop_voice()
		AudioManager.set_radio_active(false)
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _tween:
		_tween.kill()
	_small.text = ""
	_big.text = ""
	_skip.visible = false
	GameState.pop_ui_block()
	GameState.set_flag("intro_done")
	var tw := create_tween()
	tw.tween_property(_bg, "modulate:a", 0.0, 3.0)
	tw.tween_callback(func() -> void: visible = false)
	finished.emit()
