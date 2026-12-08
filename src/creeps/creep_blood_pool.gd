extends Node3D


# Blood pool visual created after creep dies. Fades away
# slowly then disappears. Note that this is not the corpse.


const DURATION: float = 60

@export var _sprite: MeshInstance3D

var _color: Color = Color.WHITE


func _ready():
	var original_material: BaseMaterial3D = _sprite.get_active_material(0) as BaseMaterial3D
	var material: StandardMaterial3D = StandardMaterial3D.new()
	if original_material != null:
		material = original_material.duplicate() as StandardMaterial3D
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sprite.material_override = material
	_color = material.albedo_color

#	Start out transparent
	_set_alpha(0.0)

#	Randomize properties of blood pool to make them look
#	varied
	var random_offset: Vector3 = Vector3(Globals.synced_rng.randf_range(-10, 10), 0, Globals.synced_rng.randf_range(-10, 10)) / Constants.WORLD_UNIT
	_sprite.position += random_offset

	var random_scale_x: float = Globals.synced_rng.randf_range(0.95, 1.05)
	var random_scale_z: float = Globals.synced_rng.randf_range(0.95, 1.05)
	var random_scale: float = Globals.synced_rng.randf_range(0.7, 1.0)
	_sprite.scale = Vector3(random_scale_x * random_scale, 1, random_scale_z * random_scale)

#	NOTE: keep calls to rng in same order as in 2D version
#	to avoid changing rng sequence
	var _flip_h: bool = Utils.rand_chance(Globals.synced_rng, 0.5)
	var _flip_v: bool = Utils.rand_chance(Globals.synced_rng, 0.5)

	var transparency_max: float = Globals.synced_rng.randf_range(0.4, 0.6)

# 	Blood pool fades in shortly after creep death animation
# 	falls to the ground.
# 	Then it slowly fades away.
	var game_speed: int = Globals.get_update_ticks_per_physics_tick()
	var modulate_tween = create_tween()
	modulate_tween.set_speed_scale(game_speed)
	modulate_tween.tween_method(_set_alpha, 0.0, transparency_max, 1.0).set_delay(1.0)
	modulate_tween.tween_method(_set_alpha, transparency_max, 0.0,
		0.6 * DURATION).set_delay(0.4 * DURATION).set_trans(Tween.TRANS_LINEAR)
	modulate_tween.finished.connect(_on_fade_finished)


func _set_alpha(alpha: float):
	var material: StandardMaterial3D = _sprite.material_override as StandardMaterial3D
	if material == null:
		return

	material.albedo_color = Color(_color.r, _color.g, _color.b, alpha)


func _on_fade_finished():
	queue_free()
