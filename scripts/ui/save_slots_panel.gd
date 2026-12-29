class_name SaveSlotsPanel
extends VBoxContainer
## Lists save slots for saving (pause menu) or loading (main / pause menu).

signal back_pressed
signal slot_chosen(slot: String)

var saving := false
var _rows: VBoxContainer


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_rows = VBoxContainer.new()
	add_child(_rows)
	add_child(UITheme.button("‹  Back", func() -> void: back_pressed.emit()))


func refresh() -> void:
	for c in _rows.get_children():
		c.queue_free()
	_rows.add_child(UITheme.label("SAVE GAME" if saving else "LOAD GAME", 14, UITheme.GREEN_DIM, UITheme.mono_font()))
	for slot in SaveManager.SLOTS:
		if saving and slot == "auto":
			continue
		var title := tr("Autosave") if slot == "auto" else tr("Slot %s") % slot.substr(4)
		var exists := SaveManager.has_slot(slot)
		var b := UITheme.button("%s     %s" % [title, SaveManager.describe(slot)], func() -> void: slot_chosen.emit(slot))
		b.custom_minimum_size = Vector2(620, 44)
		b.disabled = not saving and not exists
		_rows.add_child(b)
