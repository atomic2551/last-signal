extends Node3D
## Game world root: builds the island, lighting, fog, every chapter's content, the
## underground facility, player and UI, then starts a new game or restores a save.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const UI_SCENE := preload("res://scenes/ui/game_ui.tscn")
const OCEAN_SHADER := preload("res://shaders/ocean.gdshader")
const POST_SHADER := preload("res://shaders/post_process.gdshader")

var terrain: IslandTerrain
var chapter1: Chapter1Beach
var chapter2: Chapter2Forest
var chapter3: Chapter3Power
var bunker: Chapter5Bunker
var player: CharacterBody3D
var ui: CanvasLayer
var env: Environment
var moon: DirectionalLight3D
var zone := "outside"
var post_material: ShaderMaterial
var _dust: GPUParticles3D
var _event_timer := 40.0
var _rain: GPUParticles3D
var _fireflies: GPUParticles3D
var _raining := false
var _weather_timer := 150.0
var _lightning_timer := 20.0
var _foghorn_timer := 35.0
var _creak_timer := 12.0
var _heart_timer := 0.0
var _flash := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Island"
	add_to_group("world")
	_build_environment()
	terrain = IslandTerrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build()
	_build_ocean()
	var veg := IslandVegetation.new()
	veg.name = "Vegetation"
	add_child(veg)
	veg.build(terrain)
	ForestTrails.build_markers(self, terrain)

	chapter1 = Chapter1Beach.new()
	chapter1.name = "Chapter1Beach"
	add_child(chapter1)
	chapter1.build(terrain)
	chapter2 = Chapter2Forest.new()
	chapter2.name = "Chapter2Forest"
	add_child(chapter2)
	chapter2.build(terrain)
	chapter3 = Chapter3Power.new()
	chapter3.name = "Chapter3Power"
	add_child(chapter3)
	chapter3.build(terrain)
	bunker = Chapter5Bunker.new()
	bunker.name = "Bunker"
	add_child(bunker)
	bunker.build(terrain)

	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = chapter1.spawn_point()
	player.look_at_point(Chapter1Beach.BOAT_POS + Vector3(0, 1.0, 0))
	_build_dust()
	_build_post_process()
	_build_weather()

	ui = UI_SCENE.instantiate()
	add_child(ui)
	ui.call("bind_player", player)

	SettingsManager.settings_changed.connect(apply_quality)
	GameState.chapter_changed.connect(_on_chapter_changed)
	GameState.flag_changed.connect(_on_story_flag)
	apply_quality()
	AudioManager.set_music(0.35)

	if GameState.pending_load.is_empty():
		_start_new_game()
	else:
		_restore_save(GameState.pending_load)
		GameState.pending_load = {}


func _start_new_game() -> void:
	QuestSystem.set_objective("search_boat")
	ui.call("play_intro")


func _restore_save(data: Dictionary) -> void:
	player.from_dict(data.get("player", {}))
	set_zone("bunker" if Chapter5Bunker.is_inside(player.global_position) else "outside")
	if GameState.has_flag("identity_revealed") and zone == "bunker":
		AudioManager.music_context("finale", 3.0)
	ui.call("show_loaded", QuestSystem.current_text())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_chapter_changed(chapter: int) -> void:
	get_tree().call_group("hud", "show_chapter_card", chapter)
	SaveManager.autosave.call_deferred("chapter_%d" % chapter)


## Teleports the player with a fade (used for the bunker stairs).
func travel(target: Vector3, look_target: Vector3, new_zone: String) -> void:
	player.frozen = true
	await ui.fade(1.0, 0.6)
	player.global_position = target
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.look_at_point(look_target)
	set_zone(new_zone)
	await get_tree().create_timer(0.3).timeout
	await ui.fade(0.0, 0.8)
	player.frozen = false


# --- Environment ------------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.035, 0.05)
	sky_mat.sky_horizon_color = Color(0.1, 0.12, 0.14)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	sky_mat.ground_horizon_color = Color(0.1, 0.12, 0.14)
	sky_mat.sun_angle_max = 8.0
	sky_mat.sun_curve = 0.2
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.46)
	env.ambient_light_energy = 0.46
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.35
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.19, 0.22)
	env.fog_density = 0.018
	env.fog_sky_affect = 0.85
	env.fog_aerial_perspective = 0.3
	# Thick low-lying fog that hugs the ground and the sea.
	env.fog_height = 4.0
	env.fog_height_density = 0.08
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.85
	env.adjustment_contrast = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.62, 0.72, 0.9)
	moon.light_energy = 0.36
	moon.rotation_degrees = Vector3(-34.0, 150.0, 0.0)
	moon.shadow_enabled = true
	moon.shadow_blur = 1.5
	moon.directional_shadow_max_distance = 70.0
	moon.light_angular_distance = 0.8
	add_child(moon)


func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	plane.subdivide_width = 120
	plane.subdivide_depth = 120
	var mat := ShaderMaterial.new()
	mat.shader = OCEAN_SHADER
	var ocean := MeshInstance3D.new()
	ocean.name = "Ocean"
	ocean.mesh = plane
	ocean.material_override = mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	ocean.position.y = -0.1


