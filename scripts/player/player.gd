extends CharacterBody3D
## First-person controller: movement, sprint/stamina, crouch, flashlight with battery, interaction.

signal prompt_changed(text: String)
signal message(text: String)
signal battery_changed(value: float)
signal stamina_changed(value: float)
signal flashlight_toggled(on: bool)

const WALK_SPEED := 3.2
const SPRINT_SPEED := 5.6
const CROUCH_SPEED := 1.6
const ACCEL := 10.0
const AIR_ACCEL := 2.0
const GRAVITY := 18.0
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const EYE_OFFSET := 0.15
const INTERACT_RANGE := 2.6
## Battery percent lost per second with the flashlight on.
const BATTERY_DRAIN := 0.35
const STAMINA_DRAIN := 20.0
const STAMINA_REGEN := 12.0
const WATER_SLOW_Y := -0.5
const WATER_LIMIT_Y := -1.3

var battery: float = 100.0
var stamina: float = 100.0
var flashlight_on: bool = false
var crouching: bool = false
## Cinematics and UI can freeze the player.
var frozen: bool = false

var _head: Node3D
var _camera: Camera3D
var _flash_pivot: Node3D
var _flashlight: SpotLight3D
var _spill: OmniLight3D
var _ray: RayCast3D
var _ceiling_ray: RayCast3D
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _pitch := 0.0
var _height := STAND_HEIGHT
var _bob_t := 0.0
var _bob_offset := Vector3.ZERO
var _step_dist := 0.0
var _focused: Object = null
var _last_prompt := ""
var _safe_position := Vector3.ZERO
var _safe_timer := 0.0
var _water_cooldown := 0.0
var _flicker_t := 0.0
var _exhausted := false


func _ready() -> void:
	add_to_group("player")
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.4
	_build()
	_safe_position = global_position


func _build() -> void:
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.35
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT * 0.5
	add_child(_shape)

	_head = Node3D.new()
	_head.position.y = STAND_HEIGHT - EYE_OFFSET
	add_child(_head)

	_camera = Camera3D.new()
	_camera.fov = 75.0
	_camera.near = 0.05
	_camera.far = 600.0
	_camera.current = true
	# The camera follows the interpolated head every rendered frame (smooth at any
	# refresh rate) but takes yaw/pitch directly, so mouse look has no added lag.
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_head.add_child(_camera)

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -INTERACT_RANGE)
	_ray.collision_mask = 1 | 2
	_ray.add_exception(self)
	_camera.add_child(_ray)

	_ceiling_ray = RayCast3D.new()
	_ceiling_ray.position.y = CROUCH_HEIGHT
	_ceiling_ray.target_position = Vector3(0, STAND_HEIGHT - CROUCH_HEIGHT + 0.1, 0)
	_ceiling_ray.add_exception(self)
	add_child(_ceiling_ray)

	# The flashlight lags slightly behind the camera for a hand-held feel.
	_flash_pivot = Node3D.new()
	_flash_pivot.top_level = true
	_flash_pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_flash_pivot)
	_flashlight = SpotLight3D.new()
	_flashlight.light_color = Color(1.0, 0.94, 0.82)
	_flashlight.light_energy = 4.0
	_flashlight.spot_range = 32.0
	_flashlight.spot_angle = 24.0
	_flashlight.spot_angle_attenuation = 0.9
	_flashlight.spot_attenuation = 0.7
	_flashlight.shadow_enabled = true
	_flashlight.light_volumetric_fog_energy = 1.6
	_flashlight.visible = false
	_flash_pivot.add_child(_flashlight)
	_spill = OmniLight3D.new()
	_spill.light_color = Color(1.0, 0.94, 0.82)
	_spill.light_energy = 0.25
	_spill.omni_range = 4.0
	_spill.visible = false
	_flash_pivot.add_child(_spill)


# --- Input ----------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if frozen or GameState.is_input_blocked():
		return
	var motion := event as InputEventMouseMotion
	if motion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens := SettingsManager.mouse_sensitivity()
		rotate_y(-motion.relative.x * sens)
		_pitch = clampf(_pitch - motion.relative.y * sens, deg_to_rad(-85.0), deg_to_rad(85.0))
		_head.rotation.x = _pitch
	elif event.is_action_pressed("interact"):
		_try_interact()
	elif event.is_action_pressed("flashlight"):
		toggle_flashlight()
	elif event.is_action_pressed("radio"):
		if RadioSystem.has_radio():
			RadioSystem.toggle()
		else:
			show_message("You have no radio.")


