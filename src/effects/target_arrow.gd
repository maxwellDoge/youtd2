extends Node3D


# A bouncing arrow pointing down. Used to indicate a
# targeted creep.


const BOUNCE_TIME: float = 0.3
const BOUNCE_HEIGHT_WC3: float = 30.0 / Constants.WC3_DISTANCE_TO_PIXELS
const ARROW_TEXTURE: Texture2D = preload("res://assets/effects/arrow.png")


var _visual: Sprite3D
var _rest_position: Vector3


func _ready():
	_visual = _find_sprite3d_child()

	if _visual == null:
		_visual = Sprite3D.new()
		_visual.texture = ARROW_TEXTURE
		_visual.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_visual.modulate = Color(1, 1, 1, 0.784314)
		_visual.position.y = VectorUtils.wc3_distance_to_world(100.0)
		add_child(_visual)

	_rest_position = _visual.position

	var pos_tween: Tween = create_tween()
	pos_tween.tween_property(
		_visual,
		"position",
		_rest_position + Vector3(0, VectorUtils.wc3_distance_to_world(BOUNCE_HEIGHT_WC3), 0),
		BOUNCE_TIME
	).set_ease(Tween.EASE_IN)
	pos_tween.tween_property(
		_visual,
		"position",
		_rest_position,
		BOUNCE_TIME
	).set_delay(BOUNCE_TIME).set_ease(Tween.EASE_IN)
	pos_tween.set_loops()


func _find_sprite3d_child() -> Sprite3D:
	for child in get_children():
		if child is Sprite3D:
			return child as Sprite3D

	return null