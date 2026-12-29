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

	ui = UI_SCENE.instantiate()
	add_child(ui)
	ui.call("bind_player", player)

	SettingsManager.settings_changed.connect(apply_quality)
	GameState.chapter_changed.connect(_on_chapter_changed)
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
	GameState.set_flag("in_bunker", inside)


## Graphics quality: 0 low, 1 medium, 2 high.
func apply_quality() -> void:
	var q: int = SettingsManager.data["graphics_quality"]
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = [0.75, 1.0, 1.0][q]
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
	_dust.global_position = p + Vector3(0, 1.2, 0)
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
