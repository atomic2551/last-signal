extends SceneTree
## Lists every line LAST SIGNAL speaks, with its voice profile, as JSON on stdout.
## Used by render_voices.py:  godot --headless --path . --script res://tools_src/audio/dump_voice_lines.gd

func _init() -> void:
	var profile_of := {}
	var queue: Array = []
	for st: String in RadioDB.STATIONS:
		for msg: String in RadioDB.STATIONS[st]["messages"]:
			queue.append([msg, str(RadioDB.STATIONS[st].get("voice", "ai"))])
	for extra: Array in [["spk_bunker_entry", "ai"], ["spk_door_open", "ai"], ["core_reveal", "ai"]]:
		queue.append(extra)
	for id: String in RadioDB.NODES:
		queue.append([id, "ai"])  # anything unreached from a station speaks as the default voice
	var lines := []
	while not queue.is_empty():
		var item: Array = queue.pop_front()
		var id: String = item[0]
		if profile_of.has(id) or not RadioDB.NODES.has(id):
			continue
		var node: Dictionary = RadioDB.NODES[id]
		var voice := str(node.get("voice", item[1]))
		profile_of[id] = voice
		for entry: Variant in node.get("lines", []):
			if entry is Array:
				lines.append({"profile": voice, "text": str(entry[1]), "speaker": str(entry[0])})
		if node.has("next"):
			queue.push_front([str(node["next"]), voice])
		for c: Dictionary in node.get("choices", []):
			if c.has("next"):
				queue.push_front([str(c["next"]), voice])
	for iid: String in ItemDB.ITEMS:
		var it: Dictionary = ItemDB.ITEMS[iid]
		if str(it.get("type", "")) == "recording":
			lines.append({"profile": "okafor", "text": str(it.get("text", "")), "speaker": str(it.get("speaker", ""))})
	print("VOICE_JSON " + JSON.stringify(lines))
	quit()
