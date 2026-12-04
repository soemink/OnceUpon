extends Node
## State for the active playthrough, shared by exploration and dialogue.

var player_name: String = ""
var mateo_first_impression: StringName = &""


func start_new_game(chosen_name: String) -> void:
	player_name = chosen_name
	mateo_first_impression = &""


## Dialogue authors can use {player_name} anywhere in a line.
func format_dialogue(line: String) -> String:
	var display_name: String = player_name if not player_name.is_empty() else "Traveler"
	return line.replace("{player_name}", display_name)
