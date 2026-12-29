extends ModalPanel
## Generic confirmation dialog used for the final decision consoles.

var _title: Label
var _body: Label
var _confirm: Button
var _callback: Callable


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(620, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	_title = UITheme.label("", 30, UITheme.TEXT, UITheme.title_font())
	v.add_child(_title)
	_body = UITheme.label("", 17, UITheme.TEXT, UITheme.body_font())
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(560, 0)
	v.add_child(_body)
	var h := HBoxContainer.new()
	v.add_child(h)
	_confirm = UITheme.button("", _on_confirm)
	_confirm.custom_minimum_size = Vector2(260, 44)
	h.add_child(_confirm)
	var back := UITheme.button("Step back", request_close)
	back.custom_minimum_size = Vector2(200, 44)
	h.add_child(back)


func setup(title: String, body: String, confirm_text: String, callback: Callable, enabled: bool = true) -> void:
	_title.text = title
	_body.text = body
	_confirm.text = confirm_text
	_confirm.disabled = not enabled
	_callback = callback


func _on_confirm() -> void:
	var cb := _callback
	request_close()
	if cb.is_valid():
		cb.call()
