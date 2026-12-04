extends Node3D

const FOREGROUND_SHADER: Shader = preload("res://scenes/worlds/demo_map/foreground_foliage.gdshader")

var _foreground_materials: Array[ShaderMaterial] = []

@onready var _player: ExplorationPlayer = $Player
@onready var _camera: Camera3D = $CameraRig/Camera3D


func _ready() -> void:
	for node: Node in $Forest.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		var material: ShaderMaterial = mesh.get_active_material(0) as ShaderMaterial
		if material != null and material.shader == FOREGROUND_SHADER and not _foreground_materials.has(material):
			_foreground_materials.append(material)

	_update_foreground()


func _process(_delta: float) -> void:
	_update_foreground()


func _update_foreground() -> void:
	var center: Vector3 = _player.get_global_transform_interpolated().origin + Vector3(0, 0.98, 0)
	for material: ShaderMaterial in _foreground_materials:
		material.set_shader_parameter(&"player_center", center)
		material.set_shader_parameter(&"view_camera", _camera.global_position)
