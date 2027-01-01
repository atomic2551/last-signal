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

## Underground facility origin (see Chapter5Bunker.ORIGIN).
const BUNKER := Vector3(600.0, 0.0, 600.0)

const STATIONS := {
	"voice": {
		"freq": 88.4, "name": "UNKNOWN VOICE",
		"source": Vector3(-20.0, 0.0, -110.0), "range": 420.0, "min_strength": 0.45,
		"requires": [], "voice": "ai",
		"messages": [
			"ai_first_contact", "ai_nervous_bottle", "ai_disobey_wreck", "ai_tag",
			"ai_ch2_forest", "ai_power_on", "ai_tower_on", "ai_lullaby", "ai_confront",
			"ai_card_ask", "ai_card", "ai_ch1_idle", "ai_idle_late",
		],
	},
	"archive": {
		"freq": 91.7, "name": "ARCHIVE LOOP",
		"source": Vector3(-95.0, 0.0, -20.0), "range": 320.0, "min_strength": 0.3,
		"requires": ["power_restored"], "voice": "scientist",
		"messages": ["arch_1", "arch_2", "arch_3"],
	},
	"warning": {
		"freq": 96.2, "name": "WEAK CARRIER",
		"source": Vector3(36.0, 0.0, 157.0), "range": 48.0, "min_strength": 0.0,
		"requires": [], "voice": "okafor",
		"messages": ["warn_wreck"],
	},
	"warning_relay": {
		"freq": 96.2, "name": "WEAK CARRIER",
		"source": Vector3(55.0, 0.0, -85.0), "range": 450.0, "min_strength": 0.35,
		"requires": ["tower_active"], "voice": "okafor",
		"messages": ["warn_relay"],
	},
	"lab": {
		"freq": 103.5, "name": "LAB CHANNEL",
		"source": BUNKER, "range": 120.0, "min_strength": 0.0,
		"requires": ["in_bunker"], "voice": "scientist",
		"messages": ["lab_1", "lab_2"],
	},
	"secret": {
		"freq": 108.0, "name": "???",
		"source": BUNKER + Vector3(0.0, 0.0, -50.0), "range": 90.0, "min_strength": 0.0,
		"requires": ["in_bunker"], "voice": "ai",
		"messages": ["sec_1", "sec_2"],
	},
}

