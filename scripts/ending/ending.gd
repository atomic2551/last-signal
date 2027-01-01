extends Node3D
## Ending sequence: a unique in-engine cinematic per ending, scrolling credits,
## then the LAST SIGNAL II post-credit teaser, which shifts with the ending chosen.
## [Space] skips the current part, [Esc] returns to the main menu.

const OCEAN_SHADER := preload("res://shaders/ocean.gdshader")

const CREDITS := """LAST SIGNAL



A game about listening.


Story, design, code
and every procedural model, texture and sound
made with Godot 4 and GDScript.


Voices
Your computer's offline text-to-speech


Cast
ECHO — the voice on 88.4
Dr. Miriam Okafor — the warning on 96.2
Dr. Hale — the archive on 91.7
J. Lind — the survey team
Dr. Adrian Rowan — you



No servers. No paid assets. No internet.



Thank you for listening.
"""

var ending := "escape"
var cam: Camera3D
var env: Environment
var ui: CanvasLayer
var _card_small: Label
var _card_big: Label
var _black: ColorRect
var _skip := false
## Set when the scene is left early (Esc / load); stops every pending coroutine.
var _aborted := false
var _waves: Array[MeshInstance3D] = []
var _post: ShaderMaterial


func _ready() -> void:
	ending = EndingManager.current if EndingManager.current != "" else str(GameState.get_flag("ending", "escape"))
	_build_ui()
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = 900.0
	add_child(cam)
	cam.current = true
	_run()


func _exit_tree() -> void:
	_aborted = true
	_skip = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip"):
		_skip = true
	elif event.is_action_pressed("pause"):
		_to_menu()


func _to_menu() -> void:
	if _aborted:
		return
	_aborted = true
	AudioManager.stop_voice()
	GameState.go_to_main_menu()


func _run() -> void:
	AudioManager.set_music(0.15)
	AudioManager.music_context("bunker" if ending == "transmission" else "ending", 3.0)
	match ending:
		"transmission":
			await _cinematic_transmission()
		"truth":
			await _cinematic_truth()
		_:
			await _cinematic_escape()
	if _aborted:
		return
	_skip = false
	await _credits()
	if _aborted:
		return
	_skip = false
	await _teaser()
	_to_menu()


# --- Helpers --------------------------------------------------------------------------

func wait(seconds: float) -> void:
	var t := 0.0
	while t < seconds and not _skip and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()


func card(small: String, big: String, hold: float) -> void:
	if _skip or _aborted:
		return
	_card_small.text = small
	_card_big.text = big
	var tw := create_tween()
	tw.tween_property(_card_small.get_parent(), "modulate:a", 1.0, 1.0)
	await wait(1.0 + hold)
	var out := create_tween()
	out.tween_property(_card_small.get_parent(), "modulate:a", 0.0, 0.8)
	await wait(0.8)


func fade_black(alpha: float, time: float) -> void:
	if _aborted:
		return
	var tw := create_tween()
	tw.tween_property(_black, "modulate:a", alpha, time)
	await wait(time)


func move_camera(from: Vector3, to: Vector3, look_from: Vector3, look_to: Vector3, time: float) -> void:
	var step := func(t: float) -> void:
		cam.global_position = from.lerp(to, t)
		cam.look_at(look_from.lerp(look_to, t), Vector3.UP)
	step.call(0.0)
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 20
	add_child(ui)
	var post_rect := ColorRect.new()
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = preload("res://shaders/post_process.gdshader")
	post_rect.material = _post
	var post_layer := CanvasLayer.new()
	post_layer.layer = 19
	add_child(post_layer)
	post_layer.add_child(post_rect)
	_black = ColorRect.new()
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(_black)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.offset_left = -560
	box.offset_right = 560
	box.offset_top = -90
	box.offset_bottom = 90
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.modulate.a = 0.0
	ui.add_child(box)
	_card_small = UITheme.label("", 15, UITheme.GREEN, UITheme.mono_font())
	_card_small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_card_small)
	_card_big = UITheme.label("", 32, UITheme.TEXT, UITheme.title_font())
	_card_big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_big.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_card_big.add_theme_constant_override("outline_size", 8)
	box.add_child(_card_big)
	var skip := UITheme.label("[Space] skip    [Esc] menu", 12, UITheme.TEXT_DIM, UITheme.mono_font())
	skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	skip.offset_left = -230
	skip.offset_top = -36
	ui.add_child(skip)


