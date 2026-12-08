class_name SelectionIndicator extends Node3D

# Draws a flat ring on the ground to indicate unit being
# selected or unit being hovered by mouse.

const RING_THICKNESS_WORLD: float = 0.06
const HEIGHT_OFFSET_WORLD: float = 0.03

# NOTE: set this to change size of drawn circle. Value is a
# radius in isometric pixels, same as in original 2D
# version, converted to world units internally.
var visual_size: float = 10.0:
	set(value):
		visual_size = value
		_update_mesh()

var _mesh_instance: MeshInstance3D = null
var _mesh: TorusMesh = null
var _material: StandardMaterial3D = null


func _init():
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color.WHITE
	_material.no_depth_test = false

	_mesh = TorusMesh.new()
	_mesh.rings = 48
	_mesh.ring_segments = 4
	_mesh.material = _material

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh_instance.position.y = HEIGHT_OFFSET_WORLD
	_mesh_instance.scale = Vector3(1, 0.2, 1)
	add_child(_mesh_instance)

	_update_mesh()


func set_color(color: Color):
	_material.albedo_color = color


func _update_mesh():
	if _mesh == null:
		return

	var radius_world: float = VectorUtils.wc3_distance_to_world(visual_size / Constants.WC3_DISTANCE_TO_PIXELS)
	radius_world = max(radius_world, RING_THICKNESS_WORLD * 2)
	_mesh.outer_radius = radius_world
	_mesh.inner_radius = radius_world - RING_THICKNESS_WORLD
