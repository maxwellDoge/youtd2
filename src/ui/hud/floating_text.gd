class_name FloatingText extends Node3D


const SEC_TO_MSEC: float = 1000


@export var label: Label3D

# NOTE: customize these values before calling adding
# floating text to scene
var text: String = "placeholder"
# The amount of time in seconds, after which floating text disappears
var duration: float = 4.0
# The amount of time in seconds, after which floating text starts fading
var fadepoint: float = 2.0
# NOTE: velocity is in screen pixels/ms. Negative y means
# moving up.
var velocity: Vector2 = Vector2(0, -0.05)
var color: Color = Color.WHITE
# This random offset is applied to the initial position of
# the floating text, both x and y coordinates. In pixels.
var random_offset: float = 0.0


#########################
###     Built-in      ###
#########################

func _ready():
	label.text = text
	label.modulate = color

	var random_offset_pixels: Vector2 = Vector2(Globals.local_rng.randf_range(-random_offset, random_offset), Globals.local_rng.randf_range(-random_offset, random_offset))
	position += _pixels_to_world(random_offset_pixels)

# 	Text bounces up and right
	var pos_tween = create_tween()
	var duration_msec: float = duration * SEC_TO_MSEC
	var offset: Vector3 = _pixels_to_world(velocity * duration_msec)
	pos_tween.tween_property(self, "position",
		position + offset,
		1.0 * duration).set_trans(Tween.TRANS_LINEAR)

# 	Text fades away to nothing at the end
	if fadepoint < duration:
		var modulate_tween = create_tween()
		var fade_duration: float = duration - fadepoint
		modulate_tween.tween_property(label, "modulate",
			Color(color.r, color.g, color.b, 0),
			fade_duration).set_trans(Tween.TRANS_LINEAR).set_delay(fadepoint)
		modulate_tween.parallel().tween_property(label, "outline_modulate",
			Color(0, 0, 0, 0),
			fade_duration).set_trans(Tween.TRANS_LINEAR).set_delay(fadepoint)

	var queue_free_tween = create_tween()
	queue_free_tween.tween_callback(queue_free).set_delay(duration)

	var enable_floating_text: bool = Settings.get_bool_setting(Settings.ENABLE_FLOATING_TEXT)
	visible = enable_floating_text


# Converts screen-space pixel offset to world offset. Screen
# x maps to world x and screen y maps to world height.
func _pixels_to_world(value: Vector2) -> Vector3:
	var value_wc3: Vector2 = value / Constants.WC3_DISTANCE_TO_PIXELS
	var value_world: Vector2 = value_wc3 / Constants.WORLD_UNIT

	return Vector3(value_world.x, -value_world.y, 0)
