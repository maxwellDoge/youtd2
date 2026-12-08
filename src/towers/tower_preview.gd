class_name TowerPreview
extends Node3D


@export var _build_space: BuildSpace


const opaque_red := Color(1, 0, 0, 0.5)
const opaque_green := Color(0, 1, 0, 0.5)
const opaque_blue := Color(0, 0, 1, 0.5)
const PEDESTAL_HEIGHT_OFFSET: float = 0.02

var _tower_id: int = 0
var _tower_sprite: Node3D = null
var _snapped_mouse_pos_wc3_2d: Vector2 = Vector2.ZERO

@export var _pedestal: Node3D
@export var _pedestal_up: MeshInstance3D
@export var _pedestal_right: MeshInstance3D
@export var _pedestal_down: MeshInstance3D
@export var _pedestal_left: MeshInstance3D
@export var _range_indicator_container: Node3D
@export var _transform_label: RichTextLabel
@export var _transform_label_container: Control
@export var _sprite_parent: Node3D


func _ready() -> void:
	for pedestal in _get_pedestal_list():
		_setup_pedestal_mesh(pedestal)


func set_tower(tower_id: int):
	if _tower_sprite != null:
		_sprite_parent.remove_child(_tower_sprite)
		_tower_sprite.queue_free()
		_tower_sprite = null

	for old_range_indicator in _range_indicator_container.get_children():
		old_range_indicator.queue_free()

	_tower_id = tower_id

	_tower_sprite = TowerSprites.get_sprite(tower_id)
	_sprite_parent.add_child(_tower_sprite)

	var range_data_list: Array[RangeData] = TowerProperties.get_range_data_list(tower_id)
	var local_player: Player = PlayerManager.get_local_player()
	Utils.setup_range_indicators(range_data_list, _range_indicator_container, local_player)


func set_range_manual(radius: int, friendly: bool, is_attack: bool = false):
	for old_range_indicator in _range_indicator_container.get_children():
		old_range_indicator.queue_free()

	var target_type: TargetType
	if friendly:
		target_type = TargetType.new(TargetType.TOWERS)
	else:
		target_type = TargetType.new(TargetType.CREEPS)

	var range_data: RangeData = RangeData.new("", radius, target_type, is_attack)
	var range_data_list: Array[RangeData] = [range_data]

	var local_player: Player = PlayerManager.get_local_player()
	Utils.setup_range_indicators(range_data_list, _range_indicator_container, local_player)


func get_tower_id() -> int:
	return _tower_id


func get_mouse_pos_wc3_2d() -> Vector2:
	return _snapped_mouse_pos_wc3_2d


func _process(_delta: float):
	if !visible || _tower_sprite == null:
		return

	var pos_wc3: Vector2 = VectorUtils.get_mouse_build_pos_wc3_2d()
	var snapped: Vector2 = VectorUtils.snap_wc3_to_buildable_pos(pos_wc3)
	_snapped_mouse_pos_wc3_2d = snapped
	global_position = VectorUtils.wc3_2d_to_world(snapped, Constants.BUILD_FLOOR_HEIGHT_WC3)

	_update_pedestal_positions(snapped)

	var can_transform: bool = _build_space.can_transform_at_pos(snapped)

	if can_transform:
		Tint3D.apply(_sprite_parent, opaque_blue)
	else:
		Tint3D.apply(_sprite_parent, Color.WHITE)

	_transform_label.visible = can_transform
	_update_transform_label_position()

	var local_player: Player = PlayerManager.get_local_player()
	var build_info: Array = _build_space.get_build_info_for_pos(local_player, snapped)
	var pedestal_list: Array = _get_pedestal_list()

	for i in range(0, 4):
		var quarter_tile_is_ok: bool = build_info[i]
		var pedestal: MeshInstance3D = pedestal_list[i]
		var color: Color

		if can_transform:
			color = opaque_blue
		elif quarter_tile_is_ok:
			color = Color(Color.GREEN, 0.5)
		else:
			color = Color(Color.RED, 0.5)

		_set_pedestal_color(pedestal, color)


func _get_pedestal_list() -> Array:
	return [_pedestal_up, _pedestal_right, _pedestal_down, _pedestal_left]


func _setup_pedestal_mesh(pedestal: MeshInstance3D) -> void:
	var quarter_size: float = VectorUtils.wc3_distance_to_world(Constants.TILE_SIZE_WC3 / 2)
	var gap: float = BuildableArea.CELL_GAP

	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(quarter_size - gap, quarter_size - gap)

	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = opaque_red
	mesh.material = material

	pedestal.mesh = mesh
	pedestal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pedestal.rotation_degrees.y = 45


func _update_pedestal_positions(snapped: Vector2) -> void:
	var pos_map: Vector2i = Vector2i(VectorUtils.wc3_2d_to_buildable_grid(snapped).round())
	var root_world: Vector3 = VectorUtils.wc3_2d_to_world(snapped, Constants.BUILD_FLOOR_HEIGHT_WC3)
	var pedestal_list: Array = _get_pedestal_list()

	for i in range(0, 4):
		var cell: Vector2i = pos_map + BuildSpace.QUARTER_OFFSET_LIST_NORMAL[i]
		var center_wc3: Vector2 = VectorUtils.buildable_cell_to_wc3_2d(cell)
		var center_world: Vector3 = VectorUtils.wc3_2d_to_world(center_wc3, Constants.BUILD_FLOOR_HEIGHT_WC3)
		var pedestal: MeshInstance3D = pedestal_list[i]
		pedestal.position = center_world - root_world + Vector3(0, PEDESTAL_HEIGHT_OFFSET, 0)


func _set_pedestal_color(pedestal: MeshInstance3D, color: Color) -> void:
	var material: StandardMaterial3D = pedestal.mesh.material as StandardMaterial3D
	if material != null:
		material.albedo_color = color


func _update_transform_label_position() -> void:
	var camera: Camera3D = VectorUtils.get_camera()
	if camera == null:
		return

	var label_anchor: Vector3 = global_position + Vector3(0, 1.0, 0)
	var screen_pos: Vector2 = camera.unproject_position(label_anchor)
	_transform_label_container.global_position = screen_pos - Vector2(_transform_label_container.size.x / 2, 0)