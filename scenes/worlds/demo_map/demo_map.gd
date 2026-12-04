extends Node3D

const FOREGROUND_SHADER: Shader = preload("res://scenes/worlds/demo_map/foreground_foliage.gdshader")
const MATEO_INTRO: PackedScene = preload("res://scenes/worlds/demo_map/mateo_intro.tscn")
const CLEARING_ART: PackedScene = preload("res://scenes/worlds/demo_map/mateo_clearing_art.tscn")

var _foreground_materials: Array[ShaderMaterial] = []

@onready var _player: ExplorationPlayer = $Player
@onready var _camera: Camera3D = $CameraRig/Camera3D


func _ready() -> void:
	_add_clearing_art()
	for node: Node in $Forest.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var material: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		if mesh.visible and material != null and material.shader == FOREGROUND_SHADER and not _foreground_materials.has(material):
			_foreground_materials.append(material)

	var intro: MateoIntro = MATEO_INTRO.instantiate() as MateoIntro
	$Forest/MateosHouse.add_child(intro)
	if not GameState.player_name.is_empty():
		intro.begin(_player, $CameraRig)

	_update_foreground()


func _add_clearing_art() -> void:
	# The illustrated cabin has its own footprint. The log keeps its blockout collider.
	for shape: CollisionShape3D in [$Forest/MateosHouse/Building/Collision, $Forest/MateosHouse/FrontStep/Collision]:
		shape.set_deferred(&"disabled", true)
	for blockout: Node3D in [$Forest/MateosHouse, $Forest/FallenLog]:
		for mesh: MeshInstance3D in blockout.find_children("*", "MeshInstance3D"):
			mesh.hide()
	$Forest/MateosHouse.add_child(CLEARING_ART.instantiate())


func _process(_delta: float) -> void:
	_update_foreground()


func _update_foreground() -> void:
	var center: Vector3 = _player.get_global_transform_interpolated().origin + Vector3(0, 0.98, 0)
	for material: ShaderMaterial in _foreground_materials:
		material.set_shader_parameter(&"player_center", center)
		material.set_shader_parameter(&"view_camera", _camera.global_position)
