class_name MateoIntro
extends Node3D
## Stages the conversation beside Mateo's house after the name prompt.

const FOREST_SCRIPT: JSON = preload("res://dialogue/big_red/forest_intro.tres")
const SPEAKER_NAMES: Dictionary = {
	"player": "{player_name}",
	"man": "Man",
	"mateo": "Mateo",
	"stranger": "Stranger",
	"william": "William",
}

@export var mateo_portrait: Texture2D
@export var william_portrait: Texture2D

var _player: ExplorationPlayer
var _camera: ExplorationCameraRig
var _exploration_offset: Vector3
var _exploration_distance: float
var _section: Array
var _line_index: int = 0
var _diamond_tween: Tween

@onready var _chatbox: Control = $DialogueLayer/Chatbox
@onready var _portrait: TextureRect = $DialogueLayer/Chatbox/Portrait
@onready var _speaker: Label = $DialogueLayer/Chatbox/Frame/Speaker
@onready var _line: Label = $DialogueLayer/Chatbox/Frame/Line
@onready var _advance_hint: Control = $DialogueLayer/Chatbox/Frame/Advance
@onready var _diamond: TextureRect = $DialogueLayer/Chatbox/Frame/Advance/Diamond
@onready var _choices: VBoxContainer = $DialogueLayer/Chatbox/Frame/Choices


func _unhandled_key_input(event: InputEvent) -> void:
	if not _advance_hint.is_visible_in_tree() or not event is InputEventKey:
		return
	if event.keycode == KEY_SPACE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_advance()


func begin(player: ExplorationPlayer, camera: ExplorationCameraRig) -> void:
	_player = player
	_camera = camera
	_exploration_offset = camera.target_offset
	_exploration_distance = camera.get_target_distance()

	var mark: Marker3D = $PlayerMark
	var mateo: Sprite3D = $Mateo
	_player.global_position = mark.global_position
	_player.reset_physics_interpolation()
	_player.facing = &"right"
	_player.set_movement_enabled(false)
	_camera.set_controls_enabled(false)
	_camera.target_offset += (mateo.global_position - mark.global_position) * 0.5
	_camera.set_distance(_camera.min_distance, true)
	_camera.snap_to_target()

	_chatbox.show()
	_open_section("opening")
	_diamond_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	_diamond_tween.tween_property(_diamond, "position:y", _diamond.position.y - 3.0, 0.6)
	_diamond_tween.tween_property(_diamond, "position:y", _diamond.position.y, 0.6)


func _open_section(section_name: String) -> void:
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	_section = FOREST_SCRIPT.data[section_name]
	_line_index = 0
	_show_beat()


func _show_beat() -> void:
	var entry: Dictionary = _section[_line_index]
	var has_choices: bool = entry.has("choices")
	var speaker: String = entry.get("speaker", "")
	_speaker.text = GameState.format_dialogue(SPEAKER_NAMES.get(speaker, ""))
	_speaker.visible = not speaker.is_empty()
	_line.text = GameState.format_dialogue(entry.get("text", ""))
	_line.visible = not has_choices
	var william_speaking: bool = speaker == "stranger" or speaker == "william"
	_portrait.texture = william_portrait if william_speaking else mateo_portrait
	_portrait.visible = william_speaking or speaker == "man" or speaker == "mateo"
	_choices.visible = has_choices
	_advance_hint.visible = not has_choices
	if has_choices:
		_show_choices(entry["choices"])


func _show_choices(options: Array) -> void:
	for option: Dictionary in options:
		var button := Button.new()
		button.text = option["label"]
		button.custom_minimum_size.y = 50.0
		button.focus_mode = Control.FOCUS_NONE
		button.button_mask = MOUSE_BUTTON_MASK_LEFT
		button.pressed.connect(_open_section.bind(option["next"]))
		_choices.add_child(button)


func _advance() -> void:
	_line_index += 1
	if _line_index < _section.size():
		_show_beat()
		return

	_diamond_tween.kill()
	_chatbox.hide()
	_player.set_movement_enabled(true)
	_camera.target_offset = _exploration_offset
	_camera.set_distance(_exploration_distance)
	_camera.set_controls_enabled(true)
