class_name RadioDB
## Radio stations and state-based dialogue nodes.
##
## Station: freq, name, source (world position), range, min_strength,
##   requires (flags needed before the station transmits), voice, messages (entry node ids, priority order).
## Node: lines [[speaker, text], ...], optional requires/excludes, choices, next,
##   set_flags, objective, give_item, trust, repeat, cooldown, call (announce as incoming call).

const FREQ_MIN := 87.5
const FREQ_MAX := 108.0
## How far off-frequency (MHz) a station can still be heard.
const TUNE_WIDTH := 0.35

const STATIONS := {
	"voice": {
		"freq": 88.4, "name": "UNKNOWN VOICE",
		"source": Vector3(-20.0, 0.0, -110.0), "range": 420.0, "min_strength": 0.45,
		"requires": [], "voice": "ai",
		"messages": [
			"ai_first_contact", "ai_nervous_bottle", "ai_disobey_wreck",
			"ai_ch2_forest", "ai_ch1_idle",
		],
	},
	"archive": {
		"freq": 91.7, "name": "ARCHIVE LOOP",
		"source": Vector3(-95.0, 0.0, -20.0), "range": 200.0, "min_strength": 0.0,
		"requires": ["station_archive_online"], "voice": "scientist",
		"messages": [],
	},
	"warning": {
		"freq": 96.2, "name": "WEAK CARRIER",
		"source": Vector3(36.0, 0.0, 157.0), "range": 48.0, "min_strength": 0.0,
		"requires": [], "voice": "okafor",
		"messages": ["warn_wreck"],
	},
	"lab": {
		"freq": 103.5, "name": "LAB CHANNEL",
		"source": Vector3(-20.0, 0.0, -110.0), "range": 160.0, "min_strength": 0.0,
		"requires": ["station_lab_online"], "voice": "scientist",
		"messages": [],
	},
	"secret": {
		"freq": 108.0, "name": "???",
		"source": Vector3(-20.0, 0.0, -110.0), "range": 120.0, "min_strength": 0.0,
		"requires": ["station_secret_online"], "voice": "ai",
		"messages": [],
	},
}

## Voice profile -> TTS pitch and rate.
const VOICES := {
	"ai": {"pitch": 0.82, "rate": 0.92},
	"okafor": {"pitch": 1.2, "rate": 1.0},
	"scientist": {"pitch": 1.0, "rate": 1.0},
}

const NODES := {
	# --- 88.4 : the voice --------------------------------------------------
	"ai_first_contact": {
		"requires": ["has_radio"],
		"lines": [
			["VOICE", "...can anyone hear me? Please hurry. I'm still here."],
			["VOICE", "...wait. Someone is there. I can hear your receiver breathing."],
			["VOICE", "You came. After all this time, someone actually came."],
		],
		"set_flags": ["heard_first_transmission"],
		"choices": [
			{"text": "Who are you?", "next": "ai_who", "trust": 1},
			{"text": "Where are you?", "next": "ai_where"},
			{"text": "[Stay silent]", "next": "ai_silent", "trust": -1, "set_flags": ["stayed_silent"]},
		],
	},
	"ai_who": {
		"lines": [
			["VOICE", "My name doesn't matter yet. I worked at the station."],
			["VOICE", "When everything stopped, I stayed. Everyone else is gone."],
		],
		"next": "ai_instructions",
	},
	"ai_where": {
		"lines": [
			["VOICE", "Underground. North of you, past the forest."],
			["VOICE", "The power died years ago. I've been running on almost nothing."],
		],
		"next": "ai_instructions",
	},
	"ai_silent": {
		"lines": [
			["VOICE", "You don't have to speak. Just listen. I know how this sounds."],
		],
		"next": "ai_instructions",
	},
	"ai_instructions": {
		"lines": [
			["VOICE", "There is a technician's cabin in the forest. Tools, fuses, maybe a generator."],
			["VOICE", "Follow the path north from the beach. Please — stay away from the old boat on the east rocks."],
			["VOICE", "The rocks there are... unstable."],
		],
		"set_flags": ["ai_instructed"],
		"objective": "go_north",
	},
	"ai_nervous_bottle": {
		"requires": ["heard_first_transmission", "read_note_bottle"],
		"call": true,
		"lines": [
			["VOICE", "You found something. I can hear the paper in your hands."],
			["VOICE", "Whatever it says... it was written by frightened people. Fear makes people say terrible things."],
			["VOICE", "Let's not dwell on it. The path north. Please."],
		],
		"trust": -1,
	},
	"ai_disobey_wreck": {
		"requires": ["ai_instructed", "visited_wreck"],
		"call": true,
		"lines": [
			["VOICE", "You went to the old boat. I asked you not to."],
			["VOICE", "...I'm sorry. I'm not angry. People got hurt there. I don't want that to be you."],
		],
		"choices": [
			{"text": "What happened on that boat?", "next": "ai_wreck_deflect", "set_flags": ["asked_about_wreck"]},
			{"text": "I'll go north.", "next": "ai_wreck_thanks", "trust": 1},
		],
	},
	"ai_wreck_deflect": {
		"lines": [
			["VOICE", "An accident. The engine failed during the evacuation."],
			["VOICE", "They walked back to the station. They were... very cold. Can we talk about the cabin instead?"],
		],
		"trust": -1,
	},
	"ai_wreck_thanks": {
		"lines": [["VOICE", "Thank you. I'll be here. I'm always here."]],
	},
	"ai_ch2_forest": {
		"requires": ["chapter1_complete"],
		"lines": [
			["VOICE", "You made it to the trees. The cabin is west of the path. Look for the generator shed."],
		],
		"objective": "find_cabin",
	},
	"ai_ch1_idle": {
		"requires": ["ai_instructed"],
		"excludes": ["chapter1_complete"],
		"repeat": true,
		"cooldown": 45.0,
		"lines": [["VOICE", "North. Past the trees. I'll stay on this frequency."]],
	},
	# --- 96.2 : hidden warning near the wreck --------------------------------
	"warn_wreck": {
		"lines": [
			["DISTORTED VOICE", "...if anyone finds this... the voice on 88.4... it is not one of us."],
			["DISTORTED VOICE", "...do not restore the tower... do not give it a way out..."],
			["DISTORTED VOICE", "...Okafor, Kestrel Station... day four..."],
		],
		"set_flags": ["heard_warning_1"],
		"give_item": "rec_warning_1",
	},
}


static func node(id: String) -> Dictionary:
	return NODES.get(id, {})