func _try_interact() -> void:
	if _focused and is_instance_valid(_focused) and _focused.has_method("interact"):
		_focused.interact(self)


# --- Physics --------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var can_move := not frozen and not GameState.is_input_blocked()
	var input := Vector2.ZERO
	if can_move:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	_update_crouch(delta, can_move and Input.is_action_pressed("crouch"))

	var sprinting := can_move and Input.is_action_pressed("sprint") and input.y < 0.0 \
		and not crouching and not _exhausted
	var speed := WALK_SPEED
	if crouching:
		speed = CROUCH_SPEED
	elif sprinting:
		speed = SPRINT_SPEED
	var in_water := global_position.y < WATER_SLOW_Y
	if in_water:
		speed *= 0.45
		sprinting = false
	_update_stamina(delta, sprinting and input.length() > 0.1)

	var dir := (transform.basis * Vector3(input.x, 0.0, input.y)).normalized()
	var accel := ACCEL if is_on_floor() else AIR_ACCEL
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(accel * delta, 0.0, 1.0))
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.5
	move_and_slide()

	_update_bob_and_steps(delta)
	_update_water(delta)


func _update_crouch(delta: float, want_crouch: bool) -> void:
	if not want_crouch and crouching and _ceiling_ray.is_colliding():
		want_crouch = true
	crouching = want_crouch
	var target := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_height = move_toward(_height, target, delta * 4.0)
	_capsule.height = _height
	_shape.position.y = _height * 0.5
	_head.position.y = _height - EYE_OFFSET


func _update_stamina(delta: float, sprinting: bool) -> void:
	var old := stamina
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		if stamina <= 0.0:
			_exhausted = true
	else:
		stamina = minf(100.0, stamina + STAMINA_REGEN * delta)
		if stamina > 35.0:
			_exhausted = false
	if not is_equal_approx(old, stamina):
		stamina_changed.emit(stamina)


func _update_bob_and_steps(delta: float) -> void:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.3:
		_bob_t += delta * hspeed * 2.2
		_step_dist += hspeed * delta
		var stride := 1.1 if crouching else (1.9 if hspeed > 4.5 else 1.6)
		if _step_dist >= stride:
			_step_dist = 0.0
			var vol := -17.0 if crouching else (-7.0 if hspeed > 4.5 else -10.0)
			AudioManager.play_step(_surface(), vol)
	else:
		_bob_t = lerpf(_bob_t, roundf(_bob_t / PI) * PI, delta * 6.0)
	var amp := 0.035 if hspeed > 4.5 else 0.022
	_bob_offset = Vector3(cos(_bob_t * 0.5) * amp * 0.5, absf(sin(_bob_t)) * amp, 0.0)


## What the player is standing on, for footstep sounds.
func _surface() -> String:
	if GameState.has_flag("in_bunker"):
		return "metal"
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			var col := c.get_collider()
			if col and col.has_meta("surface"):
				return str(col.get_meta("surface"))
			break
	return "sand" if global_position.y < 1.9 else "grass"


func _update_water(delta: float) -> void:
	_water_cooldown = maxf(0.0, _water_cooldown - delta)
	_safe_timer += delta
	if is_on_floor() and global_position.y > 0.2 and _safe_timer > 1.0:
		_safe_timer = 0.0
		_safe_position = global_position
	if global_position.y < WATER_LIMIT_Y and _water_cooldown <= 0.0:
		_water_cooldown = 2.0
		global_position = _safe_position
		velocity = Vector3.ZERO
		reset_physics_interpolation()
		show_message("The freezing water forces you back to shore.")
	elif global_position.y < WATER_SLOW_Y and _water_cooldown <= 0.0:
		_water_cooldown = 6.0
		show_message("The water is ice-cold.")


func _process(delta: float) -> void:
	_update_camera()
	_update_flashlight(delta)
	_update_focus()


func _update_camera() -> void:
	var head := _head.get_global_transform_interpolated()
	var basis := Basis.from_euler(Vector3(_pitch, rotation.y, 0.0))
	_camera.global_transform = Transform3D(basis, head.origin + basis * _bob_offset)