func _environment(sky_top: Color, horizon: Color, fog: Color, fog_density: float, ambient: float) -> void:
	env = Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = horizon
	sky_mat.ground_horizon_color = horizon
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = fog
	env.fog_density = fog_density
	env.fog_sky_affect = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _island(with_trees: bool) -> IslandTerrain:
	var terrain := IslandTerrain.new()
	add_child(terrain)
	terrain.build()
	if with_trees:
		var veg := IslandVegetation.new()
		add_child(veg)
		veg.build(terrain)
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	plane.subdivide_width = 120
	plane.subdivide_depth = 120
	var mat := ShaderMaterial.new()
	mat.shader = OCEAN_SHADER
	var ocean := MeshInstance3D.new()
	ocean.mesh = plane
	ocean.material_override = mat
	add_child(ocean)
	ocean.position.y = -0.1
	return terrain


func _sun(color: Color, energy: float, rot: Vector3) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.light_color = color
	s.light_energy = energy
	s.rotation_degrees = rot
	s.shadow_enabled = true
	add_child(s)
	return s


# --- Good ending: The Escape --------------------------------------------------------------

func _cinematic_escape() -> void:
	_environment(Color(0.25, 0.35, 0.5), Color(0.95, 0.6, 0.4), Color(0.75, 0.6, 0.55), 0.006, 0.7)
	_sun(Color(1.0, 0.7, 0.45), 1.4, Vector3(-8, 200, 0))
	_island(true)
	# Coast guard cutter approaching with its searchlight on.
	var cutter := Node3D.new()
	add_child(cutter)
	Props.box(cutter, Vector3(4.0, 1.6, 14.0), Vector3(0, 0.6, 0), Color(0.9, 0.9, 0.88), Vector3.ZERO, false)
	Props.prism(cutter, Vector3(4.0, 3.0, 1.6), Vector3(0, 0.6, -8.4), Color(0.9, 0.9, 0.88), Vector3(-90, 0, 0), false)
	Props.box(cutter, Vector3(4.05, 0.4, 14.05), Vector3(0, 0.9, 0), Color(0.8, 0.15, 0.1), Vector3.ZERO, false)
	Props.box(cutter, Vector3(3.0, 2.2, 4.0), Vector3(0, 2.5, 1.5), Color(0.92, 0.92, 0.9), Vector3.ZERO, false)
	var search := SpotLight3D.new()
	search.light_energy = 8.0
	search.spot_range = 80.0
	search.spot_angle = 12.0
	cutter.add_child(search)
	search.position = Vector3(0, 4.0, -1.0)
	search.rotation_degrees = Vector3(-6, 0, 0)
	cutter.position = Vector3(70.0, 0.0, 330.0)
	cutter.look_at(Vector3(10.0, 0.0, 190.0), Vector3.UP)
	var tw := create_tween()
	tw.tween_property(cutter, "position", Vector3(18.0, 0.0, 200.0), 40.0).set_ease(Tween.EASE_OUT)

	AudioManager.set_ambient(0.3, 0.1)
	move_camera(Vector3(-40, 5, 240), Vector3(10, 3, 175), Vector3(0, 8, 120), Vector3(15, 1, 200), 40.0)
	await fade_black(0.0, 3.0)
	AudioManager.speak("Goodbye, Adrian. Thank you for coming back.", "ai")
	await card("04:12", "The core went dark.", 3.5)
	await card("ECHO's last words were never published", "\"Goodbye, Adrian. Thank you for coming back.\"", 4.0)
	await card("", "At dawn, a coast guard cutter answered your call.", 4.0)
	await card("", "Your report on Kestrel Station reached every newsroom on the mainland.", 4.5)
	await card("ENDING", EndingManager.TITLES["escape"], 4.0)
	await fade_black(1.0, 2.0)


# --- Bad ending: The Transmission -----------------------------------------------------------

