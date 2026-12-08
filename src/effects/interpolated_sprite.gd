class_name InterpolatedSprite extends Node3D


# Draws a visual between two units, or two points.

# NOTE: this is the analog of Lightning class in JASS
# Lightning.createFromUnitToUnit() in JASS
# Lightning.createFromUnitToPoint() in JASS
# Lightning.createFromPointToUnit() in JASS
# Lightning.createFromPointToPoint() in JASS
# Instead do this:
# InterpolatedSprite.create_from_unit_to_unit(InterpolatedSprite.LIGHTNING, ...)


const LIGHTNING: String = "res://src/sprites/lightning_animation.tscn"
const DEFAULT_BASE_LENGTH: float = 1.0


var _sprite_scene_path: String
var _start_unit: Unit
var _end_unit: Unit
var _last_start_pos: Vector3 = Vector3.ZERO
var _last_end_pos: Vector3 = Vector3.ZERO
var _visual_root: Node3D
var _base_length: float = DEFAULT_BASE_LENGTH
var _lifetime_timer: ManualTimer

# Emulates CanvasItem.modulate from the 2D version.
var modulate: Color = Color.WHITE:
	set(value):
		modulate = value
		Tint3D.apply(self, value)


#########################
###     Built-in      ###
#########################

func _ready():
	var sprite_scene: PackedScene = load(_sprite_scene_path)
	var sprite: Node = sprite_scene.instantiate()

	if !(sprite is Node3D):
		push_error("InterpolatedSprite must receive a scene with Node3D root. Invalid scene: ", _sprite_scene_path)
		_visual_root = null

		return

	_visual_root = sprite as Node3D
	add_child(_visual_root)

	_base_length = _get_base_length()

	_lifetime_timer = ManualTimer.new()
	_lifetime_timer.timeout.connect(_on_lifetime_timer_timeout)
	add_child(_lifetime_timer)
	
	_update_transform()


func _process(_delta: float):
	_update_transform()


#########################
###      Private      ###
#########################

func _update_transform():
	if _visual_root == null:
		return

# 	NOTE: if either of the units becomes invalid, use last
# 	known position of the unit
# 	NOTE: use is_instance_valid() instead of
# 	Utils.unit_is_valid() because we also want to keep track
# 	of positions of dead units
	var start_pos: Vector3
	if is_instance_valid(_start_unit):
		start_pos = _start_unit.get_visual_position()
		_last_start_pos = start_pos
	else:
		start_pos = _last_start_pos

	var end_pos: Vector3
	if is_instance_valid(_end_unit):
		end_pos = _end_unit.get_visual_position()
		_last_end_pos = end_pos
	else:
		end_pos = _last_end_pos
	
	var diff_vector: Vector3 = end_pos - start_pos
	var middle: Vector3 = start_pos + diff_vector / 2.0
	var distance: float = diff_vector.length()

	if distance < 0.0001:
		global_position = middle

		return

	var length_scale: float = distance / _base_length
	var thickness: float = maxf(1.0, sqrt(length_scale))

	global_position = middle
	look_at(end_pos, Vector3.UP)
	scale = Vector3(thickness, thickness, length_scale)


func _get_base_length() -> float:
	if _visual_root == null:
		return DEFAULT_BASE_LENGTH

	var mesh_instance: MeshInstance3D = _find_mesh_instance(_visual_root)
	if mesh_instance != null && mesh_instance.mesh != null:
		var mesh_aabb: AABB = mesh_instance.get_aabb()
		var depth: float = mesh_aabb.size.z

		if depth > 0.0001:
			return depth

	return DEFAULT_BASE_LENGTH


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D

	for child in node.get_children():
		var found: MeshInstance3D = _find_mesh_instance(child)

		if found != null:
			return found

	return null


#########################
###     Callbacks     ###
#########################

func _on_lifetime_timer_timeout():
	queue_free()


#########################
### Setters / Getters ###
#########################

func set_lifetime(lifetime: float):
	_lifetime_timer.start(lifetime)


#########################
###       Static      ###
#########################

static func create_from_unit_to_unit(sprite_scene_path: String, start_unit: Unit, end_unit: Unit) -> InterpolatedSprite:
	var interpolated_sprite: InterpolatedSprite = InterpolatedSprite._create_internal(sprite_scene_path, start_unit, end_unit, Vector3.ZERO, Vector3.ZERO)
	
	return interpolated_sprite


static func create_from_point_to_point(sprite_scene_path: String, start_pos: Vector3, end_pos: Vector3) -> InterpolatedSprite:
	var interpolated_sprite: InterpolatedSprite = InterpolatedSprite._create_internal(sprite_scene_path, null, null, start_pos, end_pos)
	
	return interpolated_sprite


static func create_from_unit_to_point(sprite_scene_path: String, start_unit: Unit, end_pos: Vector3) -> InterpolatedSprite:
	var interpolated_sprite: InterpolatedSprite = InterpolatedSprite._create_internal(sprite_scene_path, start_unit, null, Vector3.ZERO, end_pos)
	
	return interpolated_sprite



static func create_from_point_to_unit(sprite_scene_path: String, start_pos: Vector3, end_unit: Unit) -> InterpolatedSprite:
	var interpolated_sprite: InterpolatedSprite = InterpolatedSprite._create_internal(sprite_scene_path, null, end_unit, start_pos, Vector3.ZERO)
	
	return interpolated_sprite


static func _create_internal(sprite_scene_path: String, start_unit: Unit, end_unit: Unit, start_pos_3d: Vector3, end_pos_3d: Vector3) -> InterpolatedSprite:
	var start_pos: Vector3 = VectorUtils.wc3_to_world(start_pos_3d)
	var end_pos: Vector3 = VectorUtils.wc3_to_world(end_pos_3d)

	var interpolated_sprite: InterpolatedSprite = InterpolatedSprite.new()
	interpolated_sprite._sprite_scene_path = sprite_scene_path
	interpolated_sprite._start_unit = start_unit
	interpolated_sprite._end_unit = end_unit
	interpolated_sprite._last_start_pos = start_pos
	interpolated_sprite._last_end_pos = end_pos

	Utils.add_object_to_world(interpolated_sprite)

	return interpolated_sprite