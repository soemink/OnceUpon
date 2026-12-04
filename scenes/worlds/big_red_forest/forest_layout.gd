@tool
extends Node3D

const TREE: PackedScene = preload("res://scenes/worlds/demo_map/woodland_tree.tscn")
const ASPEN: PackedScene = preload("res://scenes/worlds/big_red_forest/aspen_tree.tscn")
const BRUSH_TEXTURE: Texture2D = preload("res://assets/art/environments/big_red_forest/bush_sprite_pass2.png")
const BRUSH_POSITIONS: PackedVector2Array = [
	Vector2(-27.5, 6.3), Vector2(-26.7, 6.6), Vector2(-25.6, 1.4),
	Vector2(-21.8, 7.0), Vector2(-20.9, 7.2), Vector2(-19.2, 0.8),
	Vector2(-15.8, 5.0), Vector2(-14.9, 5.4), Vector2(-12.4, 0.4),
	Vector2(-10.3, 4.9), Vector2(-8.9, 4.6), Vector2(-5.9, -3.1),
	Vector2(-5.3, -3.9), Vector2(-10.9, -5.7), Vector2(-11.6, -6.5),
	Vector2(-16.1, -11.1), Vector2(-15.5, -11.8), Vector2(-2.8, 4.2),
	Vector2(-1.8, 4.7), Vector2(3.7, -1.7), Vector2(4.6, -2.0),
	Vector2(9.8, 4.8), Vector2(10.5, 5.6), Vector2(13.5, -1.3),
	Vector2(15.7, -2.8), Vector2(15.0, -2.0), Vector2(22.7, -5.5),
	Vector2(23.4, -5.9), Vector2(14.4, 11.8), Vector2(15.3, 12.2),
]
const MAP_ORIGIN: Vector2 = Vector2(-38.0, -28.0)
const CELL_SIZE: float = 0.5
const COLUMNS: int = 152
const ROWS: int = 104

@export var ground_material: ShaderMaterial
@export var main_trail: PackedVector2Array
@export var mateo_trail: PackedVector2Array
@export var south_trail: PackedVector2Array
@export var mateo_clearing: Rect2
@export var east_clearing: Rect2
@export var south_clearing: Rect2
@export_tool_button("Rebuild forest layout") var rebuild_action: Callable = _rebuild

var _generated: Node3D
var _wood_depth: PackedFloat32Array


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if ground_material == null or main_trail.size() < 2:
		return
	if is_instance_valid(_generated):
		remove_child(_generated)
		_generated.queue_free()

	_generated = Node3D.new()
	_generated.name = &"GeneratedForest"
	add_child(_generated)
	_build_layout()
	_place_woods()
	_place_brush()


func _build_layout() -> void:
	var image: Image = Image.create_empty(COLUMNS, ROWS, false, Image.FORMAT_RGB8)
	_wood_depth.resize(COLUMNS * ROWS)
	for row: int in range(ROWS):
		for column: int in range(COLUMNS):
			var point: Vector2 = MAP_ORIGIN + (Vector2(column, row) + Vector2(0.5, 0.5)) * CELL_SIZE
			var trail: float = minf(
				_trail_distance(point, main_trail) - 2.05,
				minf(_trail_distance(point, mateo_trail) - 1.75, _trail_distance(point, south_trail) - 1.7)
			)
			var clearing: float = minf(
				_clearing_distance(point, mateo_clearing),
				minf(_clearing_distance(point, east_clearing), _clearing_distance(point, south_clearing))
			)
			var woods: float = minf(trail, clearing)
			_wood_depth[row * COLUMNS + column] = woods
			image.set_pixel(column, row, Color(
				1.0 - smoothstep(-1.0, 0.8, trail),
				smoothstep(-0.55, 1.55, woods),
				maxf(_junction_weight(point, mateo_trail), _junction_weight(point, south_trail))
			))

	var material: ShaderMaterial = ground_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"forest_layout", ImageTexture.create_from_image(image))
	material.set_shader_parameter(&"layout_origin", MAP_ORIGIN)
	material.set_shader_parameter(&"layout_size", Vector2(COLUMNS, ROWS) * CELL_SIZE)

	var ground: PlaneMesh = PlaneMesh.new()
	ground.size = Vector2(100, 126)
	ground.material = material
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = &"ForestGround"
	surface.mesh = ground
	_generated.add_child(surface)


