class_name PowerPanel
extends ModalPanel
## Power distribution (Puzzle 4): route a 9-unit bus between facility systems.
## The core door needs VENTILATION running at the same time (interlock).

const CAPACITY := 9
const SYSTEMS := [
	["lights", "LIGHTS", 2],
	["ventilation", "VENTILATION", 3],
	["archive", "ARCHIVE TERMINAL", 3],
	["door", "CORE BLAST DOOR", 4],
]

var _rows: Dictionary = {}
var _bar: ProgressBar
var _load_label: Label
var _status: Label


static func allocation() -> Dictionary:
	var a: Variant = GameState.get_flag("power_alloc", null)
	if typeof(a) != TYPE_DICTIONARY:
		return {"lights": true, "ventilation": false, "archive": false, "door": false}
	return a


static func is_on(system: String) -> bool:
	return bool(allocation().get(system, false))


static func used(a: Dictionary) -> int:
	var total := 0
	for s: Array in SYSTEMS:
		if a.get(s[0], false):
			total += int(s[2])
	return total


func _ready() -> void:
	super()
	var panel := centered_panel(Vector2(560, 0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UITheme.label("POWER DISTRIBUTION  //  BUS B", 13, UITheme.GREEN_DIM, UITheme.mono_font()))
	_bar = ProgressBar.new()
	_bar.max_value = CAPACITY
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 14)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.1, 0.14, 0.11)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UITheme.GREEN_DIM
	_bar.add_theme_stylebox_override("background", bg)
	_bar.add_theme_stylebox_override("fill", fill)
	v.add_child(_bar)
	_load_label = UITheme.label("", 14, UITheme.TEXT, UITheme.mono_font())
	v.add_child(_load_label)
	for s: Array in SYSTEMS:
		var b := UITheme.button("", _toggle.bind(str(s[0])))
		b.custom_minimum_size = Vector2(520, 44)
		b.add_theme_font_override("font", UITheme.mono_font())
		v.add_child(b)
		_rows[s[0]] = b
	_status = UITheme.label("", 13, UITheme.TEXT_DIM, UITheme.mono_font())
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_status)
	v.add_child(UITheme.button("Close", request_close))


func on_open() -> void:
	_status.text = "Select a system to switch it on or off."
	_refresh()


func _toggle(system: String) -> void:
	var a := allocation().duplicate()
	var want := not bool(a.get(system, false))
	a[system] = want
	if want and used(a) > CAPACITY:
		AudioManager.play_sfx("spark", -6.0)
		_status.text = tr("BUS OVERLOAD: %d / %d units. Switch something off first.") % [used(a), CAPACITY]
		return
	AudioManager.play_sfx("breaker", -4.0)
	GameState.set_flag("power_alloc", a)
	if system == "door" and want and not a.get("ventilation", false):
		_status.text = "CORE DOOR POWERED — INTERLOCK HOLDING: ventilation offline."
	elif a.get("door", false) and a.get("ventilation", false):
		_status.text = "CORE DOOR READY. Interlock released."
	else:
		_status.text = "%s %s." % [tr(_label_of(system)), tr("ONLINE") if want else tr("OFFLINE")]
	_refresh()


func _label_of(system: String) -> String:
	for s: Array in SYSTEMS:
		if s[0] == system:
			return str(s[1])
	return system


func _refresh() -> void:
	var a := allocation()
	var u := used(a)
	_bar.value = u
	_load_label.text = tr("LOAD  %d / %d UNITS") % [u, CAPACITY]
	for s: Array in SYSTEMS:
		var on := bool(a.get(s[0], false))
		(_rows[s[0]] as Button).text = "%s  %-18s %d u   %s" % ["■" if on else "□", tr(s[1]), s[2], tr("ONLINE") if on else tr("offline")]
