extends ModalPanel
## Inventory: list of items, inspection, and using items (batteries, radio, recordings).

var player: Node
var _list: ItemList
var _name: Label
var _type: Label
var _desc: Label
var _inspect_btn: Button
var _use_btn: Button
var _footer: Label
var _ids: Array[String] = []


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(900, 520))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	panel.add_child(root)
	root.add_child(UITheme.label("INVENTORY", 14, UITheme.GREEN_DIM, UITheme.mono_font()))
	var h := HBoxContainer.new()
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_theme_constant_override("separation", 24)
	root.add_child(h)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(330, 0)
	_list.add_theme_font_override("font", UITheme.mono_font())
	_list.add_theme_font_size_override("font_size", 17)
	_list.item_selected.connect(_on_select)
	_list.item_activated.connect(func(_i: int) -> void: _inspect())
	h.add_child(_list)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 10)
	h.add_child(detail)
	_name = UITheme.label("", 30, UITheme.TEXT, UITheme.title_font())
	detail.add_child(_name)
	_type = UITheme.label("", 13, UITheme.GREEN_DIM, UITheme.mono_font())
	detail.add_child(_type)
	_desc = UITheme.label("", 17, UITheme.TEXT, UITheme.body_font())
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail.add_child(_desc)
	var buttons := HBoxContainer.new()
	detail.add_child(buttons)
	_inspect_btn = UITheme.button("Inspect", _inspect)
	_inspect_btn.custom_minimum_size = Vector2(160, 40)
	buttons.add_child(_inspect_btn)
	_use_btn = UITheme.button("Use", _use)
	_use_btn.custom_minimum_size = Vector2(160, 40)
	buttons.add_child(_use_btn)
	_footer = UITheme.label("", 13, UITheme.TEXT_DIM, UITheme.mono_font())
	root.add_child(_footer)
	Inventory.changed.connect(_refresh)


func on_open() -> void:
	_refresh()
	if _ids.size() > 0:
		_list.select(0)
		_on_select(0)
		_list.grab_focus()


func _refresh() -> void:
	if not is_node_ready():
		return
	var prev := _selected_id()
	_list.clear()
	_ids.clear()
	for id in Inventory.order:
		var label := tr(ItemDB.item_name(id))
		var n := Inventory.count_of(id)
		if n > 1:
			label += "  ×%d" % n
		_list.add_item(label)
		_ids.append(id)
	var hidden := ItemDB.hidden_document_ids()
	var found := 0
	for id in hidden:
		if id in GameState.documents_found:
			found += 1
	var battery := 0.0
	if player:
		battery = player.battery
	_footer.text = tr("FLASHLIGHT BATTERY %d%%      HIDDEN DOCUMENTS %d / %d      [I] close") % [int(battery), found, hidden.size()]
	if _ids.is_empty():
		_name.text = "Empty"
		_type.text = ""
		_desc.text = "You carry nothing but the cold."
		_inspect_btn.disabled = true
		_use_btn.disabled = true
		return
	var idx := maxi(0, _ids.find(prev))
	_list.select(idx)
	_on_select(idx)


func _selected_id() -> String:
	var sel := _list.get_selected_items()
	if sel.is_empty() or sel[0] >= _ids.size():
		return ""
	return _ids[sel[0]]


func _on_select(index: int) -> void:
	if index < 0 or index >= _ids.size():
		return
	var id := _ids[index]
	var item := ItemDB.get_item(id)
	_name.text = str(item.get("name", id))
	_type.text = tr(str(item.get("type", "")).to_upper())
	_desc.text = str(item.get("desc", ""))
	var t: String = item.get("type", "")
	_inspect_btn.disabled = false
	_inspect_btn.text = "Read" if t in ["document", "note"] else ("Play" if t == "recording" else "Inspect")
	_use_btn.disabled = not (id in ["battery", "flashlight", "radio"])


func _inspect() -> void:
	var id := _selected_id()
	if id == "":
		return
	var item := ItemDB.get_item(id)
	match str(item.get("type", "")):
		"document", "note":
			AudioManager.play_sfx("paper")
			get_tree().call_group("document_reader", "open_item", id)
		"recording":
			request_close()
			AudioManager.play_sfx("lock")
			AudioManager.speak(str(item.get("text", "")), "okafor")
			get_tree().call_group("hud", "play_transcript", str(item.get("speaker", "")), str(item.get("text", "")))
		_:
			_desc.text = tr(str(item.get("desc", ""))) + "\n\n" + tr("You turn it over in your hands. Nothing else to see.")


func _use() -> void:
	var id := _selected_id()
	if player == null:
		return
	match id:
		"battery":
			player.use_battery()
			_refresh()
		"flashlight":
			request_close()
			player.toggle_flashlight()
		"radio":
			request_close()
			RadioSystem.set_on(true)
