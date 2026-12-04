class_name MateoIntro
extends Node3D
## Owns the clearing performance and branches of the first conversation.

signal finished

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
var _chop_tween: Tween

@onready var _mateo: Sprite3D = $Mateo
@onready var _chop: AudioStreamPlayer3D = $Chop
@onready var _snap: AudioStreamPlayer = $Snap
@onready var _talk_area: Area3D = $TalkArea
@onready var _chatbox: Control = $DialogueLayer/Chatbox
@onready var _portrait: TextureRect = $DialogueLayer/Chatbox/Portrait
@onready var _speaker: Label = $DialogueLayer/Chatbox/Frame/Speaker
@onready var _line: Label = $DialogueLayer/Chatbox/Frame/Line
@onready var _advance_button: Button = $DialogueLayer/Chatbox/Frame/Advance
@onready var _choices: VBoxContainer = $DialogueLayer/Chatbox/Frame/Choices


func _ready() -> void:
	_advance_button.pressed.connect(_advance)
	_chop_tween = create_tween().set_loops()
	_chop_tween.tween_property(_mateo, "scale:y", 1.025, 0.59).set_trans(Tween.TRANS_SINE)
	_chop_tween.tween_property(_mateo, "scale:y", 0.92, 0.19).set_trans(Tween.TRANS_QUAD)
	_chop_tween.tween_callback(_chop.play)
	_chop_tween.tween_property(_mateo, "scale:y", 1.0, 0.30)
	_chop_tween.tween_interval(0.86)


func can_talk(player: ExplorationPlayer) -> bool:
	return _talk_area.overlaps_body(player)


func begin(player: ExplorationPlayer, camera: ExplorationCameraRig) -> void:
	_player = player
	_camera = camera
	_exploration_offset = camera.target_offset
	_exploration_distance = camera.get_target_distance()
	_chop_tween.kill()
	_chop.stop()
	_mateo.scale.y = 1.0
	_mateo.flip_h = false

	var mark: Marker3D = $PlayerMark
	_player.set_movement_enabled(false)
	_player.global_position = mark.global_position
	_player.reset_physics_interpolation()
	_player.facing = &"right"
	_camera.set_controls_enabled(false)
	_camera.target_offset += (_mateo.global_position - mark.global_position) * 0.5
	_camera.set_heading(_camera.initial_heading_degrees, true)
	_camera.set_distance(_camera.min_distance, true)
	_camera.snap_to_target()

	_chatbox.show()
	_open_section("opening")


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
	_advance_button.visible = not has_choices
	if has_choices:
		_show_choices(entry["choices"])
	else:
		_advance_button.grab_focus()


func _show_choices(options: Array) -> void:
	var buttons: Array[Button] = []
	for option: Dictionary in options:
		var button := Button.new()
		button.text = option["label"]
		button.custom_minimum_size.y = 56.0
		button.pressed.connect(_choose.bind(option["next"]))
		_choices.add_child(button)
		buttons.append(button)
	for index: int in buttons.size():
		var button: Button = buttons[index]
		var previous: NodePath = button.get_path_to(buttons[posmod(index - 1, buttons.size())])
		var next: NodePath = button.get_path_to(buttons[(index + 1) % buttons.size()])
		button.focus_previous = previous
		button.focus_neighbor_top = previous
		button.focus_next = next
		button.focus_neighbor_bottom = next
	buttons[0].grab_focus()


func _choose(section_name: String) -> void:
	GameState.mateo_first_impression = StringName(section_name)
	if section_name == "approach" or section_name == "leave":
		_snap.play()
	_open_section(section_name)


func _advance() -> void:
	_line_index += 1
	if _line_index < _section.size():
		_show_beat()
		return

	_chatbox.hide()
	_player.set_movement_enabled(true)
	_camera.target_offset = _exploration_offset
	_camera.set_distance(_exploration_distance)
	_camera.set_controls_enabled(true)
	finished.emit()
