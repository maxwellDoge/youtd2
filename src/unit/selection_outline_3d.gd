class_name SelectionOutline3D extends Node3D

# Draws an outline around a target model when this node is
# visible. Outline is implemented by setting an overlay
# material on all geometry of the target model.

const OUTLINE_SHADER: Shader = preload("res://resources/shaders/outline_3d.gdshader")
# Converts outline thickness from original 2D pixel values
# to world units
const THICKNESS_PIXELS_TO_WORLD: float = 0.01

var material: ShaderMaterial = null
var _target: Node3D = null


func _init():
	material = ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	visibility_changed.connect(_update_overlay)


func set_target(target: Node3D):
	if _target != null && is_instance_valid(_target):
		_apply_overlay(_target, null)

	_target = target
	_update_overlay()


func set_line_color(color: Color):
	material.set_shader_parameter("line_color", color)


func set_line_thickness(thickness_pixels: float):
	material.set_shader_parameter("line_thickness", thickness_pixels * THICKNESS_PIXELS_TO_WORLD)


func _update_overlay():
	if _target == null || !is_instance_valid(_target):
		return

	var overlay: Material
	if visible:
		overlay = material
	else:
		overlay = null

	_apply_overlay(_target, overlay)


static func _apply_overlay(node: Node, overlay: Material):
	if node is GeometryInstance3D && !(node is Label3D) && !(node is SpriteBase3D):
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		geometry.material_overlay = overlay

	for child in node.get_children():
		_apply_overlay(child, overlay)
