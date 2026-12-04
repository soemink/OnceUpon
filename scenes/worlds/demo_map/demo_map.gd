extends Node3D

const FOREGROUND_SHADER: Shader = preload("res://scenes/worlds/demo_map/foreground_foliage.gdshader")
const MATEO_INTRO: PackedScene = preload("res://scenes/worlds/demo_map/mateo_intro.tscn")
const CLEARING_ART: PackedScene = preload("res://scenes/worlds/demo_map/mateo_clearing_art.tscn")
const TITLE_PATH: String = "res://scenes/app/demo_entry.tscn"
const CABIN_CAMERA_RADIUS: float = 8.0
const EXPLORATION_CONTROLS: String = "WASD or arrows    Shift to run    Q and E to turn    R resets view"
const CLEARING_CONTROLS: String = "WASD or arrows    Shift to run    R resets view"

enum Stage { FIND_MATEO, CONVERSATION, FIND_TOWN, COMPLETE }

var _stage: Stage = Stage.FIND_MATEO
var _intro: MateoIntro
var _foreground_materials: Array[ShaderMaterial] = []
var _default_camera_offset: Vector3
var _focus_before_settings: Control

@onready var _player: ExplorationPlayer = $Player
@onready var _rig: ExplorationCameraRig = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _objective: Label = $HUD/Objective
@onready var _interact: Button = $HUD/Talk
@onready var _controls: Label = $HUD/Controls
@onready var _exit: Area3D = $TownExit
@onready var _ending: Control = $HUD/Ending
@onready var _replay: Button = $HUD/Ending/Center/Panel/Content/Replay
@onready var _house: Node3D = $Forest/MateosHouse
@onready var _ambience: AudioStreamPlayer = $Ambience
@onready var _ambience_volume_db: float = _ambience.volume_db
@onready var _settings: Control = $SettingsOverlay/SettingsPanel
@onready var _settings_hint: Label = $SettingsOverlay/Hint


func _ready() -> void:
	_default_camera_offset = _rig.target_offset
	_add_clearing_art()
	for node: Node in $Forest.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var material: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		if mesh.visible and material != null and material.shader == FOREGROUND_SHADER and not _foreground_materials.has(material):
			_foreground_materials.append(material)

	_intro = MATEO_INTRO.instantiate() as MateoIntro
	_house.add_child(_intro)
	_intro.finished.connect(_on_intro_finished)
	_interact.pressed.connect(_begin_conversation)
	_exit.body_entered.connect(_on_exit_entered)
	_replay.pressed.connect(_return_to_title)
	_settings.closed.connect(_resume_from_settings)
	_ambience.play()
	_update_foreground()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_open_settings()
	elif event.keycode == KEY_F and _interact.visible:
		get_viewport().set_input_as_handled()
		_begin_conversation()
	elif event.keycode == KEY_R and _controls.visible:
		get_viewport().set_input_as_handled()
		_rig.reset_view()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_movement_input()


func _release_movement_input() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"run"]:
		Input.action_release(action)


func _open_settings() -> void:
	_focus_before_settings = get_viewport().gui_get_focus_owner()
	_settings_hint.hide()
	get_tree().paused = true
	_settings.open()


func _resume_from_settings() -> void:
	_release_movement_input()
	get_tree().paused = false
	_settings_hint.show()
	if is_instance_valid(_focus_before_settings) and _focus_before_settings.is_visible_in_tree():
		_focus_before_settings.grab_focus()
	_focus_before_settings = null


func _add_clearing_art() -> void:
	# Demo art supplies the only solid footprints for the cabin and fallen log.
	for shape: CollisionShape3D in [$Forest/MateosHouse/Building/Collision, $Forest/MateosHouse/FrontStep/Collision, $Forest/FallenLog/Collision]:
		shape.set_deferred(&"disabled", true)
	for blockout: Node3D in [_house, $Forest/FallenLog]:
		for mesh: MeshInstance3D in blockout.find_children("*", "MeshInstance3D"):
			mesh.hide()
	_house.add_child(CLEARING_ART.instantiate())


func _process(_delta: float) -> void:
	_interact.visible = _stage == Stage.FIND_MATEO and _intro.can_talk(_player)
	var cabin_near: bool = _house.global_position.distance_to(_player.global_position) < CABIN_CAMERA_RADIUS
	if _rig.orbit_enabled == cabin_near:
		_rig.orbit_enabled = not cabin_near
		if cabin_near:
			_rig.set_heading(_rig.initial_heading_degrees)
		_controls.text = CLEARING_CONTROLS if cabin_near else EXPLORATION_CONTROLS
	if _stage == Stage.FIND_MATEO or _stage == Stage.FIND_TOWN:
		_rig.target_offset = _default_camera_offset + (Vector3(0, 1.1, -0.5) if cabin_near else Vector3.ZERO)
	_update_foreground()


func _begin_conversation() -> void:
	if _stage != Stage.FIND_MATEO or not _intro.can_talk(_player):
		return
	_stage = Stage.CONVERSATION
	_objective.hide()
	_interact.hide()
	_controls.hide()
	create_tween().tween_property(_ambience, "volume_db", _ambience_volume_db - 6.0, 0.28)
	_intro.begin(_player, _rig)


func _on_intro_finished() -> void:
	_stage = Stage.FIND_TOWN
	_objective.text = "Follow the trail back toward town."
	_objective.show()
	_controls.show()
	($TownExit/Sign as Label3D).show()
	create_tween().tween_property(_ambience, "volume_db", _ambience_volume_db, 0.36)


func _on_exit_entered(body: Node3D) -> void:
	if body != _player or _stage != Stage.FIND_TOWN:
		return
	_stage = Stage.COMPLETE
	_player.set_movement_enabled(false)
	_rig.set_controls_enabled(false)
	_objective.hide()
	_controls.hide()
	_ending.show()
	_replay.grab_focus()


func _return_to_title() -> void:
	GameState.start_new_game("")
	get_tree().change_scene_to_file(TITLE_PATH)


func _update_foreground() -> void:
	var center: Vector3 = _player.get_global_transform_interpolated().origin + Vector3(0, 0.98, 0)
	for material: ShaderMaterial in _foreground_materials:
		material.set_shader_parameter(&"player_center", center)
		material.set_shader_parameter(&"view_camera", _camera.global_position)
