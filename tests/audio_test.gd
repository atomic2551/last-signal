extends Node
## Windowed real-time check of voice sequencing and ambient continuity during the first transmission.
##   godot --path . res://tests/audio_runner.tscn

var _t := 0.0
var _lines: Array = []


func _ready() -> void:
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("is_runner", true)
	if not has_meta("is_runner"):
		get_tree().root.add_child.call_deferred(runner)
		return
	_run.call_deferred()


func _process(delta: float) -> void:
	_t += delta


func _run() -> void:
	GameState.new_game()
	for i in 5:
		await get_tree().process_frame
	var world := get_tree().current_scene
	world.ui.intro._finish()
	AudioManager.stop_voice()
	print("voices: ", AudioManager._voices_by_profile)
	DialogueSystem.line_shown.connect(func(sp: String, text: String, _d: float) -> void:
		print("%6.2f  line  speaking=%s  %s: %s" % [_t, AudioManager.is_voice_speaking(), sp, text.left(40)]))
	DialogueSystem.choices_shown.connect(func(_c: Array) -> void:
		print("%6.2f  choices" % _t)
		get_tree().create_timer(1.0).timeout.connect(func() -> void: DialogueSystem.choose(0)))
	Inventory.add_item("radio")
	RadioSystem.set_on(true)
	RadioSystem.set_frequency(88.4)
	var am := AudioManager
	var silent_ticks := 0
	while not GameState.has_flag("ai_instructed") and _t < 120.0:
		await get_tree().create_timer(1.0).timeout
		var amb: bool = am._waves.playing and am._wind.playing
		if not amb:
			silent_ticks += 1
		print("%6.2f  ambient waves=%s wind=%s music=%s static=%s" % [_t, am._waves.playing, am._wind.playing, am._music.playing, am._static.playing])
	await get_tree().create_timer(4.0).timeout
	print("RESULT instructed=%s ambient_gaps=%d time=%.1f" % [GameState.has_flag("ai_instructed"), silent_ticks, _t])
	get_tree().quit()