func _update_flashlight(delta: float) -> void:
	var cam_basis := _camera.global_basis.orthonormalized()
	_flash_pivot.global_position = _camera.global_position + cam_basis * Vector3(0.18, -0.15, 0.0)
	var t := clampf(delta * 14.0, 0.0, 1.0)
	_flash_pivot.global_basis = _flash_pivot.global_basis.orthonormalized().slerp(cam_basis, t)
	if not flashlight_on:
		return
	battery = maxf(0.0, battery - BATTERY_DRAIN * delta)
	battery_changed.emit(battery)
	var energy := 4.0
	if battery < 15.0:
		# Weak battery: dim and flicker.
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			_flicker_t = randf_range(0.05, 0.4)
		energy = lerpf(0.6, 3.0, battery / 15.0) * (0.3 if _flicker_t < 0.08 else 1.0)
	_flashlight.light_energy = energy
	if battery <= 0.0:
		set_flashlight(false)
		if Inventory.has_item("battery"):
			show_message("The flashlight died. Open the inventory [I] to replace the battery.")
		else:
			show_message("The flashlight died. You need a battery.")


func _update_focus() -> void:
	var target: Object = null
	if not frozen and not GameState.is_input_blocked() and _ray.is_colliding():
		var c := _ray.get_collider()
		if c and c.has_method("interact") and (not c.has_method("can_interact") or c.can_interact()):
			target = c
	_focused = target
	var prompt := ""
	if target and target.has_method("get_prompt"):
		prompt = target.get_prompt()
	if prompt != _last_prompt:
		_last_prompt = prompt
		prompt_changed.emit(prompt)


# --- Flashlight -----------------------------------------------------------------

func toggle_flashlight() -> void:
	if not Inventory.has_item("flashlight"):
		show_message("You have no flashlight.")
		return
	if not flashlight_on and battery <= 0.0:
		AudioManager.play_sfx("click", -6.0)
		show_message("Dead battery.")
		return
	set_flashlight(not flashlight_on)


func set_flashlight(on: bool) -> void:
	flashlight_on = on
	_flashlight.visible = on
	_spill.visible = on
	_flashlight.light_energy = 4.0
	AudioManager.play_sfx("click", -4.0)
	flashlight_toggled.emit(on)


func use_battery() -> bool:
	if not Inventory.has_item("battery"):
		return false
	if battery >= 99.0:
		show_message("The flashlight battery is already full.")
		return false
	Inventory.remove_item("battery")
	battery = 100.0
	battery_changed.emit(battery)
	show_message("Battery replaced.")
	return true


func set_shadow_quality(enabled: bool) -> void:
	_flashlight.shadow_enabled = enabled


# --- Helpers --------------------------------------------------------------------

func show_message(text: String) -> void:
	message.emit(text)


func get_camera() -> Camera3D:
	return _camera


func look_at_point(point: Vector3) -> void:
	var flat := Vector3(point.x, global_position.y, point.z)
	if flat.distance_to(global_position) > 0.01:
		look_at(flat, Vector3.UP)
	var eye := _head.global_position
	var d := point - eye
	_pitch = clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-85.0), deg_to_rad(85.0))
	_head.rotation.x = _pitch
	_update_camera()


func to_dict() -> Dictionary:
	return {
		"position": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"pitch": _pitch,
		"battery": battery,
		"stamina": stamina,
		"flashlight_on": flashlight_on,
	}


func from_dict(d: Dictionary) -> void:
	var p: Array = d.get("position", [global_position.x, global_position.y, global_position.z])
	global_position = Vector3(float(p[0]), float(p[1]) + 0.1, float(p[2]))
	reset_physics_interpolation()
	_safe_position = global_position
	rotation.y = float(d.get("yaw", 0.0))
	_pitch = float(d.get("pitch", 0.0))
	_head.rotation.x = _pitch
	battery = float(d.get("battery", 100.0))
	stamina = float(d.get("stamina", 100.0))
	battery_changed.emit(battery)
	if bool(d.get("flashlight_on", false)) and Inventory.has_item("flashlight") and battery > 0.0:
		flashlight_on = true
		_flashlight.visible = true
		_spill.visible = true
		flashlight_toggled.emit(true)
