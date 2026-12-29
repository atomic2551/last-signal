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


## World position the compass and map point to for an objective, or null when the
## objective has no single place (tuning the radio, the secret frequency).
static func target(id: String) -> Variant:
	var bunker := Chapter5Bunker.ORIGIN
	match id:
		"search_boat": return Chapter1Beach.BOAT_POS
		"find_help": return Chapter1Beach.CRATE_POS
		"go_north": return Chapter1Beach.CHAPTER_END
		"find_cabin": return Chapter2Forest.CABIN
		"find_key": return Chapter2Forest.CAMP
		"find_fuses":
			if Inventory.count_of("fuse") + int(GameState.get_flag("fuses_inserted", 0)) >= 3:
				return Chapter3Power.SHED
			if not GameState.has_flag("picked_camp_fuse"):
				return Chapter2Forest.CAMP
			if not GameState.has_flag("picked_drawer_fuse"):
				return Chapter2Forest.CABIN
			if not GameState.has_flag("picked_mast_fuse"):
				return Chapter2Forest.MAST
			return Chapter3Power.SHED
		"start_generator": return Chapter3Power.SHED
		"activate_tower": return Chapter3Power.HUT
		"get_card": return Vector3(-18.0, 0.0, 134.0)
		"enter_bunker": return Chapter5Bunker.ENTRANCE
		"restore_core_power":
			if GameState.has_flag("in_bunker"):
				return bunker + Vector3(7.0, 0.0, -14.0)
			return Chapter5Bunker.ENTRANCE
		"reach_core", "final_choice":
			if GameState.has_flag("in_bunker"):
				return bunker + Vector3(0.0, 0.0, -48.0)
			return Chapter5Bunker.ENTRANCE
	return null


static func text(id: String) -> String:
	return str(OBJECTIVES.get(id, ""))
