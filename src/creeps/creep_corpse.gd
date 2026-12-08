class_name CreepCorpse extends Unit


# Corpse visual created after creep dies. Fades away slowly
# then disappears.
# 
# NOTE: this code is very easy to change in such a way that
# it creates a new desync source. It looks like it's visuals
# only but it's not - it affects game logic sometimes.
# Corpses are used by Undistrubed Crypt tower to deal AoE
# damage centered on corpse positions. Therefore, corpse
# properties like position and duration MUST be synced with
# the game client and game speed. That is why a ManualTimer
# is used for expiry instead of a tween.
# 
# Note that for the position and modulate of the sprite (not
# root node), it's ok to use tweens because these properties
# won't have any effect on game logic. But these tweens do
# need to be synced to game speed - otherwise it looks weird
# on fast game speeds.


const DURATION: float = 10
const RANDOM_OFFSET: float = 5

var _creep_uid: int = 0
var _creep_unit_scale: float = 1.0

@export var _sprite: Node3D
@export var _visual: Node3D
@export var _expire_timer: ManualTimer

var _corpse_tint: Color = Color.WHITE


#########################
###     Built-in      ###
#########################

func _ready():
	super()

	add_to_group("corpses")

	_set_visual_node(_visual)

#	NOTE: need to inherit creep unit scale in case creep's
#	scale is altered
	_visual.scale = Vector3.ONE * _creep_unit_scale
	
	_expire_timer.start(DURATION)

	var game_speed: int = Globals.get_update_ticks_per_physics_tick()

#	Move corpse to a random small offset during death
#	animation. Otherwise corpses line up perfectly and it
#	looks weird.
	var position_tween = create_tween()
	position_tween.set_speed_scale(game_speed)
	var random_offset_top_down: Vector2 = Vector2(
		RANDOM_OFFSET * Globals.local_rng.randf_range(-1, 1),
		RANDOM_OFFSET * Globals.local_rng.randf_range(-1, -1))
	var random_offset_world: Vector3 = VectorUtils.wc3_2d_to_world(random_offset_top_down)
	var final_pos: Vector3 = _sprite.position + random_offset_world
	position_tween.tween_property(_sprite, "position",
		final_pos,
		0.2 * DURATION).set_trans(Tween.TRANS_LINEAR)

	var fade_tween = create_tween()
	fade_tween.set_speed_scale(game_speed)
	fade_tween.tween_method(_set_corpse_tint,
		_corpse_tint, Color(_corpse_tint.r, _corpse_tint.g, _corpse_tint.b, 0),
		0.2 * DURATION).set_delay(0.8 * DURATION).set_trans(Tween.TRANS_LINEAR)


#########################
###       Public      ###
#########################

# NOTE: this uid is invalid because creep is removed from
# game before corpse is created
func get_creep_uid() -> int:
	return _creep_uid


#########################
###      Private      ###
#########################

func _set_corpse_tint(color: Color):
	_corpse_tint = color
	Tint3D.apply(_sprite, color)


# Copies model from creep and starts the death animation.
func _setup_sprite(creep_sprite: CreepModel3D, death_animation: String):
	var model: CreepModel3D = creep_sprite.duplicate() as CreepModel3D

#	NOTE: remove selection outline which may have been
#	copied from creep
	SelectionOutline3D._apply_overlay(model, null)

	var placeholder: Node3D = _sprite
	_sprite = model
	_visual.add_child(model)

	if placeholder != null:
		_visual.remove_child(placeholder)
		placeholder.queue_free()

#	NOTE: play death animation with random speed to make
#	them look more diverse
	model.set_speed_scale(Globals.synced_rng.randf_range(1.0, 1.6))
	model.play(death_animation)


#########################
###     Callbacks     ###
#########################

func _on_expire_timer_timeout():
	remove_from_game()


#########################
###       Static      ###
#########################

static func make(creep: Creep, sprite: CreepModel3D, death_animation: String) -> CreepCorpse:
	var corpse: CreepCorpse = Preloads.corpse_scene.instantiate()
	var player: Player = creep.get_player()
	corpse.set_player(player)
	corpse._setup_sprite(sprite, death_animation)
	corpse._creep_uid = creep.get_uid()
	corpse._creep_unit_scale = creep.get_unit_scale()

	return corpse
