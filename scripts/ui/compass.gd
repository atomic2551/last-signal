extends Control
## Compass strip at the top of the screen: headings around the view direction and a
## marker with the distance to the current objective. North is -Z in the world.

const WIDTH := 560.0
const HEIGHT := 46.0
## Degrees of heading visible from the left edge to the right edge.
const SPAN := 180.0
const NAMES_EN := {0: "N", 90: "E", 180: "S", 270: "W"}
const NAMES_UZ := {0: "SHIMOL", 90: "SHARQ", 180: "JANUB", 270: "G‘ARB"}

var player: Node3D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = 10
	offset_bottom = 10 + HEIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func heading_of(dir: Vector3) -> float:
	return fposmod(rad_to_deg(atan2(dir.x, -dir.z)), 360.0)


func _process(_delta: float) -> void:
	if player == null:
		player = get_tree().get_first_node_in_group("player") as Node3D
	queue_redraw()


func _x_for(relative_deg: float) -> float:
	return WIDTH * 0.5 + relative_deg / SPAN * WIDTH


func _draw() -> void:
	if player == null:
		return
	var font := UITheme.mono_font()
	var fwd := -player.global_basis.z
	var heading := heading_of(fwd)
	var names: Dictionary = NAMES_UZ if TranslationServer.get_locale().begins_with("uz") else NAMES_EN
	# Soft backdrop that fades at both ends.
	for i in 14:
		var t := float(i) / 13.0
		var a := 0.32 * (1.0 - absf(t - 0.5) * 2.0)
		draw_rect(Rect2(t * WIDTH - WIDTH / 26.0, 6, WIDTH / 13.0, 26), Color(0.0, 0.03, 0.02, a))
	draw_line(Vector2(0, 32), Vector2(WIDTH, 32), Color(0.49, 0.99, 0.6, 0.18), 1.0)
	# Ticks every 15 degrees, names on the cardinal directions.
	var deg := 0
	while deg < 360:
		var rel := wrapf(deg - heading, -180.0, 180.0)
		if absf(rel) <= SPAN * 0.5:
			var x := _x_for(rel)
			var fade := 1.0 - absf(rel) / (SPAN * 0.5)
			if names.has(deg):
				var label: String = names[deg]
				var size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
				var col := Color(1.0, 0.85, 0.45, fade) if deg == 0 else Color(0.85, 0.92, 0.87, fade)
				draw_string(font, Vector2(x - size.x * 0.5, 24), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, col)
			else:
				var tall := 8.0 if deg % 45 == 0 else 4.0
				draw_line(Vector2(x, 32 - tall), Vector2(x, 32), Color(0.49, 0.99, 0.6, 0.5 * fade), 1.0)
		deg += 15
	# Centre notch: where you are looking.
	draw_colored_polygon(PackedVector2Array([Vector2(WIDTH * 0.5 - 5, 34), Vector2(WIDTH * 0.5 + 5, 34), Vector2(WIDTH * 0.5, 40)]), Color(0.85, 0.92, 0.87, 0.8))
	_draw_objective(font, heading)


func _draw_objective(font: Font, heading: float) -> void:
	var target: Variant = QuestDB.target(QuestSystem.current)
	if target == null:
		return
	var t: Vector3 = target
	var p := player.global_position
	var to := Vector3(t.x - p.x, 0.0, t.z - p.z)
	var dist := to.length()
	if dist < 1.0:
		return
	var rel := wrapf(heading_of(to) - heading, -180.0, 180.0)
	var edge := absf(rel) > SPAN * 0.5
	var x := _x_for(clampf(rel, -SPAN * 0.5, SPAN * 0.5))
	var green := Color(0.49, 0.99, 0.6, 0.95)
	if edge:
		# Off to the side: an arrow at the edge tells which way to turn.
		var s := -1.0 if rel < 0.0 else 1.0
		var tip := Vector2(x + s * 2.0, 18)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-s * 10, -7), tip + Vector2(-s * 10, 7)]), green)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(x, 8), Vector2(x + 6, 16), Vector2(x, 24), Vector2(x - 6, 16)]), green)
	var label := "%d m" % int(round(dist))
	var size := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	var lx := clampf(x - size.x * 0.5, 0.0, WIDTH - size.x)
	draw_string(font, Vector2(lx, HEIGHT), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, green)
