extends Node3D
## Game world root: builds the island, lighting, fog, chapter content, player and UI,
## then either starts a new game (intro) or restores a save.

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const UI_SCENE := preload("res://scenes/ui/game_ui.tscn")
const OCEAN_SHADER := preload("res://shaders/ocean.gdshader")

var terrain: IslandTerrain
var chapter1: Chapter1Beach
var player: CharacterBody3D
var ui: CanvasLayer
var env: Environment
var moon: DirectionalLight3D
var _event_timer := 40.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "Island"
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
	chapter1 = Chapter1Beach.new()
	chapter1.name = "Chapter1Beach"
	add_child(chapter1)
	chapter1.build(terrain)

	player = PLAYER_SCENE.instantiate()
	add_child(player)
	player.global_position = chapter1.spawn_point()
	player.look_at_point(Chapter1Beach.BOAT_POS + Vector3(0, 1.0, 0))

	ui = UI_SCENE.instantiate()
	add_child(ui)
	ui.call("bind_player", player)

	SettingsManager.settings_changed.connect(apply_quality)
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
	ui.call("show_loaded", QuestSystem.current_text())
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# --- Environment ------------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.04, 0.05)
	sky_mat.sky_horizon_color = Color(0.09, 0.11, 0.12)
	sky_mat.ground_bottom_color = Color(0.02, 0.02, 0.02)
	sky_mat.ground_horizon_color = Color(0.09, 0.11, 0.12)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.44)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.16, 0.19, 0.21)
	env.fog_density = 0.028
	env.fog_sky_affect = 1.0
	env.fog_aerial_perspective = 0.2
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.8
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = Color(0.6, 0.7, 0.85)
	moon.light_energy = 0.22
	moon.rotation_degrees = Vector3(-38.0, 150.0, 0.0)
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)


func _build_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900, 900)
	plane.subdivide_width = 90
	plane.subdivide_depth = 90
	var mat := ShaderMaterial.new()
	mat.shader = OCEAN_SHADER
	var ocean := MeshInstance3D.new()
	ocean.name = "Ocean"
	ocean.mesh = plane
	ocean.material_override = mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	ocean.position.y = -0.1


## Graphics quality: 0 low, 1 medium, 2 high.
func apply_quality() -> void:
	var q: int = SettingsManager.data["graphics_quality"]
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.scaling_3d_scale = [0.75, 1.0, 1.0][q]
	env.volumetric_fog_enabled = q >= 1
	env.volumetric_fog_density = 0.035 if q == 2 else 0.025
	env.volumetric_fog_albedo = Color(0.7, 0.75, 0.8)
	env.volumetric_fog_length = 48.0 if q == 2 else 32.0
	env.volumetric_fog_anisotropy = 0.5
	env.fog_density = 0.028 if q == 0 else 0.018
	env.ssao_enabled = q == 2
	moon.shadow_enabled = q >= 1
	if player and player.has_method("set_shadow_quality"):
		player.set_shadow_quality(q >= 1)
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096][q], true)


# --- Ambient direction -----------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	var p := player.global_position
	# Waves get louder near the shore, wind louder on high ground.
	var d := Vector2(p.x, p.z).length()
	var shore := clampf(1.0 - (IslandTerrain.ISLAND_RADIUS - d) / 70.0, 0.0, 1.0)
	var height := clampf(p.y / 25.0, 0.0, 1.0)
	AudioManager.set_ambient(0.15 + shore * 0.75, 0.35 + height * 0.5)
	_ambient_events(delta, p)


## Occasional unsettling sounds once the voice has made contact.
func _ambient_events(delta: float, p: Vector3) -> void:
	if not GameState.has_flag("heard_first_transmission") or get_tree().paused:
		return
	_event_timer -= delta
	if _event_timer > 0.0:
		return
	_event_timer = _rng.randf_range(50.0, 110.0)
	var a := _rng.randf() * TAU
	var pos := p + Vector3(cos(a) * 35.0, 0.0, sin(a) * 35.0)
	pos.y = terrain.height_at(pos.x, pos.z)
	AudioManager.play_at("thud", pos, 2.0)
