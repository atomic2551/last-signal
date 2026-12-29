class_name UITheme
## Shared minimalist theme: dark panels, dim green radio accents, cinematic type.

const BG := Color(0.035, 0.05, 0.045, 0.94)
const PANEL := Color(0.05, 0.07, 0.06, 0.92)
const GREEN := Color(0.49, 0.99, 0.6)
const GREEN_DIM := Color(0.24, 0.54, 0.33)
const TEXT := Color(0.78, 0.84, 0.8)
const TEXT_DIM := Color(0.5, 0.56, 0.52)
const PAPER := Color(0.86, 0.83, 0.74)
const INK := Color(0.12, 0.1, 0.08)

static var _theme: Theme
static var _mono: SystemFont
static var _title: SystemFont
static var _body: SystemFont


static func mono_font() -> Font:
	if _mono == null:
		_mono = SystemFont.new()
		_mono.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "Courier New", "monospace"])
	return _mono


static func title_font() -> Font:
	if _title == null:
		_title = SystemFont.new()
		_title.font_names = PackedStringArray(["Bahnschrift", "Segoe UI Light", "Arial Narrow", "sans-serif"])
		_title.font_weight = 300
	return _title


static func body_font() -> Font:
	if _body == null:
		_body = SystemFont.new()
		_body.font_names = PackedStringArray(["Segoe UI", "Arial", "sans-serif"])
	return _body


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)

	var normal := _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	var hover := _flat(Color(0.49, 0.99, 0.6, 0.08), GREEN_DIM)
	hover.border_width_left = 3
	var pressed := _flat(Color(0.49, 0.99, 0.6, 0.16), GREEN)
	pressed.border_width_left = 3
	var disabled := _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0))
	for state: String in ["normal", "focus"]:
		t.set_stylebox(state, "Button", normal if state == "normal" else hover)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", GREEN)
	t.set_color("font_pressed_color", "Button", GREEN)
	t.set_color("font_focus_color", "Button", GREEN)
	t.set_color("font_disabled_color", "Button", Color(0.3, 0.33, 0.31))
	t.set_font("font", "Button", title_font())
	t.set_font_size("font_size", "Button", 22)

	var panel := _flat(PANEL, Color(0.24, 0.54, 0.33, 0.35))
	panel.set_border_width_all(1)
	panel.set_content_margin_all(18)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	var field := _flat(Color(0.02, 0.03, 0.03, 0.9), GREEN_DIM)
	field.set_border_width_all(1)
	field.set_content_margin_all(6)
	t.set_stylebox("normal", "OptionButton", field)
	t.set_stylebox("hover", "OptionButton", field)
	t.set_stylebox("pressed", "OptionButton", field)
	t.set_stylebox("focus", "OptionButton", field)
	t.set_font("font", "OptionButton", body_font())
	t.set_font_size("font_size", "OptionButton", 17)

	var slider := _flat(Color(0.15, 0.2, 0.17), Color(0, 0, 0, 0))
	slider.content_margin_top = 2
	slider.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", slider)
	var fill := _flat(GREEN_DIM, Color(0, 0, 0, 0))
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)

	var list_bg := _flat(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0))
	t.set_stylebox("panel", "ItemList", list_bg)
	t.set_color("font_color", "ItemList", TEXT)
	t.set_color("font_selected_color", "ItemList", GREEN)
	var sel := _flat(Color(0.49, 0.99, 0.6, 0.12), GREEN_DIM)
	sel.border_width_left = 3
	t.set_stylebox("selected", "ItemList", sel)
	t.set_stylebox("selected_focus", "ItemList", sel)
	t.set_stylebox("focus", "ItemList", _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0)))
	t.set_constant("v_separation", "ItemList", 8)
	_theme = t
	return t


static func _flat(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_content_margin_all(8)
	s.content_margin_left = 14
	return s


## Convenience label factory.
static func label(text: String, size: int = 18, color: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font:
		l.add_theme_font_override("font", font)
	return l


static func button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(260, 42)
	b.pressed.connect(func() -> void:
		AudioManager.play_sfx("tick", -6.0)
		callback.call())
	return b


## Full-screen dark backdrop for menus.
static func backdrop(alpha: float = 0.8) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(0.01, 0.015, 0.012, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	return r
