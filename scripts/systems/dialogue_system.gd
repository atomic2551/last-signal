extends Node
## Runs state-based dialogue nodes from RadioDB: timed lines, choices, effects and chaining.

signal line_shown(speaker: String, text: String, duration: float)
signal choices_shown(choices: Array)
signal choices_cleared
signal dialogue_finished(entry_id: String)
signal dialogue_interrupted(entry_id: String)

## Longest wait allowed for text-to-speech to finish a line.
const TTS_GRACE := 15.0

var entry_id: String = ""
var node_id: String = ""
var voice: String = "ai"
var _node: Dictionary = {}
var _line_index: int = -1
var _timer: float = 0.0
var _grace: float = 0.0
var _waiting_choice: bool = false
var _choices: Array = []
## Speaker lines waiting for the current conversation to end: [[id, voice], ...].
var _queue: Array = []


func is_active() -> bool:
	return entry_id != ""


func is_waiting_choice() -> bool:
	return _waiting_choice


func start(id: String, voice_profile: String = "ai") -> void:
	if is_active():
		stop()
	entry_id = id
	voice = voice_profile
	_enter_node(id)


## Starts now if idle, otherwise after the current conversation (facility speakers).
func play_when_free(id: String, voice_profile: String = "ai") -> void:
	if not is_active():
		start(id, voice_profile)
	else:
		_queue.append([id, voice_profile])


func clear_queue() -> void:
	_queue.clear()


func stop() -> void:
	if not is_active():
		return
	var old := entry_id
	_clear()
	AudioManager.stop_voice()
	dialogue_interrupted.emit(old)


func choose(index: int) -> void:
	if not _waiting_choice or index < 0 or index >= _choices.size():
		return
	var choice: Dictionary = _choices[index]
	_waiting_choice = false
	_choices = []
	choices_cleared.emit()
	_apply_effects(choice)
	var next_id: String = str(choice.get("next", ""))
	if next_id != "":
		_enter_node(next_id)
	else:
		_finish()


func _enter_node(id: String) -> void:
	node_id = id
	_node = RadioDB.node(id)
	if _node.is_empty():
		push_warning("Dialogue node not found: %s" % id)
		_finish()
		return
	_line_index = -1
	_next_line()


## A line is [speaker, text] or [speaker, text, {"requires": [...], "excludes": [...]}];
## lines whose conditions fail are skipped. A Dictionary line
## {"speaker", "text", "sound", "wait"} plays a sound through the radio instead of a voice.
func _next_line() -> void:
	_line_index += 1
	var lines: Array = _node.get("lines", [])
	while _line_index < lines.size() and not _line_allowed(lines[_line_index]):
		_line_index += 1
	if _line_index < lines.size():
		var entry: Variant = lines[_line_index]
		if entry is Dictionary:
			var d: Dictionary = entry
			AudioManager.play_radio_sound(str(d.get("sound", "")))
			_timer = float(d.get("wait", 5.0))
			_grace = 0.0
			line_shown.emit(str(d.get("speaker", "")), str(d.get("text", "")), _timer)
			return
		var line: Array = entry
		var speaker: String = str(line[0])
		var text: String = str(line[1])
		_grace = TTS_GRACE
		AudioManager.speak(text, str(_node.get("voice", voice)))
		# With a voice, the line ends when speech ends (plus a breath); otherwise reading time.
		var reading := 1.6 + text.length() * 0.06
		_timer = 0.9 if AudioManager.is_voice_speaking() else reading
		line_shown.emit(speaker, text, reading)
		return
	_end_of_node()


func _line_allowed(entry: Variant) -> bool:
	if entry is Array and (entry as Array).size() > 2 and entry[2] is Dictionary:
		var c: Dictionary = entry[2]
		return GameState.check_conditions(c.get("requires", []), c.get("excludes", []))
	return true


func _end_of_node() -> void:
	_apply_effects(_node)
	var choices: Array = _node.get("choices", [])
	if not choices.is_empty():
		_waiting_choice = true
		_choices = choices
		choices_shown.emit(choices)
		return
	var next_id: String = str(_node.get("next", ""))
	if next_id != "":
		_enter_node(next_id)
	else:
		_finish()


func _apply_effects(d: Dictionary) -> void:
	for f: String in d.get("set_flags", []):
		GameState.set_flag(f)
	GameState.add_trust(int(d.get("trust", 0)))
	var objective: String = str(d.get("objective", ""))
	if objective != "":
		QuestSystem.set_objective(objective)
	var item: String = str(d.get("give_item", ""))
	if item != "" and not Inventory.has_item(item):
		Inventory.add_item(item)


func _finish() -> void:
	var old := entry_id
	_clear()
	dialogue_finished.emit(old)
	if not _queue.is_empty() and not is_active():
		var next: Array = _queue.pop_front()
		start(str(next[0]), str(next[1]))


func _clear() -> void:
	entry_id = ""
	node_id = ""
	_node = {}
	_line_index = -1
	_waiting_choice = false
	if not _choices.is_empty():
		_choices = []
		choices_cleared.emit()


func _process(delta: float) -> void:
	if not is_active() or _waiting_choice:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	# Let text-to-speech finish the sentence, but never hang forever.
	if AudioManager.is_voice_speaking() and _grace > 0.0:
		_grace -= delta
		return
	_next_line()


func _unhandled_input(event: InputEvent) -> void:
	if not _waiting_choice:
		return
	for i in 3:
		if event.is_action_pressed("choice_%d" % (i + 1)):
			choose(i)
			get_viewport().set_input_as_handled()
			return
