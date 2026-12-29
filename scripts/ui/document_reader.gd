extends ModalPanel
## Paper-style reader for documents and notes.

signal open_requested(panel: ModalPanel)

var _title: Label
var _body: Label


func _ready() -> void:
	super()
	add_to_group("document_reader")
	add_child(UITheme.backdrop(0.82))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var paper := PanelContainer.new()
	paper.custom_minimum_size = Vector2(620, 520)
	var style := StyleBoxFlat.new()
	style.bg_color = UITheme.PAPER
	style.set_content_margin_all(44)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 18
	paper.add_theme_stylebox_override("panel", style)
	paper.rotation_degrees = -0.8
	center.add_child(paper)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	paper.add_child(v)
	_title = UITheme.label("", 15, Color(0.35, 0.3, 0.25), UITheme.mono_font())
	v.add_child(_title)
	_body = UITheme.label("", 18, UITheme.INK, UITheme.mono_font())
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(530, 0)
	v.add_child(_body)
	var hint := UITheme.label("[E] / [Esc]  close", 12, UITheme.TEXT_DIM, UITheme.mono_font())
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	hint.offset_top = -40
	hint.offset_left = -80
	add_child(hint)


func open_item(id: String) -> void:
	var item := ItemDB.get_item(id)
	_title.text = tr(str(item.get("name", id))).to_upper()
	_body.text = tr(str(item.get("text", item.get("desc", ""))))
	open_requested.emit(self)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or (event is InputEventMouseButton and event.is_pressed()):
		get_viewport().set_input_as_handled()
		request_close()
