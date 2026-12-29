class_name QuestDB
## Objective texts keyed by id.

const OBJECTIVES := {
	"search_boat": "Search your boat for supplies.",
	"find_help": "The boat radio is dead. Find another way to call for help.",
	"tune_radio": "Open the radio [R] and search for the signal.",
	"go_north": "Follow the path north into the forest.",
	"find_cabin": "Find the technician's cabin west of the path.",
	"find_key": "The cabin is locked. Find the key at the survey camp.",
	"find_fuses": "Find three fuses and restart the generator behind the cabin.",
	"start_generator": "Close the generator breakers in the right order.",
	"activate_tower": "Activate the radio tower on the north-east hill.",
	"find_warning": "Something hides under the voice. Find the scientists' secret channel.",
	"get_card": "Take Okafor's access card from the stone cairn on the beach.",
	"enter_bunker": "Open the bunker north of the forest.",
	"restore_core_power": "Route power to open the core blast door.",
	"reach_core": "Enter the AI core.",
	"final_choice": "Decide what happens to ECHO.",
}


static func text(id: String) -> String:
	return str(OBJECTIVES.get(id, ""))
