extends PanelContainer
## On-screen portable radio: frequency readout, dial, signal meter and oscilloscope.
## Tune with the mouse wheel or arrow keys while it is open; the player can keep walking.

const REPEAT_DELAY := 0.3
const REPEAT_RATE := 0.06

var _freq_label: Label
var _station_label: Label
var _dial: Control
var _scope: Control
var _meter: Control
var _hold_time := 0.0
var _repeat_timer := 0.0
var _strength := 0.0
var _clarity := 0.0
var _scope_phase := 0.0


func _ready() -> void:
	theme = UITheme.get_theme()
	custom_minimum_size = Vector2(560, 0)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_top = -200
	offset_bottom = -24
	offset_left = -280
	offset_right = 280
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.035, 0.03, 0.9)
	style.border_color = UITheme.GREEN_DIM
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	add_theme_stylebox_override("panel", style)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var header := HBoxContainer.new()
	v.add_child(header)
	var model := UITheme.label("KESTREL  //  RECEIVER #7", 13, UITheme.GREEN_DIM, UITheme.mono_font())
	model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(model)
	_station_label = UITheme.label("NO SIGNAL", 13, UITheme.GREEN_DIM, UITheme.mono_font())
	header.add_child(_station_label)

	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 16)
	v.add_child(mid)
	_freq_label = UITheme.label("90.0", 52, UITheme.GREEN, UITheme.mono_font())
	_freq_label.custom_minimum_size = Vector2(170, 0)
	mid.add_child(_freq_label)
	var mhz := UITheme.label("MHz", 16, UITheme.GREEN_DIM, UITheme.mono_font())
	mhz.size_flags_vertical = Control.SIZE_SHRINK_END
	mid.add_child(mhz)
	_scope = Control.new()
	_scope.custom_minimum_size = Vector2(180, 60)
	_scope.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scope.draw.connect(_draw_scope)
	mid.add_child(_scope)
	_meter = Control.new()
	_meter.custom_minimum_size = Vector2(46, 60)
	_meter.draw.connect(_draw_meter)
	mid.add_child(_meter)

	_dial = Control.new()
	_dial.custom_minimum_size = Vector2(0, 34)
	_dial.draw.connect(_draw_dial)
	v.add_child(_dial)
	var hint := UITheme.label("WHEEL / ← →  tune      ↑ ↓  ±1 MHz      R  close", 12, UITheme.TEXT_DIM, UITheme.mono_font())
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)

	visible = false
	RadioSystem.radio_toggled.connect(_on_toggled)
	RadioSystem.frequency_changed.connect(_on_freq)
	RadioSystem.signal_updated.connect(_on_signal)
	_on_freq(RadioSystem.frequency)


func _on_toggled(on: bool) -> void:
	visible = on
	if on:
		_on_freq(RadioSystem.frequency)


func _on_freq(f: float) -> void:
	_freq_label.text = "%5.1f" % f
	_dial.queue_redraw()


func _on_signal(strength: float, clarity: float, station_name: String) -> void:
	_strength = strength
	_clarity = clarity
	_station_label.text = station_name if station_name != "" else "NO SIGNAL"
	_station_label.add_theme_color_override("font_color", UITheme.GREEN if clarity > RadioSystem.LOCK_CLARITY else UITheme.GREEN_DIM)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or GameState.is_input_blocked():
		return
	var mb := event as InputEventMouseButton
	if mb and mb.pressed:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			RadioSystem.tune(0.1)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			RadioSystem.tune(-0.1)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("tune_up_fast"):
		RadioSystem.tune(1.0)
	elif event.is_action_pressed("tune_down_fast"):
		RadioSystem.tune(-1.0)


func _process(delta: float) -> void:
	if not visible:
		return
	_scope_phase += delta
	_scope.queue_redraw()
	_meter.queue_redraw()
	if GameState.is_input_blocked():
		return
	var dir := 0.0
	if Input.is_action_pressed("tune_up"):
		dir = 0.1
	elif Input.is_action_pressed("tune_down"):
		dir = -0.1
	if dir == 0.0:
		_hold_time = 0.0
		return
	if _hold_time == 0.0:
		RadioSystem.tune(dir)
	_hold_time += delta
	if _hold_time > REPEAT_DELAY:
		_repeat_timer -= delta
		if _repeat_timer <= 0.0:
			_repeat_timer = REPEAT_RATE
			RadioSystem.tune(dir)


func _draw_dial() -> void:
	var w := _dial.size.x
	var h := _dial.size.y
	var span := RadioDB.FREQ_MAX - RadioDB.FREQ_MIN
	_dial.draw_line(Vector2(0, h - 8), Vector2(w, h - 8), UITheme.GREEN_DIM, 1.0)
	var f := RadioDB.FREQ_MIN
	var i := 0
	while f <= RadioDB.FREQ_MAX + 0.001:
		var x := (f - RadioDB.FREQ_MIN) / span * w
		var major := i % 10 == 5
		_dial.draw_line(Vector2(x, h - 8), Vector2(x, h - (18.0 if major else 12.0)), UITheme.GREEN_DIM, 1.0)
		if major:
			_dial.draw_string(UITheme.mono_font(), Vector2(x - 10, 11), str(int(round(f))), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UITheme.TEXT_DIM)
		f += 0.5
		i += 1
	var nx := (RadioSystem.frequency - RadioDB.FREQ_MIN) / span * w
	_dial.draw_line(Vector2(nx, 2), Vector2(nx, h), UITheme.GREEN, 2.0)


func _draw_meter() -> void:
	var bars := 5
	var bw := 6.0
	var gap := 3.0
	var h := _meter.size.y
	var lit := int(round(_strength * bars))
	for b in bars:
		var bh := h * (0.3 + 0.7 * float(b + 1) / bars)
		var col := UITheme.GREEN if b < lit else Color(0.12, 0.2, 0.15)
		_meter.draw_rect(Rect2(b * (bw + gap), h - bh, bw, bh), col)


func _draw_scope() -> void:
	var w := _scope.size.x
	var h := _scope.size.y
	var mid := h * 0.5
	_scope.draw_rect(Rect2(Vector2.ZERO, _scope.size), Color(0.0, 0.05, 0.02, 0.6))
	_scope.draw_line(Vector2(0, mid), Vector2(w, mid), Color(0.1, 0.25, 0.15), 1.0)
	var talking := DialogueSystem.is_active()
	var pts := PackedVector2Array()
	var n := 64
	for i in n:
		var x := float(i) / (n - 1) * w
		var noise := randf_range(-1.0, 1.0) * (1.0 - _clarity)
		var carrier := sin(_scope_phase * 9.0 + i * 0.45) * _clarity
		if talking:
			carrier *= 0.4 + 0.6 * absf(sin(_scope_phase * 5.0 + i * 0.13))
		pts.append(Vector2(x, mid + (noise * 0.8 + carrier) * mid * 0.8))
	_scope.draw_polyline(pts, UITheme.GREEN, 1.5)
