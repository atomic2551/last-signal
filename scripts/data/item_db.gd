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
