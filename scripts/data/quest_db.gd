class_name QuestDB
## Objective texts keyed by id.

const OBJECTIVES := {
	"search_boat": "Search your boat for supplies.",
	"find_help": "The boat radio is dead. Find another way to call for help.",
	"tune_radio": "Open the radio [R] and search for the signal.",
	"go_north": "Follow the path north into the forest.",
	"find_cabin": "Find the technician's cabin.",
}


static func text(id: String) -> String:
	return str(OBJECTIVES.get(id, ""))
