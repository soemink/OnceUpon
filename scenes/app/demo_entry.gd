extends Control

const DEMO_MAP: PackedScene = preload("res://scenes/worlds/demo_map/demo_map.tscn")


func _ready() -> void:
	$TitleScreen.start_requested.connect(_start_demo)


func _start_demo() -> void:
	get_tree().change_scene_to_packed(DEMO_MAP)
