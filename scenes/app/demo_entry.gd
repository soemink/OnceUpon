extends Control

const DEMO_MAP: PackedScene = preload("res://scenes/worlds/demo_map/demo_map.tscn")
const DEMO_FONT: Font = preload("res://assets/fonts/dupincel_medium_book.otf")


func _enter_tree() -> void:
	# Set the default after asset import, before any demo UI enters the tree.
	var demo_font: Font = DEMO_FONT
	demo_font.fallbacks = [ThemeDB.fallback_font]
	ThemeDB.get_default_theme().default_font = demo_font


func _ready() -> void:
	$TitleScreen.start_requested.connect(_start_demo)


func _start_demo(player_name: String) -> void:
	GameState.start_new_game(player_name)
	get_tree().change_scene_to_packed(DEMO_MAP)
