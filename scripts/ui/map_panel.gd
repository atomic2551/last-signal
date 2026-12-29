extends ModalPanel
## Island map rendered from the terrain heightfield, with discovered landmarks and the player.

const MAP_PX := 256
const WORLD_HALF := 200.0
## Landmark: label, world x, world z, flag that reveals it ("" = always known).
const LANDMARKS := [
	["Landing beach", 2.0, 150.0, ""],
	["Supply dock", -14.0, 175.0, ""],
	["Supply crate", -28.0, 150.0, "picked_supply_crate"],
	["Wreck KS-02", 36.0, 157.0, "visited_wreck"],
	["Forest path", 0.0, 106.0, "ai_instructed"],
	["Survey camp", -70.0, 30.0, "chapter1_complete"],
	["Technician cabin", -95.0, -20.0, "chapter1_complete"],
	["Weather mast", -58.0, -52.0, "read_doc_survey_log"],
	["Radio tower", 55.0, -85.0, "power_restored"],
	["Bunker", -20.0, -110.0, "tower_active"],
]

var terrain: IslandTerrain
var player: Node3D
var _tex: ImageTexture
var _canvas: Control


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(640, 660))
	var v := VBoxContainer.new()
	panel.add_child(v)
	v.add_child(UITheme.label("KESTREL ISLAND  —  SURVEY CHART 2024", 14, UITheme.GREEN_DIM, UITheme.mono_font()))
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(600, 580)
	_canvas.draw.connect(_draw_map)
	v.add_child(_canvas)
	v.add_child(UITheme.label("[M] close", 12, UITheme.TEXT_DIM, UITheme.mono_font()))


func _process(_delta: float) -> void:
	if visible:
		_canvas.queue_redraw()


func on_open() -> void:
	if _tex == null and terrain:
		_tex = ImageTexture.create_from_image(_render_image())
	_canvas.queue_redraw()


func _render_image() -> Image:
	var img := Image.create(MAP_PX, MAP_PX, false, Image.FORMAT_RGB8)
	for py in MAP_PX:
		for px in MAP_PX:
			var x := (float(px) / MAP_PX * 2.0 - 1.0) * WORLD_HALF
			var z := (float(py) / MAP_PX * 2.0 - 1.0) * WORLD_HALF
			var h := terrain.height_at(x, z)
			var c: Color
			if h < 0.0:
				c = Color(0.04, 0.07, 0.07).lerp(Color(0.02, 0.03, 0.04), clampf(-h / 8.0, 0.0, 1.0))
			else:
				var k := clampf(h / 35.0, 0.0, 1.0)
				c = Color(0.16, 0.2, 0.15).lerp(Color(0.45, 0.5, 0.42), k)
				# Contour lines every 4 m.
				if fmod(h, 4.0) < 0.35:
					c = c.lerp(Color(0.49, 0.99, 0.6), 0.25)
				if h < 1.0:
					c = Color(0.36, 0.34, 0.28)
			img.set_pixel(px, py, c)
	return img


func _world_to_map(x: float, z: float, rect: Rect2) -> Vector2:
	return rect.position + Vector2((x / WORLD_HALF + 1.0) * 0.5, (z / WORLD_HALF + 1.0) * 0.5) * rect.size


func _draw_map() -> void:
	var side := minf(_canvas.size.x, _canvas.size.y)
	var rect := Rect2(Vector2((_canvas.size.x - side) * 0.5, 0), Vector2(side, side))
	if _tex:
		_canvas.draw_texture_rect(_tex, rect, false)
	_canvas.draw_rect(rect, UITheme.GREEN_DIM, false, 1.0)
	var font := UITheme.mono_font()
	for lm: Array in LANDMARKS:
		var flag: String = lm[3]
		if flag != "" and not GameState.has_flag(flag):
			continue
		var p := _world_to_map(lm[1], lm[2], rect)
		_canvas.draw_circle(p, 3.0, UITheme.GREEN)
		_canvas.draw_string(font, p + Vector2(6, 4), tr(str(lm[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.TEXT)
	# Current objective: a pulsing ring where to go next.
	var target: Variant = QuestDB.target(QuestSystem.current)
	if target != null and not Chapter5Bunker.is_inside(target):
		var tp := _world_to_map(target.x, target.z, rect)
		var pulse := 7.0 + sin(Time.get_ticks_msec() / 200.0) * 2.0
		_canvas.draw_arc(tp, pulse, 0.0, TAU, 24, Color(0.49, 0.99, 0.6), 2.0)
		_canvas.draw_string(font, tp + Vector2(10, -8), tr("OBJECTIVE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UITheme.GREEN)
	if player:
		# Inside the facility the player is shown at the bunker entrance.
		var ppos := player.global_position
		if Chapter5Bunker.is_inside(ppos):
			ppos = Chapter5Bunker.ENTRANCE
		var pp := _world_to_map(ppos.x, ppos.z, rect)
		var fwd := -player.global_basis.z
		var dir := Vector2(fwd.x, fwd.z).normalized()
		var side_v := Vector2(-dir.y, dir.x)
		var tri := PackedVector2Array([pp + dir * 11.0, pp - dir * 6.0 + side_v * 6.0, pp - dir * 6.0 - side_v * 6.0])
		_canvas.draw_colored_polygon(tri, Color(1.0, 0.85, 0.4))
		_canvas.draw_string(font, pp + Vector2(10, 14), tr("YOU"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.85, 0.4))
	# Compass letters on all four edges.
	var names: Dictionary = preload("res://scripts/ui/compass.gd").NAMES_UZ if TranslationServer.get_locale().begins_with("uz") else preload("res://scripts/ui/compass.gd").NAMES_EN
	var c := rect.get_center()
	var edges := {0: Vector2(c.x, rect.position.y + 18), 180: Vector2(c.x, rect.end.y - 8), 90: Vector2(rect.end.x - 8, c.y), 270: Vector2(rect.position.x + 8, c.y)}
	for deg: int in edges:
		var label: String = names[deg]
		var size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var pos: Vector2 = edges[deg]
		if deg == 90:
			pos.x -= size.x
		elif deg != 270:
			pos.x -= size.x * 0.5
		_canvas.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.45) if deg == 0 else UITheme.TEXT)
