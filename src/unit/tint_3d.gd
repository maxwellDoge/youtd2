class_name Tint3D

# Emulates CanvasItem.modulate for 3D models. Multiplies
# original color of all geometry inside a node by a tint
# color. Materials are duplicated per mesh instance on first
# use so that tint doesn't affect other instances which
# share the same material.

const META_MATERIAL: String = "tint_material"
const META_ORIGINAL_COLOR: String = "tint_original_color"
const META_ORIGINAL_TRANSPARENCY: String = "tint_original_transparency"


static func apply(root: Node, color: Color):
	if root == null:
		return

	_apply_recursive(root, color)


static func _apply_recursive(node: Node, color: Color):
	if node is MeshInstance3D:
		_apply_to_mesh_instance(node as MeshInstance3D, color)
	elif node is SpriteBase3D || node is Label3D:
		if !node.has_meta(META_ORIGINAL_COLOR):
			node.set_meta(META_ORIGINAL_COLOR, node.modulate)
		var original: Color = node.get_meta(META_ORIGINAL_COLOR)
		node.modulate = original * color
	elif node is CPUParticles3D:
		var particles: CPUParticles3D = node as CPUParticles3D
		if !particles.has_meta(META_ORIGINAL_COLOR):
			particles.set_meta(META_ORIGINAL_COLOR, particles.color)
		var original: Color = particles.get_meta(META_ORIGINAL_COLOR)
		particles.color = original * color

	for child in node.get_children():
		_apply_recursive(child, color)


static func _apply_to_mesh_instance(mesh_instance: MeshInstance3D, color: Color):
	var material: BaseMaterial3D = _get_tint_material(mesh_instance)

	if material == null:
		return

	var original_color: Color = mesh_instance.get_meta(META_ORIGINAL_COLOR)
	var original_transparency: int = mesh_instance.get_meta(META_ORIGINAL_TRANSPARENCY)
	var final_color: Color = original_color * color
	material.albedo_color = final_color

	if final_color.a < 1.0 && original_transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		material.transparency = original_transparency as BaseMaterial3D.Transparency


static func _get_tint_material(mesh_instance: MeshInstance3D) -> BaseMaterial3D:
	if mesh_instance.has_meta(META_MATERIAL):
		return mesh_instance.get_meta(META_MATERIAL)

	var source: Material = mesh_instance.material_override
	if source == null && mesh_instance.mesh != null && mesh_instance.mesh.get_surface_count() > 0:
		source = mesh_instance.get_active_material(0)

	var material: BaseMaterial3D
	if source is BaseMaterial3D:
		material = source.duplicate() as BaseMaterial3D
	elif source == null:
		material = StandardMaterial3D.new()
	else:
		return null

	mesh_instance.material_override = material
	mesh_instance.set_meta(META_MATERIAL, material)
	mesh_instance.set_meta(META_ORIGINAL_COLOR, material.albedo_color)
	mesh_instance.set_meta(META_ORIGINAL_TRANSPARENCY, material.transparency)

	return material