## Floating motes that catch the flashlight beam.
func _build_dust() -> void:
	_dust = GPUParticles3D.new()
	_dust.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_dust.amount = 220
	_dust.lifetime = 8.0
	_dust.preprocess = 8.0
	_dust.visibility_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 10, 24))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(10, 3, 10)
	pm.gravity = Vector3(0.05, -0.02, 0.03)
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.08
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	_dust.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.025, 0.025)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.9, 0.92, 0.9, 0.45)
	quad.material = m
	_dust.draw_pass_1 = quad
	add_child(_dust)


func _build_post_process() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_material = ShaderMaterial.new()
	post_material.shader = POST_SHADER
	rect.material = post_material
	layer.add_child(rect)


## "outside" or "bunker": lighting, fog and ambient audio per zone.
func set_zone(new_zone: String) -> void:
	zone = new_zone
	var inside := zone == "bunker"
	moon.visible = not inside
	env.fog_density = 0.012 if inside else 0.018
	env.fog_light_color = Color(0.08, 0.09, 0.09) if inside else Color(0.16, 0.19, 0.22)
	env.fog_height_density = 0.0 if inside else 0.08
	env.ambient_light_color = Color(0.4, 0.4, 0.38) if inside else Color(0.32, 0.38, 0.46)
	env.ambient_light_energy = 0.16 if inside else 0.46
	env.volumetric_fog_density = 0.012 if inside else 0.03
	_dust.amount_ratio = 0.5 if inside else 1.0
	AudioManager.set_hum(0.55 if inside else 0.0)
	# Once the finale theme has started, zone changes (or settings) must not replace it.
	if AudioManager.music_context_name() != "finale":
		AudioManager.music_context("bunker" if inside else "island", 8.0 if inside else 30.0)
	GameState.set_flag("in_bunker", inside)


## Graphics quality: 0 low, 1 medium, 2 high.
func apply_quality() -> void:
	var q: int = SettingsManager.data["graphics_quality"]
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = q == 2
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q == 0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.77, 1.0, 1.0][q]
	env.volumetric_fog_enabled = q >= 1
	env.volumetric_fog_albedo = Color(0.72, 0.77, 0.82)
	env.volumetric_fog_length = 56.0 if q == 2 else 36.0
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_detail_spread = 2.0
	env.ssao_enabled = q >= 1
	env.ssil_enabled = q == 2
	moon.shadow_enabled = q >= 1
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_dust.visible = q >= 1
	post_material.set_shader_parameter("grain", 0.03 if q == 0 else 0.045)
	if player and player.has_method("set_shadow_quality"):
		player.set_shadow_quality(q >= 1)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)
	set_zone(zone)


# --- Ambient direction -----------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	_dust.global_position = player.get_global_transform_interpolated().origin + Vector3(0, 1.2, 0)
	if zone == "outside":
		# Waves louder near the shore, wind louder on high ground.
		var d := Vector2(p.x, p.z).length()
		var shore := clampf(1.0 - (IslandTerrain.ISLAND_RADIUS - d) / 70.0, 0.0, 1.0)
		var height := clampf(p.y / 25.0, 0.0, 1.0)
		AudioManager.set_ambient(0.18 + shore * 0.55, 0.35 + height * 0.4)
	else:
		AudioManager.set_ambient(0.0, 0.0)
	# Radio interference shows up as faint picture distortion while the voice talks.
	var talking := DialogueSystem.is_active() and RadioSystem.is_on
	post_material.set_shader_parameter("distortion", 0.35 if talking else 0.0)
	_ambient_events(delta, p)
	_update_world_life(delta, p)


# --- Living world: weather, lightning, fireflies, distant sounds -----------------------

func _build_weather() -> void:
	_rain = GPUParticles3D.new()
	_rain.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_rain.amount = 1400
	_rain.lifetime = 1.1
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
	var rm := ParticleProcessMaterial.new()
	rm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rm.emission_box_extents = Vector3(14, 0.5, 14)
	rm.direction = Vector3(0.15, -1, 0.05)
	rm.spread = 3.0
	rm.initial_velocity_min = 16.0
	rm.initial_velocity_max = 20.0
	rm.gravity = Vector3(0, -9.8, 0)
	_rain.process_material = rm
	var streak := QuadMesh.new()
	streak.size = Vector2(0.015, 0.55)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	sm.albedo_color = Color(0.7, 0.75, 0.8, 0.28)
	streak.material = sm
	_rain.draw_pass_1 = streak
	add_child(_rain)

	_fireflies = GPUParticles3D.new()
	_fireflies.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fireflies.amount = 45
	_fireflies.lifetime = 9.0
	_fireflies.preprocess = 9.0
	_fireflies.visibility_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 12, 40))
	var fm := ParticleProcessMaterial.new()
	fm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	fm.emission_box_extents = Vector3(16, 1.5, 16)
	fm.gravity = Vector3.ZERO
	fm.initial_velocity_min = 0.1
	fm.initial_velocity_max = 0.35
	fm.turbulence_enabled = true
	fm.turbulence_noise_strength = 1.2
	fm.turbulence_noise_scale = 3.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.3, Color(1, 1, 1, 1))
	fade.add_point(0.7, Color(1, 1, 1, 0.2))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	fm.color_ramp = ramp
	_fireflies.process_material = fm
	var dot := SphereMesh.new()
	dot.radius = 0.03
	dot.height = 0.06
	dot.radial_segments = 6
	dot.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.albedo_color = Color(0.75, 1.0, 0.45)
	glow.emission_enabled = true
	glow.emission = Color(0.6, 1.0, 0.35)
	glow.emission_energy_multiplier = 5.0
	dot.material = glow
	_fireflies.draw_pass_1 = dot
	_fireflies.emitting = false
	add_child(_fireflies)


