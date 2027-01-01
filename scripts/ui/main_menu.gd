extends Control
## Main menu: Continue, New Game, Load Game, Settings, Credits, Exit.
## Background is a procedural shader: faint static and a drifting radio waveform.

const BG_SHADER := """
shader_type canvas_item;
uniform float time_scale = 1.0;
uniform float alpha = 1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = UV;
	float t = TIME * time_scale;
	float n = hash(floor(uv * vec2(480.0, 270.0)) + floor(t * 24.0));
	vec3 col = vec3(0.012, 0.02, 0.016) + vec3(n * 0.035);
	float wave = 0.62 + sin(uv.x * 18.0 + t * 0.7) * 0.025 * sin(t * 0.3 + uv.x * 3.0)
		+ (hash(vec2(floor(uv.x * 160.0), floor(t * 12.0))) - 0.5) * 0.012;
	float line = smoothstep(0.004, 0.0, abs(uv.y - wave));
	col += vec3(0.25, 0.6, 0.35) * line * 0.6;
	float scan = sin(uv.y * 900.0) * 0.015;
	float vignette = smoothstep(1.2, 0.3, length(uv - 0.5) * 1.6);
	COLOR = vec4((col + scan) * vignette, mix(alpha, 1.0, 1.0 - vignette));
}
"""

const CREDITS := """LAST SIGNAL

Design, code, story and procedural assets
created with Godot 4 and GDScript.

All 3D models, textures and sounds are generated in code.
Radio voices use your operating system's offline text-to-speech.

No servers. No paid assets. No internet.

Thank you for listening."""

var _main: VBoxContainer
var _slots: SaveSlotsPanel
var _settings: SettingsPanel
var _credits: VBoxContainer
var _continue_btn: Button
var _bg: ColorRect
var _bg_camera: Camera3D
var _bg_angle := 0.6


func _ready() -> void:
	theme = UITheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	AudioManager.stop_all_ambient()
	AudioManager.set_music(0.25)
	AudioManager.music_context("menu", 1.0)
	AudioManager.set_ambient(0.0, 0.25)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = BG_SHADER
	mat.shader = shader
	bg.material = mat
	add_child(bg)
	_bg = bg
	_build_background.call_deferred()

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 110)
	margin.add_theme_constant_override("margin_top", 90)
	margin.add_theme_constant_override("margin_bottom", 60)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	var title := UITheme.label("L A S T   S I G N A L", 64, UITheme.TEXT, UITheme.title_font())
	col.add_child(title)
	col.add_child(UITheme.label("The last signal is not a call for help.", 18, UITheme.GREEN_DIM, UITheme.mono_font()))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 50)
	col.add_child(spacer)

	_main = VBoxContainer.new()
	col.add_child(_main)
	_continue_btn = UITheme.button("Continue", _on_continue)
	_main.add_child(_continue_btn)
	_main.add_child(UITheme.button("New Game", _on_new_game))
	_main.add_child(UITheme.button("Load Game", func() -> void:
		_slots.refresh()
		_show(_slots)))
	_main.add_child(UITheme.button("Settings", func() -> void: _show(_settings)))
	_main.add_child(UITheme.button("Credits", func() -> void: _show(_credits)))
	_main.add_child(UITheme.button("Exit", func() -> void: get_tree().quit()))

	_slots = SaveSlotsPanel.new()
	_slots.saving = false
	_slots.back_pressed.connect(func() -> void: _show(_main))
	_slots.slot_chosen.connect(func(slot: String) -> void: SaveManager.load_game(slot))
	col.add_child(_slots)

	_settings = SettingsPanel.new()
	_settings.back_pressed.connect(func() -> void: _show(_main))
	col.add_child(_settings)

	_credits = VBoxContainer.new()
	var credits_text := UITheme.label(CREDITS, 17, UITheme.TEXT, UITheme.mono_font())
	_credits.add_child(credits_text)
	_credits.add_child(UITheme.button("‹  Back", func() -> void: _show(_main)))
	col.add_child(_credits)

	var version := UITheme.label("build 0.2 — full game", 12, UITheme.TEXT_DIM, UITheme.mono_font())
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	version.offset_left = -220
	version.offset_top = -36
	add_child(version)

	# Language switch, top right, always visible and written in both languages.
	var lang := Button.new()
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lang.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lang.offset_left = -330
	lang.offset_right = -40
	lang.offset_top = 40
	lang.offset_bottom = 84
	lang.add_theme_font_override("font", UITheme.mono_font())
	lang.add_theme_font_size_override("font_size", 16)
	var refresh_lang := func() -> void:
		lang.text = "Til / Language:  " + SettingsManager.LANGUAGE_NAMES[SettingsManager.language_index()]
	refresh_lang.call()
	lang.pressed.connect(func() -> void:
		var next := (SettingsManager.language_index() + 1) % SettingsManager.LANGUAGES.size()
		SettingsManager.set_value("language", SettingsManager.LANGUAGES[next])
		refresh_lang.call())
	add_child(lang)
	if SettingsManager.first_launch:
		_language_picker()

	# `LastSignal.exe -- --smoke-test`: jump straight into a new game to check an exported build.
	if "--smoke-test" in OS.get_cmdline_user_args():
		_on_new_game.call_deferred()
		return
	_continue_btn.disabled = SaveManager.latest_slot() == ""
	_show(_main)
	if _continue_btn.disabled:
		(_main.get_child(1) as Button).grab_focus()
	else:
		_continue_btn.grab_focus()


