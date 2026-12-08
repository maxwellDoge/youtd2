class_name CreepModel3D extends Node3D

# Root node of creep model. Keeps a simplified version of
# the AnimatedSprite2D interface which was used by 2D creep
# sprites: play(animation), speed_scale and
# animation_finished signal.
# 
# Animations are procedural:
# - "slow_run_*" and "fly_*" animations make the model bob
#   up and down
# - "death_*" animations make the model fall over and sink
# 
# Model is rotated to face movement direction by
# set_facing_angle(). Front of the model is -Z axis.
# 
# NOTE: to replace placeholder model with a real model,
# replace children of this node. If real model has an
# AnimationPlayer, then animations with names from creep.gd
# (slow_run_E, death_S, etc) will be played on it.


signal animation_finished()


const BOB_HEIGHT: float = 0.06
const BOB_FREQUENCY: float = 2.5
const DEATH_DURATION: float = 0.8

var speed_scale: float = 1.0

var _animation: String = ""
var _time: float = 0.0
var _death_progress: float = -1.0
var _base_position: Vector3 = Vector3.ZERO
var _base_rotation_x: float = 0.0
var _base_scale: Vector3 = Vector3.ONE
var _animation_player: AnimationPlayer = null


func _ready():
	_base_position = position
	_base_rotation_x = rotation.x
	_base_scale = scale

	var animation_player_list: Array[Node] = find_children("*", "AnimationPlayer", true, false)
	if !animation_player_list.is_empty():
		_animation_player = animation_player_list[0] as AnimationPlayer


func _process(delta: float):
	if _animation.is_empty():
		return

	_time += delta * speed_scale

	if _death_progress >= 0.0:
		_process_death(delta)
	else:
		var bob: float = abs(sin(_time * BOB_FREQUENCY * PI)) * BOB_HEIGHT
		position = _base_position + Vector3(0, bob, 0)


#########################
###       Public      ###
#########################

func play(animation_name: String = ""):
	if animation_name == _animation:
		return

	_animation = animation_name

	if _animation_player != null && _animation_player.has_animation(animation_name):
		_animation_player.play(animation_name)
		_animation_player.speed_scale = speed_scale

	if animation_name.begins_with("death"):
		_death_progress = 0.0
	else:
		_death_progress = -1.0


func get_animation() -> String:
	return _animation


func set_speed_scale(value: float):
	speed_scale = value

	if _animation_player != null:
		_animation_player.speed_scale = value


func get_speed_scale() -> float:
	return speed_scale


# Angle is top down, in degrees, with respect to positive X
# axis of wc3 coordinates
func set_facing_angle(angle_degrees: float):
	var angle: float = deg_to_rad(angle_degrees)
#	NOTE: wc3 x maps to world x and wc3 y maps to world z
	var direction: Vector3 = Vector3(cos(angle), 0, sin(angle))
	rotation.y = atan2(-direction.x, -direction.z)


#########################
###      Private      ###
#########################

func _process_death(delta: float):
	if _death_progress >= 1.0:
		return

	_death_progress = min(1.0, _death_progress + delta * speed_scale / DEATH_DURATION)

#	Fall over forward, then flatten
	rotation.x = _base_rotation_x - _death_progress * PI / 2
	scale = _base_scale * lerpf(1.0, 0.7, _death_progress)
	position = _base_position

	if _death_progress >= 1.0:
		animation_finished.emit()