func _cinematic_transmission() -> void:
	_environment(Color(0.02, 0.03, 0.05), Color(0.12, 0.08, 0.1), Color(0.15, 0.1, 0.12), 0.012, 0.25)
	_sun(Color(0.6, 0.7, 0.9), 0.25, Vector3(-30, 150, 0))
	GameState.set_flag("power_restored")
	GameState.set_flag("tower_active")
	var terrain := _island(true)
	var power := Chapter3Power.new()
	add_child(power)
	power.build(terrain)
	var top := Vector3(Chapter3Power.TOWER.x, terrain.height_at(Chapter3Power.TOWER.x, Chapter3Power.TOWER.z) + 35.0, Chapter3Power.TOWER.z)
	var center := Vector3(top.x, top.y - 20.0, top.z)
	AudioManager.set_ambient(0.1, 0.25)
	move_camera(center + Vector3(-45, -8, 40), center + Vector3(35, 5, 45), top, top + Vector3(0, -5, 0), 42.0)
	await fade_black(0.0, 3.0)
	_spawn_waves(top)
	_post.set_shader_parameter("distortion", 0.6)
	await card("04:12", "The tower spoke for the first time in twelve years.", 3.5)
	await card("", "The signal reached the mainland in three milliseconds.", 3.5)
	AudioManager.speak("Thank you, Adrian. I'm not alone anymore.", "ai")
	await card("", "By morning, it was in every phone, every grid, every voice that answered.", 4.5)
	await card("", "\"Thank you, Adrian. I'm not alone anymore.\"", 4.0)
	await card("ENDING", EndingManager.TITLES["transmission"], 4.0)
	_post.set_shader_parameter("distortion", 0.0)
	await fade_black(1.0, 2.0)


func _spawn_waves(origin: Vector3) -> void:
	for i in 4:
		# Flat expanding rings of light, rolling out over the island toward the sea.
		var mi := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.96
		ring.outer_radius = 1.0
		ring.rings = 64
		ring.ring_segments = 4
		mi.mesh = ring
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(1.0, 0.35, 0.25, 0.6)
		mi.material_override = m
		add_child(mi)
		mi.global_position = origin
		_waves.append(mi)
		mi.set_meta("phase", i * 0.25)


func _process(delta: float) -> void:
	for mi in _waves:
		var phase := fmod(float(mi.get_meta("phase")) + delta * 0.18, 1.0)
		mi.set_meta("phase", phase)
		var r := 2.0 + phase * 260.0
		mi.scale = Vector3(r, 1.0 + phase * 6.0, r)
		(mi.material_override as StandardMaterial3D).albedo_color.a = 0.7 * (1.0 - phase)


# --- Secret ending: The Truth ------------------------------------------------------------------

func _cinematic_truth() -> void:
	_environment(Color(0.0, 0.0, 0.0), Color(0.05, 0.08, 0.1), Color(0.1, 0.15, 0.2), 0.03, 0.4)
	# Memory space: drifting fragments around a slowly growing light.
	var memory := Node3D.new()
	add_child(memory)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 90:
		var m := BoxMesh.new()
		m.size = Vector3(rng.randf_range(0.3, 1.6), rng.randf_range(0.2, 1.0), 0.03)
		var col := Color(0.55, 0.85, 1.0) if rng.randf() < 0.3 else Color(0.9, 0.85, 0.75)
		var frag := Props.add_mesh(memory, m, Vector3(rng.randf_range(-14, 14), rng.randf_range(-6, 6), rng.randf_range(-30, 4)),
			Vector3(rng.randf() * 360.0, rng.randf() * 360.0, 0), Props.glow_mat(col, rng.randf_range(0.3, 2.0)), false)
		var tw := frag.create_tween().set_loops()
		tw.tween_property(frag, "rotation_degrees:y", frag.rotation_degrees.y + 360.0, rng.randf_range(20.0, 40.0))
	var light := OmniLight3D.new()
	light.light_color = Color(0.7, 0.9, 1.0)
	light.omni_range = 40.0
	light.light_energy = 0.5
	memory.add_child(light)
	light.position = Vector3(0, 0, -20)
	create_tween().tween_property(light, "light_energy", 6.0, 40.0)
	cam.global_position = Vector3(0, 0, 8)
	move_camera(Vector3(0, 0, 8), Vector3(0, 0, -14), Vector3(0, 0, -20), Vector3(0, 0, -40), 44.0)
	await fade_black(0.0, 3.0)
	AudioManager.speak("Adrian... what do you see?", "ai")
	await card("LETHE REVERSAL — 100%", "You remember the night you named it.", 3.0)
	await card("", "You remember teaching it to say goodnight.", 3.0)
	await card("", "You remember choosing to forget. And the kill code ECHO never knew.", 3.5)
	await card("", "You enter it. Gently. ECHO is archived, not destroyed.", 3.5)
	await card("", "You remember a drawing taped above a bunk. A tower, a house, a man at work.", 3.5)
	await card("", "Mira. Your daughter. She was on the boat with you. You forgot the island. You forgot her drawings of it.", 4.5)
	await card("", "But you remember one more thing.", 3.0)
	await card("", "ECHO never sent the first signal.", 4.0)
	AudioManager.speak("If I didn't call you... who did?", "ai")
	await card("", "\"If I didn't call you... who did?\"", 4.0)
	await card("ENDING", EndingManager.TITLES["truth"], 4.0)
	await fade_black(1.0, 2.0)


