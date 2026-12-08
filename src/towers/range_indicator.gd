class_name RangeIndicator
extends Node3D

# Shows range of a tower by drawing a ring on the ground.


const POINT_COUNT: int = 100
const LINE_WIDTH: float = 0.06
const HEIGHT_ABOVE_SURFACE: float = 0.03

# NOTE: radius is in wc3 units
@export var radius: float
@export var enable_floor_collisions: bool = true
@export var color: Color:
	set(value):
		color = value
		_prev_pos = Vector3.INF

# NOTE: y_offset is a height offset in wc3 units. Used to
# draw range indicators which affect creeps on the ground
# level, below the tower.
var y_offset: float = 0.0
var _prev_pos: Vector3 = Vector3.INF
var ability_name_english: String = ""

var _mesh_instance: MeshInstance3D
var _mesh: ImmediateMesh
var _material: StandardMaterial3D


#########################
###     Built-in      ###
#########################

func _ready():
	_mesh = ImmediateMesh.new()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _mesh
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)


# NOTE: redraw when position changes because depending on
# position, we need to draw different transparency sections.
# For towers, we never redraw because they don't move.
# For tower preview, we redraw as the mouse moves around.
func _process(_delta: float):
	if !is_visible_in_tree():
		return

	var new_pos: Vector3 = global_position
	var pos_changed: bool = new_pos != _prev_pos
	_prev_pos = new_pos

	if pos_changed:
		_redraw()


#########################
###       Public      ###
#########################

func set_radius(radius_wc3: float):
	radius = radius_wc3
	_prev_pos = Vector3.INF


#########################
###      Private      ###
#########################

func _redraw():
	if _mesh == null:
		return

	_mesh_instance.position.y = VectorUtils.wc3_distance_to_world(y_offset) + HEIGHT_ABOVE_SURFACE

	var transparent_color: Color = Color(color).darkened(0.5)
	transparent_color.a = 0.2

	var radius_world: float = VectorUtils.wc3_distance_to_world(radius)
	var inner_radius: float = max(0.0, radius_world - LINE_WIDTH / 2)
	var outer_radius: float = radius_world + LINE_WIDTH / 2

	var map: Map = Globals.get_map()
	var center_wc3: Vector2 = VectorUtils.world_to_wc3_2d(global_position)

	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	for i in range(POINT_COUNT + 1):
		var angle: float = TAU * i / POINT_COUNT
		var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))

		var point_color: Color = color
		if enable_floor_collisions:
			var point_wc3: Vector2 = center_wc3 + Vector2(radius, 0).rotated(angle)
			var pos_is_on_ground: bool = map != null && map.pos_is_on_ground(point_wc3)

			if !pos_is_on_ground:
				point_color = transparent_color

		_mesh.surface_set_color(point_color)
		_mesh.surface_add_vertex(direction * inner_radius)
		_mesh.surface_set_color(point_color)
		_mesh.surface_add_vertex(direction * outer_radius)

	_mesh.surface_end()


#########################
###       Static      ###
#########################

static func make() -> RangeIndicator:
	var range_indicator: RangeIndicator = Preloads.range_indicator_scene.instantiate()
	return range_indicator