## First launch: ask for the language before anything else.
func _language_picker() -> void:
	var cover := UITheme.backdrop(0.92)
	add_child(cover)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(center)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	center.add_child(v)
	var title := UITheme.label("Tilni tanlang  /  Choose your language", 26, UITheme.TEXT, UITheme.title_font())
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(title)
	for i in SettingsManager.LANGUAGES.size():
		var code := SettingsManager.LANGUAGES[i]
		var b := UITheme.button(SettingsManager.LANGUAGE_NAMES[i], func() -> void:
			SettingsManager.set_value("language", code)
			SettingsManager.first_launch = false
			cover.queue_free()
			get_tree().reload_current_scene())
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		v.add_child(b)
	(v.get_child(2 if SettingsManager.language_index() == 1 else 1) as Button).grab_focus.call_deferred()


## Slow flight around the island in the fog, behind the menu.
func _build_background() -> void:
	await get_tree().process_frame
	# The menu may already be gone (New Game pressed right away).
	if not is_inside_tree():
		return
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.modulate.a = 0.0
	add_child(svc)
	move_child(svc, 0)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	svc.add_child(vp)
	var root := Node3D.new()
	vp.add_child(root)
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.045, 0.06)
	sky_mat.sky_horizon_color = Color(0.12, 0.15, 0.17)
	sky_mat.ground_horizon_color = Color(0.12, 0.15, 0.17)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.42, 0.5)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.2, 0.23)
	env.fog_density = 0.0045
	env.fog_height = 3.0
	env.fog_height_density = 0.05
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 0.9)
	moon.light_energy = 0.45
	moon.rotation_degrees = Vector3(-30, 150, 0)
	root.add_child(moon)
	var terrain := IslandTerrain.new()
	root.add_child(terrain)
	terrain.build()
	var veg := IslandVegetation.new()
	root.add_child(veg)
	veg.build(terrain)
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	plane.subdivide_width = 80
	plane.subdivide_depth = 80
	var ocean_mat := ShaderMaterial.new()
	ocean_mat.shader = preload("res://shaders/ocean.gdshader")
	var ocean := MeshInstance3D.new()
	ocean.mesh = plane
	ocean.material_override = ocean_mat
	root.add_child(ocean)
	ocean.position.y = -0.1
	# The tower's warning light, blinking over the hill.
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.12, 0.05)
	beacon.light_energy = 8.0
	beacon.omni_range = 40.0
	root.add_child(beacon)
	beacon.position = Vector3(55, terrain.height_at(55, -85) + 34.0, -85)
	LightFlicker.attach(beacon, "blink", 1.8)
	_bg_camera = Camera3D.new()
	_bg_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved by hand every frame
	_bg_camera.fov = 55.0
	_bg_camera.far = 900.0
	root.add_child(_bg_camera)
	_bg_camera.current = true
	_update_bg_camera(0.0)
	var tw := create_tween()
	tw.tween_property(svc, "modulate:a", 1.0, 3.0)
	var mat := _bg.material as ShaderMaterial
	tw.parallel().tween_method(func(a: float) -> void: mat.set_shader_parameter("alpha", a), 1.0, 0.4, 3.0)


func _update_bg_camera(delta: float) -> void:
	if _bg_camera == null or not _bg_camera.is_inside_tree():
		return
	_bg_angle += delta * 0.025
	var pos := Vector3(sin(_bg_angle) * 215.0, 30.0 + sin(_bg_angle * 2.0) * 6.0, cos(_bg_angle) * 215.0)
	_bg_camera.position = pos
	_bg_camera.look_at(Vector3(0, 8, 0), Vector3.UP)


func _process(delta: float) -> void:
	_update_bg_camera(delta)


func _show(page: Control) -> void:
	for p: Control in [_main, _slots, _settings, _credits]:
		p.visible = p == page


func _on_continue() -> void:
	var slot := SaveManager.latest_slot()
	if slot != "":
		SaveManager.load_game(slot)


func _on_new_game() -> void:
	AudioManager.set_music(0.0)
	AudioManager.music_context("")
	GameState.new_game()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not _main.visible:
		_show(_main)
		get_viewport().set_input_as_handled()