func _trail_distance(point: Vector2, trail: PackedVector2Array) -> float:
	var nearest_squared: float = INF
	for i: int in range(1, trail.size()):
		var center: Vector2 = Geometry2D.get_closest_point_to_segment(point, trail[i - 1], trail[i])
		nearest_squared = minf(nearest_squared, point.distance_squared_to(center))
	return sqrt(nearest_squared)


func _clearing_distance(point: Vector2, clearing: Rect2) -> float:
	var radii: Vector2 = clearing.size * 0.5
	if radii.x <= 0.0 or radii.y <= 0.0:
		return INF
	return (((point - clearing.get_center()) / radii).length() - 1.0) * minf(radii.x, radii.y)


func _junction_weight(point: Vector2, trail: PackedVector2Array) -> float:
	if trail.is_empty():
		return 0.0
	return 1.0 - smoothstep(1.25, 4.1, point.distance_to(trail[0]))


func _place_woods() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 48126
	for row: int in range(3, ROWS - 3, 5):
		for column: int in range(3, COLUMNS - 3, 5):
			var cell: Vector2i = Vector2i(column + random.randi_range(-2, 2), row + random.randi_range(-2, 2))
			var depth: float = _wood_depth[cell.y * COLUMNS + cell.x]
			if depth < 0.95 or (depth > 7.0 and random.randf() < 0.26):
				continue
			var point: Vector2 = MAP_ORIGIN + (Vector2(cell) + Vector2(0.5, 0.5)) * CELL_SIZE
			# Alternate species in small stands without changing the seeded paths or trunks.
			var stand: int = floori(point.x / 4.0) * 3 + floori(point.y / 5.0) * 5
			_place_tree(point, random, ASPEN if posmod(stand, 9) < 2 else TREE)
	_build_wooded_perimeter(random)


func _place_tree(point: Vector2, random: RandomNumberGenerator, tree_scene: PackedScene = TREE) -> void:
	var tree: Node3D = tree_scene.instantiate() as Node3D
	tree.position = Vector3(point.x, 0.0, point.y)
	tree.rotation.y = random.randf_range(0.0, TAU)
	tree.scale = Vector3.ONE * random.randf_range(0.72, 1.18)
	_generated.add_child(tree)


func _place_brush() -> void:
	var brush: Node3D = Node3D.new()
	brush.name = &"Brush"
	_generated.add_child(brush)

	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 29017
	for point: Vector2 in BRUSH_POSITIONS:
		var sprite: Sprite3D = Sprite3D.new()
		var height: float = random.randf_range(0.55, 0.95)
		sprite.texture = BRUSH_TEXTURE
		sprite.position = Vector3(point.x, 0.015, point.y)
		sprite.pixel_size = height / float(BRUSH_TEXTURE.get_height())
		sprite.offset.y = float(BRUSH_TEXTURE.get_height()) * 0.5
		sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sprite.flip_h = random.randf() < 0.5
		sprite.modulate = Color(0.85, random.randf_range(0.72, 0.86), 0.85)
		brush.add_child(sprite)


func _build_wooded_perimeter(random: RandomNumberGenerator) -> void:
	# Inside the map, only the individual trunks and props block movement.
	var start: Vector2 = MAP_ORIGIN + Vector2.ONE
	var end: Vector2 = MAP_ORIGIN + Vector2(COLUMNS, ROWS) * CELL_SIZE - Vector2.ONE
	var corners: PackedVector2Array = PackedVector2Array([start, Vector2(end.x, start.y), end, Vector2(start.x, end.y)])
	var boundary: StaticBody3D = StaticBody3D.new()
	boundary.name = &"MapPerimeter"
	_generated.add_child(boundary)

	for index: int in range(corners.size()):
		var a: Vector2 = corners[index]
		var b: Vector2 = corners[(index + 1) % corners.size()]
		var midpoint: Vector2 = (a + b) * 0.5
		var span: Vector2 = (b - a).abs()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(span.x + 0.5, 2.5, span.y + 0.5)
		var collider: CollisionShape3D = CollisionShape3D.new()
		collider.position = Vector3(midpoint.x, 1.25, midpoint.y)
		collider.shape = shape
		boundary.add_child(collider)

		var count: int = ceili(a.distance_to(b) / 1.8)
		for tree_index: int in range(count):
			_place_tree(a.lerp(b, float(tree_index) / count), random)