func _update_world_life(delta: float, p: Vector3) -> void:
	var outside := zone == "outside"
	var in_forest := outside and p.y > 3.0 and Vector2(p.x, p.z).length() < 140.0
	# Weather: long clear spells, shorter showers (from the forest chapter on).
	_weather_timer -= delta
	if _weather_timer <= 0.0:
		_raining = not _raining and GameState.chapter >= 2
		_weather_timer = randf_range(70.0, 130.0) if _raining else randf_range(150.0, 260.0)
	var rain_now := _raining and outside
	_rain.emitting = rain_now
	_rain.global_position = p + Vector3(0, 9, 0) + player.velocity * 0.4
	_fireflies.emitting = in_forest and not rain_now and SettingsManager.data["graphics_quality"] >= 1
	_fireflies.global_position = p + Vector3(0, 0.8, 0)
	AudioManager.set_weather(0.55 if rain_now else 0.0)
	env.fog_density = lerpf(env.fog_density, (0.024 if rain_now else 0.018) if outside else 0.012, delta * 0.2)
	# Lightning during rain: a double flash, thunder a moment later.
	if rain_now:
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(18.0, 40.0)
			_flash = 1.0
			var thunder := "thunder_%d" % randi_range(1, 3)
			get_tree().create_timer(randf_range(0.8, 2.6)).timeout.connect(func() -> void:
				AudioManager.play_sfx(thunder, -3.0))
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 3.0)
		var strobe := _flash * (1.0 if fmod(_flash, 0.5) > 0.2 else 0.35)
		moon.light_energy = 0.36 + strobe * 3.5
		env.ambient_light_energy = 0.46 + strobe * 1.4
	elif outside:
		moon.light_energy = 0.36
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.46, delta * 2.0)
	# A foghorn from somewhere out at sea.
	_foghorn_timer -= delta
	if _foghorn_timer <= 0.0:
		_foghorn_timer = randf_range(80.0, 150.0)
		if outside:
			var sea_dist := maxf(0.0, IslandTerrain.ISLAND_RADIUS - Vector2(p.x, p.z).length())
			AudioManager.play_sfx("foghorn", -6.0 - sea_dist / 12.0)
	# Old wood and steel settling around you.
	_creak_timer -= delta
	if _creak_timer <= 0.0:
		_creak_timer = randf_range(10.0, 25.0)
		var near_cabin := p.distance_to(chapter2.cabin_root.global_position) < 8.0
		if near_cabin or zone == "bunker":
			AudioManager.play_sfx("creak_%d" % randi_range(1, 2), -10.0, 0.1)
	# Near the core, once ECHO has spoken your name, you can hear your own heart.
	if zone == "bunker" and GameState.has_flag("identity_revealed") and not GameState.has_flag("ending"):
		var core := Chapter5Bunker.ORIGIN + Vector3(0, 0, -53)
		if p.distance_to(core) < 16.0:
			_heart_timer -= delta
			if _heart_timer <= 0.0:
				_heart_timer = 1.05
				AudioManager.play_sfx("heartbeat", -8.0)


## Story beats get a short piano phrase.
func _on_story_flag(flag: String, value: Variant) -> void:
	if flag == "identity_revealed" and value == true:
		AudioManager.music_context("finale", 4.0)
	if typeof(value) == TYPE_BOOL and value and flag in ["picked_supply_crate", "power_restored", "tower_active", "bunker_open", "core_door_open", "heard_relay"]:
		AudioManager.play_sfx("discover", -6.0)


## Occasional unsettling sounds once the voice has made contact.
func _ambient_events(delta: float, p: Vector3) -> void:
	if not GameState.has_flag("heard_first_transmission") or get_tree().paused or zone != "outside":
		return
	_event_timer -= delta
	if _event_timer > 0.0:
		return
	_event_timer = _rng.randf_range(50.0, 110.0)
	var a := _rng.randf() * TAU
	var pos := p + Vector3(cos(a) * 35.0, 0.0, sin(a) * 35.0)
	pos.y = terrain.height_at(pos.x, pos.z)
	AudioManager.play_at("thud", pos, 2.0)
