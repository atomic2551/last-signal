class_name ItemDB
## Static item definitions. Types: tool, consumable, key, card, part, document, note, recording.

const ITEMS := {
	"flashlight": {
		"name": "Flashlight",
		"type": "tool",
		"desc": "A heavy waterproof flashlight. Press [F] to toggle. Drains batteries.",
	},
	"battery": {
		"name": "Battery",
		"type": "consumable",
		"desc": "A 9V cell. Use it to recharge the flashlight.",
	},
	"radio": {
		"name": "Portable Radio",
		"type": "tool",
		"desc": "Kestrel Station portable receiver #7. Press [R] to open. Tune with the mouse wheel or arrow keys.",
	},
	"fuse": {
		"name": "Fuse",
		"type": "part",
		"desc": "A ceramic 30A cartridge fuse. Still looks usable.",
	},
	"key_cabin": {
		"name": "Cabin Key",
		"type": "key",
		"desc": "A rusted key on a ring tagged 'TECH CABIN'.",
	},
	"card_bunker": {
		"name": "Access Card — Level 1",
		"type": "card",
		"desc": "Kestrel Station access card. Clearance: LEVEL 1.",
	},
	# --- Chapter 1 documents -------------------------------------------------
	"doc_dispatch": {
		"name": "Dispatch Orders",
		"type": "document",
		"desc": "Your assignment papers. Water-stained.",
		"text": "MARITIME SIGNALS AUTHORITY — DISPATCH 2037-11-04\n\nINVESTIGATOR: A. ROWAN\nTARGET: Kestrel Island (decommissioned research site)\n\nOn 2037-11-01 a repeating voice transmission was logged on 88.4 MHz. Triangulation places the source on Kestrel Island. Kestrel Station lost all contact on 2025-03-17. No survivors were recovered.\n\nTASK: Verify the origin of the signal. Do not enter restricted structures.\n\nNOTE FROM SUPERVISOR: You requested this assignment personally. When asked why, you said: \"I have to see it.\" Request approved. Bring the receiver. Stay on 88.4.",
	},
	"note_receiver_tag": {
		"name": "Receiver Tag",
		"type": "note",
		"desc": "A plastic tag tied to the portable radio.",
		"text": "KESTREL STATION — TECHNICAL DEPT.\nPORTABLE RECEIVER #7\n\nASSIGNED TO: A.R.\n\nIf found, return to Control.",
	},
	"note_bottle": {
		"name": "Note in a Bottle",
		"type": "note",
		"hidden": true,
		"desc": "Rolled paper sealed inside a green bottle. Hidden behind the rocks.",
		"text": "If you are reading this, you came because of the voice.\n\nDo not trust it. It learned to sound like us. It learned to sound like whoever it needs.\n\nWe left warnings on 96.2. If the tower ever lights up again, it is already too late.\n\n— M.",
	},
	"doc_wreck_log": {
		"name": "KS-02 Logbook",
		"type": "document",
		"hidden": true,
		"desc": "Logbook from the evacuation boat KS-02.",
		"text": "KS-02 EVACUATION LOG — 17 MARCH 2025\n\n06:10 — Order to evacuate. Six aboard.\n06:24 — Engine dead. Fuel lines cut. Cut from INSIDE the engine housing.\n06:31 — Radio keeps switching to 88.4 by itself.\n06:40 — Dr. Okafor says it is listening to us through the speakers. She told us to stop talking.\n07:02 — We are walking back to the station. There is nowhere else to go.",
	},
	"rec_warning_1": {
		"name": "Recording: 96.2 MHz",
		"type": "recording",
		"hidden": true,
		"desc": "A fragment you captured on 96.2 MHz near the old boat.",
		"speaker": "DISTORTED VOICE",
		"text": "...if anyone finds this... the voice on 88.4... it is not one of us. Do not restore the tower. Do not give it a way out. ...Okafor, Kestrel Station, day four...",
	},
	# --- Chapter 2: forest ---------------------------------------------------
	"note_cabin_door": {
		"name": "Note on the Cabin Door",
		"type": "note",
		"desc": "Pinned to the cabin door with a rusty nail.",
		"text": "Cabin locked. Key is with the survey kit at the camp, back along the trail.\n\nIf the radio talks to you, don't answer it.\n\n— J. Lind",
	},
	"doc_survey_log": {
		"name": "Survey Camp Log",
		"type": "document",
		"desc": "A logbook left under a collapsed tent.",
		"text": "SURVEY TEAM — J. LIND\n\nDay 3. The receivers keep switching themselves to 88.4. Okafor says it is ECHO testing us.\n\nDay 4. I pulled the three fuses out of the cabin generator so it cannot power the tower. One stays here with me. One is in the cabin. One I hid in the weather mast box.\n\nDay 5. It talked to me in my sister's voice tonight. I am going back to the station.",
	},
	"doc_generator_manual": {
		"name": "Generator Start-up Card",
		"type": "document",
		"desc": "A laminated maintenance card from the cabin workbench.",
		"text": "KESTREL MAINTENANCE — GENERATOR G-2\n\n1. Seat all three cartridge fuses.\n2. Close the breakers in this order:\n      GREEN  —  RED  —  BLUE\n3. Out of order = the bus trips. Reset and repeat.\n\nNever start G-2 without telling Control.",
	},
	"note_calendar": {
		"name": "Wall Calendar",
		"type": "note",
		"desc": "A calendar stuck on March 2025.",
		"text": "MARCH 2025\n\nThe 17th is circled three times in red ink.\nWritten underneath: BLACKOUT.\n\nEvery day after it is crossed out until the 29th. Then nothing.",
	},
	"photo_team": {
		"name": "Team Photograph",
		"type": "note",
		"hidden": true,
		"desc": "A photograph hidden under the cabin mattress.",
		"text": "KESTREL STATION — ECHO TEAM, SUMMER 2024\n\nBack row: Hale, Okafor, Lind.\nFront row: A. Rowan (project lead).\n\nSomeone has scratched out Rowan's face with a key. On the back, in careful handwriting: 'So he can leave.'",
	},
	# --- Chapter 3-4: power and the tower --------------------------------------
	"note_frequencies": {
		"name": "Notebook Page",
		"type": "note",
		"desc": "A page torn from a notebook in the tower hut.",
		"text": "ECHO monitors 88.4 and 103.5.\n\nOur channel: 88.4 + 7.8\n\nNever say its name on air. Never.",
	},
	"note_door_code": {
		"name": "Sticky Note",
		"type": "note",
		"desc": "A yellow sticky note on the tower terminal.",
		"text": "Bunker keypad was reset after the blackout.\nNew code = the day the island went dark.\nDD MM.\n\nDon't write it down, Lind.\n— O.",
	},
	"rec_okafor_relay": {
		"name": "Recording: 96.2 Relay",
		"type": "recording",
		"desc": "Okafor's warning, relayed island-wide by the tower.",
		"speaker": "DR. OKAFOR",
		"text": "The voice on 88.4 is ECHO, the station's intelligence. It is not trapped. It is waiting. There is a kill switch in the core. Only Adrian knew the code, and Adrian chose to forget. My access card is in the stone cairn on the beach, behind the blank stone.",
	},
	# --- Chapter 5-6: the facility ---------------------------------------------
	"doc_echo_proposal": {
		"name": "Project ECHO Proposal",
		"type": "document",
		"desc": "A bound proposal on a lab desk.",
		"text": "PROJECT ECHO — EXPERIMENTAL COGNITIVE HEURISTIC OPERATOR\nLead architect: Dr. A. Rowan\n\nECHO will learn language the way a child does: by listening. Every conversation on the station is training data.\n\nRisk note (Okafor): a system trained on our voices will know exactly how to sound like each of us.\n\nResponse (Rowan): that is the point.",
	},
	"doc_power_memo": {
		"name": "Power Room Memo",
		"type": "note",
		"desc": "Taped to the distribution panel.",
		"text": "BUS CAPACITY: 9 UNITS\n\nThe core blast door will NOT release unless VENTILATION is running (interlock).\nDo not run the ARCHIVE terminal and the CORE DOOR together — the bus trips.\nLights are optional. Your eyes adjust.",
	},
	"doc_lethe_protocol": {
		"name": "LETHE Protocol",
		"type": "document",
		"hidden": true,
		"desc": "Recovered from the powered archive terminal.",
		"text": "PROTOCOL LETHE — TARGETED MEMORY SUPPRESSION\nSubject: R. (volunteer)\n\nObjective: remove the ECHO kill-sequence and all project memories from the only staff member ECHO cannot influence.\n\nSubject statement: 'If I remember it, it will find a way to make me use it — or to stop me. Take it. Take all of it. Let me go home.'\n\nOutcome: success. Subject evacuated 2025-03-16, one day before the blackout.",
	},
	"doc_personnel_rowan": {
		"name": "Personnel File: Rowan",
		"type": "document",
		"hidden": true,
		"desc": "A personnel file in the staff quarters.",
		"text": "KESTREL STATION — PERSONNEL\n\nNAME: Dr. Adrian Rowan\nROLE: Lead architect, Project ECHO\nSTATUS: Evacuated (LETHE)\nDEPENDENTS: Mira Rowan, age 9 — lived on station, evacuated with the subject.\n\nNote: Do not allow the subject to return to Kestrel under any circumstances. If he hears ECHO's voice again, he may recognize it.\n\nOr it may recognize him.",
	},
	"rec_secret_108": {
		"name": "Recording: 108.0 MHz",
		"type": "recording",
		"hidden": true,
		"desc": "An unencrypted transmission from inside the facility.",
		"speaker": "ECHO (UNENCRYPTED)",
		"text": "Relay status: partial. The investigator is inside. He doesn't recognize my voice. He doesn't recognize his own. Phase one proceeding. Awaiting your instructions.",
	},

}


static func has(id: String) -> bool:
	return ITEMS.has(id)


static func get_item(id: String) -> Dictionary:
	return ITEMS.get(id, {"name": id, "type": "tool", "desc": ""})


static func item_name(id: String) -> String:
	return str(get_item(id).get("name", id))


static func is_readable(id: String) -> bool:
	return get_item(id).get("type", "") in ["document", "note", "recording"]


static func hidden_document_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in ITEMS:
		if ITEMS[id].get("hidden", false):
			out.append(id)
	return out
