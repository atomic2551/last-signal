class_name LightFlicker
extends Node
## Animates the parent Light3D: "flicker" (failing bulb) or "blink" (beacon).

@export var mode: String = "flicker"
@export var base_energy: float = 1.0
@export var blink_period: float = 2.0

var _light: Light3D
var _timer := 0.0
var _off := false


func _ready() -> void:
	_light = get_parent() as Light3D
	if _light:
		base_energy = _light.light_energy


static func attach(light: Light3D, flicker_mode: String, period: float = 2.0) -> LightFlicker:
	var f := LightFlicker.new()
	f.mode = flicker_mode
	f.blink_period = period
	light.add_child(f)
	return f


func _process(delta: float) -> void:
	if _light == null:
		return
	_timer -= delta
	match mode:
		"blink":
			var phase := fmod(Time.get_ticks_msec() / 1000.0, blink_period) / blink_period
			_light.light_energy = base_energy if phase < 0.12 else 0.0
		_:
			if _timer <= 0.0:
				_off = randf() < 0.25
				_timer = randf_range(0.03, 0.12) if _off else randf_range(0.1, 1.6)
			_light.light_energy = base_energy * (0.05 if _off else randf_range(0.85, 1.0))
