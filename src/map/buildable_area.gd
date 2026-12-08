class_name BuildableArea extends Node3D


# Defines quarter-tiles where a player can build towers. One
# BuildableArea for each Player. Note that this node is used
# for two things:
# - Store buildable cells (generated from original map data)
# - Display buildable area visually while game is running
# 
# The actual logic for checking buildable positions is
# implemented by the BuildSpace class. BuildSpace loads data
# about buildable positions from BuildableAreas when game
# starts.
# 
# Cells are indices in the buildable "quarter-tile" grid, see
# VectorUtils.wc3_2d_to_buildable_grid().


const BUILDABLE_AREA_COLOR: Color = Color8(0, 255, 255)
const BUILDABLE_PULSE_ALPHA_MIN = 0.1
const BUILDABLE_PULSE_ALPHA_MAX = 0.2
const BUILDABLE_PULSE_PERIOD = 1.0
# NOTE: slightly above the build floor to avoid z-fighting
const HEIGHT_OFFSET_WORLD: float = 0.02
const CELL_GAP: float = 0.04

@export var player_id: int
@export var cells: Array[Vector2i] = []

var _material: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("buildable_areas")

	_create_visual()

	var tween = create_tween()
	tween.tween_method(_set_alpha,
		BUILDABLE_PULSE_ALPHA_MAX, BUILDABLE_PULSE_ALPHA_MIN,
		0.5 * BUILDABLE_PULSE_PERIOD).set_trans(Tween.TRANS_LINEAR)
	tween.tween_method(_set_alpha,
		BUILDABLE_PULSE_ALPHA_MIN, BUILDABLE_PULSE_ALPHA_MAX,
		0.5 * BUILDABLE_PULSE_PERIOD).set_trans(Tween.TRANS_LINEAR).set_delay(0.5 * BUILDABLE_PULSE_PERIOD)
	tween.set_loops()


func get_used_cells() -> Array[Vector2i]:
	return cells.duplicate()


func _set_alpha(alpha: float):
	if _material == null:
		return

	_material.albedo_color = Color(BUILDABLE_AREA_COLOR, alpha)


func _create_visual():
	if cells.is_empty():
		return

	var quarter_size: float = VectorUtils.wc3_distance_to_world(Constants.TILE_SIZE_WC3 / 2)

	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2(quarter_size - CELL_GAP, quarter_size - CELL_GAP)

	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_color = Color(BUILDABLE_AREA_COLOR, BUILDABLE_PULSE_ALPHA_MAX)
	mesh.material = _material

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = cells.size()

	var floor_height: float = VectorUtils.wc3_distance_to_world(Constants.BUILD_FLOOR_HEIGHT_WC3) + HEIGHT_OFFSET_WORLD
#	NOTE: buildable grid is rotated by 45 degrees relative
#	to world axes
	var basis: Basis = Basis(Vector3.UP, deg_to_rad(45))

	for i in range(cells.size()):
		var cell: Vector2i = cells[i]
		var center_wc3: Vector2 = VectorUtils.buildable_cell_to_wc3_2d(cell)
		var center_world: Vector3 = VectorUtils.wc3_2d_to_world(center_wc3)
		center_world.y = floor_height
		multimesh.set_instance_transform(i, Transform3D(basis, center_world))

	var multimesh_instance: MultiMeshInstance3D = MultiMeshInstance3D.new()
	multimesh_instance.multimesh = multimesh
	multimesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(multimesh_instance)
