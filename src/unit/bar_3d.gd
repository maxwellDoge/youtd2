@tool
class_name Bar3D extends Node3D

# Bar displayed above units, for example health or mana.
# Implemented as two camera-facing quads: background and
# fill. Mimics the parts of ProgressBar API which are used
# by game code (value, min/max, ratio).
# 
# If use_gradient is enabled, fill color changes based on
# ratio: color3 at full value, color2 at middle, color1 when
# close to 0%.


@export var bar_size: Vector2 = Vector2(0.8, 0.08):
	set(value):
		bar_size = value
		_update_visual()
@export var background_color: Color = Color(0, 0, 0, 0.75):
	set(value):
		background_color = value
		_update_visual()
@export var fill_color: Color = Color(0.2, 0.4, 1.0, 1.0):
	set(value):
		fill_color = value
		_update_visual()
@export var use_gradient: bool = false:
	set(value):
		use_gradient = value
		_update_visual()
@export var color3: Color = Color(0.176471, 0.960784, 0, 1)
@export var color2: Color = Color(1, 0.635294, 0.0745098, 1)
@export var color1: Color = Color(0.698039, 0, 0, 1)

@export var min_value: float = 0.0:
	set(new_value):
		min_value = new_value
		_update_visual()
@export var max_value: float = 100.0:
	set(new_value):
		max_value = new_value
		_update_visual()
@export var value: float = 100.0:
	set(new_value):
		value = clampf(new_value, min_value, max(min_value, max_value))
		_update_visual()

var ratio: float:
	get:
		return get_ratio()
	set(new_ratio):
		value = min_value + clampf(new_ratio, 0.0, 1.0) * (max_value - min_value)

var _background: MeshInstance3D = null
var _fill: MeshInstance3D = null
var _background_material: StandardMaterial3D = null
var _fill_material: StandardMaterial3D = null


func _init():
	_background_material = _make_material(0)
	_fill_material = _make_material(1)

	_background = _make_quad(_background_material)
	add_child(_background, false, Node.INTERNAL_MODE_FRONT)

	_fill = _make_quad(_fill_material)
	add_child(_fill, false, Node.INTERNAL_MODE_FRONT)

	_update_visual()


#########################
###       Public      ###
#########################

func set_max(new_max: float):
	max_value = new_max


func get_max() -> float:
	return max_value


func set_min(new_min: float):
	min_value = new_min


func get_min() -> float:
	return min_value


func set_value(new_value: float):
	value = new_value


func get_value() -> float:
	return value


func set_as_ratio(new_ratio: float):
	ratio = new_ratio


func get_ratio() -> float:
	var range_size: float = max_value - min_value
	if range_size <= 0:
		return 0.0

	return clampf((value - min_value) / range_size, 0.0, 1.0)


#########################
###      Private      ###
#########################

func _make_material(priority: int) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.no_depth_test = true
	material.render_priority = 10 + priority

	return material


func _make_quad(material: StandardMaterial3D) -> MeshInstance3D:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2.ONE
	mesh.material = material

	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	return mesh_instance


func _update_visual():
	if _background == null || _fill == null:
		return

	var current_ratio: float = get_ratio()

	_background.scale = Vector3(bar_size.x, bar_size.y, 1)
	_background_material.albedo_color = background_color

#	NOTE: fill is left-aligned. Camera doesn't rotate around
#	vertical axis, so world x axis matches screen x axis.
	var fill_width: float = max(bar_size.x * current_ratio, 0.0001)
	_fill.scale = Vector3(fill_width, bar_size.y, 1)
	_fill.position.x = -bar_size.x / 2 + fill_width / 2
	_fill.visible = current_ratio > 0

	var current_fill_color: Color
	if use_gradient:
		if current_ratio > 0.75:
			current_fill_color = color3
		elif current_ratio > 0.5:
			current_fill_color = lerp(color2, color3, (current_ratio - 0.5) * 4)
		elif current_ratio > 0.25:
			current_fill_color = lerp(color1, color2, (current_ratio - 0.25) * 4)
		else:
			current_fill_color = color1
	else:
		current_fill_color = fill_color

	_fill_material.albedo_color = current_fill_color
