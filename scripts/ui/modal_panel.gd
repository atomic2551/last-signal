class_name ModalPanel
extends Control
## Base for full-screen panels (inventory, map, pause, documents).
## GameUI opens them on a stack; while any is open the game is paused and the mouse is free.

signal close_requested(panel: ModalPanel)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	theme = UITheme.get_theme()


## Called by GameUI after the panel becomes visible.
func on_open() -> void:
	pass


func request_close() -> void:
	close_requested.emit(self)


## Panels may consume Escape themselves (e.g. sub-pages). Return true if handled.
func handle_back() -> bool:
	return false


## Builds a centered PanelContainer of the given size and returns it.
func centered_panel(size: Vector2) -> PanelContainer:
	add_child(UITheme.backdrop(0.75))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	center.add_child(panel)
	return panel
