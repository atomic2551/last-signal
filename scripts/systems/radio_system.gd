extends Node
## Portable radio: frequency tuning, distance-based signal strength, static and station dialogue.

signal radio_toggled(is_on: bool)
signal frequency_changed(freq: float)
signal signal_updated(strength: float, clarity: float, station_name: String)
signal incoming_call(freq: float)

## Clarity needed before a station starts talking.
const LOCK_CLARITY := 0.55
## Clarity below which a running transmission breaks up.
const DROP_CLARITY := 0.3
const DROP_TIME := 1.5

var is_on: bool = false
var frequency: float = 90.0
var played: Array[String] = []
var _cooldowns: Dictionary = {}
var _locked_station: String = ""
var _drop_timer: float = 0.0
var _talking_station: String = ""
var _pending_call: String = ""
## Quiet time after a transmission before repeatable filler may play.
var _quiet := 0.0
var clarity: float = 0.0
var strength: float = 0.0


func _ready() -> void:
	GameState.flag_changed.connect(_on_flag_changed)
	DialogueSystem.dialogue_finished.connect(_on_dialogue_finished)
	DialogueSystem.dialogue_interrupted.connect(_on_dialogue_interrupted)


func reset() -> void:
	set_on(false)
	frequency = 90.0
	played.clear()
	_cooldowns.clear()
	_locked_station = ""
	_talking_station = ""
	_pending_call = ""


func has_radio() -> bool:
	return Inventory.has_item("radio")


func toggle() -> void:
	set_on(not is_on)


func set_on(value: bool) -> void:
	if value and not has_radio():
		return
	if value == is_on:
		return
	is_on = value
	if not is_on and _talking_station != "":
		DialogueSystem.stop()
	if is_on:
		_pending_call = ""
	AudioManager.set_radio_active(is_on)
	AudioManager.play_sfx("click")
	radio_toggled.emit(is_on)


func tune(delta_mhz: float) -> void:
	set_frequency(frequency + delta_mhz)


func set_frequency(f: float) -> void:
	f = clampf(snappedf(f, 0.1), RadioDB.FREQ_MIN, RadioDB.FREQ_MAX)
	if is_equal_approx(f, frequency):
		return
	frequency = f
	AudioManager.play_sfx("tick")
	frequency_changed.emit(frequency)


func _process(delta: float) -> void:
	_quiet = maxf(0.0, _quiet - delta)
	for k: String in _cooldowns.keys():
		_cooldowns[k] = float(_cooldowns[k]) - delta
	if not is_on:
		return
	var best := ""
	var best_clarity := 0.0
	var best_strength := 0.0
	for key: String in RadioDB.STATIONS:
		var st: Dictionary = RadioDB.STATIONS[key]
		var s := station_strength(key)
		var tune_factor := clampf(1.0 - absf(frequency - float(st["freq"])) / RadioDB.TUNE_WIDTH, 0.0, 1.0)
		var c := s * tune_factor
		if c > best_clarity:
			best_clarity = c
			best_strength = s
			best = key
	clarity = best_clarity
	strength = best_strength
	var label := ""
	if best != "" and clarity > 0.15:
		label = str(RadioDB.STATIONS[best]["name"])
	AudioManager.set_radio_clarity(clarity)
	signal_updated.emit(strength, clarity, label)
	_update_transmission(best, delta)


func station_strength(key: String) -> float:
	var st: Dictionary = RadioDB.STATIONS[key]
	if not GameState.check_conditions(st.get("requires", []), []):
		return 0.0
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return float(st["min_strength"])
	var src: Vector3 = st["source"]
	var d := Vector2(player.global_position.x - src.x, player.global_position.z - src.z).length()
	var t := clampf(1.0 - d / float(st["range"]), 0.0, 1.0)
	return lerpf(float(st["min_strength"]), 1.0, t)


func _update_transmission(best: String, delta: float) -> void:
	if _talking_station != "":
		if best == _talking_station and clarity >= DROP_CLARITY:
			_drop_timer = 0.0
		else:
			_drop_timer += delta
			if _drop_timer > DROP_TIME:
				DialogueSystem.stop()
		return
	if best == "" or clarity < LOCK_CLARITY or DialogueSystem.is_active():
		return
	var msg := next_message(best)
	if msg == "":
		return
	_talking_station = best
	_drop_timer = 0.0
	AudioManager.play_sfx("lock")
	DialogueSystem.start(msg, str(RadioDB.STATIONS[best].get("voice", "ai")))


## Returns the first message of a station whose conditions are met, or "".
func next_message(station_key: String) -> String:
	var st: Dictionary = RadioDB.STATIONS[station_key]
	for id: String in st.get("messages", []):
		var n := RadioDB.node(id)
		if id in played and not n.get("repeat", false):
			continue
		if float(_cooldowns.get(id, 0.0)) > 0.0:
			continue
		if n.get("repeat", false) and _quiet > 0.0:
			continue
		if GameState.check_conditions(n.get("requires", []), n.get("excludes", [])):
			return id
	return ""


func _on_dialogue_finished(id: String) -> void:
	if _talking_station == "":
		return
	_talking_station = ""
	_quiet = 30.0
	if id not in played:
		played.append(id)
	var n := RadioDB.node(id)
	if n.get("repeat", false):
		_cooldowns[id] = float(n.get("cooldown", 30.0))
	GameState.set_flag("played_" + id)


func _on_dialogue_interrupted(_id: String) -> void:
	if _talking_station != "":
		_talking_station = ""
		AudioManager.play_sfx("drop")


## Announce urgent messages ("calls") when the flags they need become true.
func _on_flag_changed(_flag: String, _value: Variant) -> void:
	if not has_radio():
		return
	for key: String in RadioDB.STATIONS:
		var st: Dictionary = RadioDB.STATIONS[key]
		var msg := next_message(key)
		if msg == "" or not RadioDB.node(msg).get("call", false):
			continue
		if is_on and _talking_station == key:
			continue
		if _pending_call == msg:
			continue
		_pending_call = msg
		AudioManager.play_sfx("call")
		incoming_call.emit(float(st["freq"]))
		return


func to_dict() -> Dictionary:
	return {"frequency": frequency, "played": played.duplicate()}


func from_dict(d: Dictionary) -> void:
	frequency = float(d.get("frequency", 90.0))
	played.clear()
	for id: Variant in d.get("played", []):
		played.append(str(id))