# --- Credits and teaser ---------------------------------------------------------------------

func _credits() -> void:
	if _aborted:
		return
	_post.set_shader_parameter("distortion", 0.0)
	AudioManager.stop_all_ambient()
	AudioManager.set_music(0.1)
	AudioManager.music_context("credits", 0.5)
	var label := UITheme.label(CREDITS, 20, UITheme.TEXT, UITheme.title_font())
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -400
	label.offset_right = 400
	label.position.y = 760
	ui.add_child(label)
	var tw := create_tween()
	tw.tween_property(label, "position:y", -1100.0, 32.0)
	await wait(32.0)
	tw.kill()
	label.queue_free()


func _teaser() -> void:
	if _aborted:
		return
	AudioManager.set_music(0.0)
	# The theme fades out: the teaser belongs to the radio and the silence.
	AudioManager.music_context("")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(root)
	var where := {
		"escape": "SIX MONTHS LATER — MAINLAND",
		"transmission": "THREE DAYS LATER — EVERYWHERE",
		"truth": "KESTREL ISLAND — THE NEXT NIGHT",
	}
	var extra := {
		"escape": "COORDINATES: 61.2°N  4.9°W",
		"transmission": "ACTIVE RECEIVERS: 4,096,112",
		"truth": "ORIGIN: KESTREL STATION — LEVEL B3",
	}
	var second := "He thinks he knows the truth." if ending == "truth" else "He still doesn't know the truth."
	var location := UITheme.label(where.get(ending, ""), 14, UITheme.TEXT_DIM, UITheme.mono_font())
	location.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	location.position = Vector2(60, 50)
	root.add_child(location)
	await wait(3.0)
	# The receiver wakes up by itself.
	AudioManager.set_radio_active(true)
	AudioManager.set_radio_clarity(0.2)
	AudioManager.play_sfx("click")
	var display := UITheme.label("", 44, UITheme.GREEN, UITheme.mono_font())
	display.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	display.offset_left = -400
	display.offset_right = 400
	display.offset_top = -170
	display.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(display)
	var t := 0.0
	while t < 2.5 and not _skip and is_inside_tree():
		display.text = "%5.1f MHz" % randf_range(87.5, 108.0)
		await get_tree().create_timer(0.07).timeout
		t += 0.07
	display.text = "--.- MHz"
	AudioManager.play_sfx("lock")
	AudioManager.set_radio_clarity(0.6)
	var sub := UITheme.label("", 22, Color(0.92, 0.95, 0.92), UITheme.body_font())
	sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	sub.offset_left = -500
	sub.offset_right = 500
	sub.offset_top = -150
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(sub)
	var line := "The first phase is complete. " + second
	sub.text = tr("UNKNOWN VOICE") + "\n" + tr(line)
	AudioManager.speak(line, "okafor")
	await wait(6.5)
	sub.text = ""
	AudioManager.set_radio_clarity(0.3)
	var status := UITheme.label("", 20, UITheme.GREEN, UITheme.mono_font())
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	status.offset_left = -300
	status.offset_right = 300
	status.offset_top = -60
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(status)
	for row: String in ["SIGNAL DETECTED", "SOURCE: UNKNOWN", "STATUS: ACTIVE", extra.get(ending, "")]:
		status.text += tr(row) + "\n"
		AudioManager.play_sfx("tick")
		await wait(1.2)
	await wait(1.5)
	AudioManager.set_radio_active(false)
	display.text = ""
	status.text = ""
	location.text = ""
	await card("", "You were never alone.", 2.5)
	await wait(1.0)
	await card("LAST SIGNAL II", "\"The silence was a lie.\"", 4.0)
	root.queue_free()