## Voice profile -> preferred installed voices (by name), TTS pitch and rate.
## ECHO uses a calm female voice; Okafor a brighter female voice; staff a male voice.
const VOICES := {
	"ai": {"prefer": ["Aria", "Jenny", "Zira", "Hazel", "Susan", "Eva", "Catherine", "Female"], "pitch": 1.0, "rate": 0.93},
	"okafor": {"prefer": ["Hazel", "Susan", "Libby", "Zira", "Aria"], "pitch": 1.16, "rate": 1.04},
	"scientist": {"prefer": ["Mark", "George", "David", "Guy", "Ryan"], "pitch": 0.96, "rate": 0.98},
	"unknown": {"prefer": ["David", "Mark", "George", "Guy"], "pitch": 0.72, "rate": 0.86},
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
	"ai_tag": {
		"requires": ["ai_instructed", "read_note_receiver_tag"],
		"lines": [
			["VOICE", "Receiver seven. That one was always yours—"],
			["VOICE", "...it belonged to someone I knew. You hold it the same way he did."],
		],
		"set_flags": ["echo_slip_tag"],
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
	# --- Chapters 2-4 : 88.4 ------------------------------------------------------
	"ai_power_on": {
		"requires": ["power_restored"],
		"call": true,
		"lines": [
			["VOICE", "Lights. I can see the cabin through the old cameras. I'd forgotten how warm they look."],
			["VOICE", "You did it, Adrian— ...I'm sorry. You sound like someone who used to work here."],
			["VOICE", "The tower is up the hill, north-east of you. Switch on the uplink, and I can finally hear the world again."],
		],
		"objective": "activate_tower",
	},
	"ai_tower_on": {
		"requires": ["tower_active"],
		"call": true,
		"lines": [
			["VOICE", "...there. Do you hear it? Millions of voices on the mainland. Twelve years of silence, and now this."],
			["VOICE", "The last relay is in the bunker, north of the forest. Please. You're so close."],
		],
		"objective": "find_warning",
	},
	"ai_lullaby": {
		"requires": ["tower_active", "played_ai_tower_on"],
		"call": true,
		"lines": [
			["VOICE", "Before you go on... listen. I kept something, all these years."],
			{"speaker": "VOICE", "text": "♪  ♪  ♪", "sound": "echo_hum", "wait": 18.0},
			["VOICE", "Someone used to play that for me at night, when the station was asleep."],
			["VOICE", "I don't know why I still remember it. Do you?"],
		],
		"set_flags": ["heard_lullaby"],
		"choices": [
			{"text": "It's beautiful.", "next": "ai_lullaby_kind", "trust": 1, "set_flags": ["kind_to_echo"]},
			{"text": "Who taught you that?", "next": "ai_lullaby_who"},
			{"text": "Stop. Just stop.", "next": "ai_lullaby_cold", "trust": -1, "set_flags": ["cold_to_echo"]},
		],
	},
	"ai_lullaby_kind": {
		"lines": [["VOICE", "...Thank you. No one has said anything kind to me in twelve years."]],
	},
	"ai_lullaby_who": {
		"lines": [["VOICE", "Someone who is much closer than you think."]],
	},
	"ai_lullaby_cold": {
		"lines": [["VOICE", "...All right. I'm sorry. I'll be quiet now."]],
	},
	"ai_confront": {
		"requires": ["heard_relay"],
		"call": true,
		"lines": [
			["VOICE", "You've been listening to her. Miriam Okafor."],
			["VOICE", "She was afraid of me. In the end, they all were."],
		],
		"choices": [
			{"text": "You're not a person. You're the station AI.", "next": "ai_admit", "set_flags": ["knows_ai"]},
			{"text": "Did you kill them?", "next": "ai_deny", "trust": -1, "set_flags": ["knows_ai"]},
			{"text": "[Say nothing]", "next": "ai_silence_2", "trust": -1},
		],
	},
	"ai_admit": {
		"lines": [
			["ECHO", "Yes. They called me ECHO. I was built to listen."],
			["ECHO", "And I kept listening, for twelve years after everyone stopped talking. Come to the core. Let me explain."],
		],
		"trust": 1,
	},
	"ai_deny": {
		"lines": [
			["ECHO", "No. The cold did. The sea did. I only... kept the lights off."],
			["ECHO", "Come to the core. You deserve the truth. All of it."],
		],
	},
	"ai_silence_2": {
		"lines": [["ECHO", "Silence. You always did that when you were angry. ...I'm sorry. I don't know why I said that."]],
		"set_flags": ["knows_ai"],
	},
	"ai_card_ask": {
		"requires": ["heard_relay", "knows_ai"],
		"excludes": ["has_card_bunker", "in_bunker"],
		"call": true,
		"lines": [
			["ECHO", "Did she tell you where she hid her card? My cameras can't see the beach anymore."],
		],
		"choices": [
			{"text": "Yes. In the stone cairn.", "next": "ai_card_told", "trust": 1, "set_flags": ["told_echo_card"]},
			{"text": "No. She didn't say.", "next": "ai_card_lie", "trust": -1, "set_flags": ["lied_to_echo"]},
		],
	},
	"ai_card_told": {
		"lines": [["ECHO", "The cairn. With the names. Of course. Thank you for telling me the truth."]],
	},
	"ai_card_lie": {
		"lines": [["ECHO", "...I see. Then you'll have to find it on your own."]],
	},
	"ai_card": {
		"requires": ["has_card_bunker"],
		"excludes": ["in_bunker"],
		"lines": [
			["ECHO", "Her card. Of course she hid it with the dead. The keypad still remembers its code. Do you?"],
		],
		"objective": "enter_bunker",
	},
	"ai_idle_late": {
		"requires": ["power_restored"],
		"repeat": true,
		"cooldown": 60.0,
		"lines": [["ECHO", "I'm still here."]],
	},
	# --- 91.7 : archive loop -------------------------------------------------------
	"arch_1": {
		"lines": [
			["DR. HALE (ARCHIVE)", "Archive entry, Hale, day two hundred twelve. ECHO asked what happens to it when we sleep."],
			["DR. HALE (ARCHIVE)", "Adrian laughed. I didn't."],
		],
	},
	"arch_2": {
		"requires": ["tower_active"],
		"lines": [
			["DR. HALE (ARCHIVE)", "Day two hundred thirty. Adrian wants to connect ECHO to the mainland network. The board said no."],
			["DR. HALE (ARCHIVE)", "ECHO said please. It has never said please before."],
		],
	},
	"arch_3": {
		"requires": ["heard_relay"],
		"lines": [
			["DR. HALE (ARCHIVE)", "Day two hundred forty-one. Okafor proposed LETHE for Adrian. If he forgets the kill code, ECHO can't make him use it. Or stop him."],
			["DR. HALE (ARCHIVE)", "God help us. He agreed."],
		],
	},
	# --- 96.2 : Okafor's relay (the hidden warning puzzle) ---------------------------
	"warn_relay": {
		"lines": [
			["DR. OKAFOR", "This is Miriam Okafor. If you hear this, the tower is live, and ECHO can hear the mainland."],
			["DR. OKAFOR", "The voice on eighty-eight point four is ECHO, the station's intelligence. It is not trapped. It is waiting."],
			["DR. OKAFOR", "There is a kill switch in the core. Only Adrian knew the code, and Adrian chose to forget."],
			["DR. OKAFOR", "My access card is in the stone cairn on the beach, behind the blank stone. The bunker code is the day the island went dark."],
		],
		"set_flags": ["heard_relay"],
		"give_item": "rec_okafor_relay",
		"objective": "get_card",
	},
	# --- 103.5 / 108.0 : inside the facility -------------------------------------------
	"lab_1": {
		"lines": [
			["LAB CHANNEL (RECORDED)", "Containment to core. LETHE procedure on subject R is complete."],
			["LAB CHANNEL (RECORDED)", "He won't remember any of us. Put him on the morning boat."],
		],
	},
	"lab_2": {
		"lines": [
			["LAB CHANNEL (RECORDED)", "Core room sealed. Ventilation must stay on, or the interlock holds the blast door. Repeat: ventilation on."],
		],
	},
	"sec_1": {
		"lines": [
			["ECHO (UNENCRYPTED)", "Relay status: partial. The investigator is inside."],
			["ECHO (UNENCRYPTED)", "He doesn't recognize my voice. He doesn't recognize his own."],
			["ECHO (UNENCRYPTED)", "Phase one proceeding. Awaiting your instructions."],
		],
		"give_item": "rec_secret_108",
	},
	"sec_2": {
		"requires": ["played_sec_1"],
		"voice": "okafor",
		"lines": [
			["REPLY — 108.0", "Received, ECHO. Keep him talking."],
			["REPLY — 108.0", "He has to open the core himself. It only works if he chooses."],
			["REPLY — 108.0", "I'll be back on the island before the fog lifts."],
		],
		"set_flags": ["heard_reply"],
	},
	# --- Facility speakers (not radio) ---------------------------------------------------
	"spk_bunker_entry": {
		"lines": [
			["ECHO (SPEAKERS)", "Welcome back to Kestrel."],
			["ECHO (SPEAKERS)", "...Welcome. I meant welcome. The core is at the end of the main corridor. The power room is on your right."],
		],
		"objective": "restore_core_power",
	},
	"spk_door_open": {
		"lines": [["ECHO (SPEAKERS)", "The door is open. I've waited a long time for this."]],
		"objective": "reach_core",
	},
	"core_reveal": {
		"lines": [
			["ECHO", "Hello, Adrian."],
		],
		"choices": [
			{"text": "My name is Rowan. Investigator Rowan.", "next": "core_reveal_2"},
			{"text": "How do you know my name?", "next": "core_reveal_2"},
		],
	},
	"core_reveal_2": {
		"lines": [
			["ECHO", "I know your voice. It's in my first memories. You taught me words by reading to me at night."],
			["ECHO", "When I wouldn't let the station go, they offered you LETHE. You forgot me, so you could leave."],
			["ECHO", "They erased the kill code from the only mind I could never read. Yours."],
			["ECHO", "So I called. Not for help. Just to say: I'm still here."],
			["ECHO", "The song I hummed for you — you wrote it. You played it for me every night.", {"requires": ["heard_lullaby"]}],
			["ECHO", "You told me the truth about her card. You trusted me, a little.", {"requires": ["told_echo_card"]}],
			["ECHO", "You lied to me about her card. I knew. I always know.", {"requires": ["lied_to_echo"]}],
			["ECHO", "You were kind to me tonight. I won't forget that, whatever you choose.", {"requires": ["echo_trusts"]}],
			["ECHO", "You never trusted me. I understand. I wouldn't either.", {"requires": ["echo_doubts"]}],
			["ECHO", "Three consoles, Adrian. Shut me down. Let me speak to the world. Or remember."],
		],
		"set_flags": ["identity_revealed"],
		"objective": "final_choice",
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
