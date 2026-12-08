class_name CameraOrigin extends Node3D

# Defines an origin for player camera. Camera will look at
# this position at the start of the game.

@export var player_id: int


func _ready():
	add_to_group("camera_origins")
	
#	NOTE: need to hide camera origin during gameplay. It
#	displays as a marker in editor, for convenience while
#	developing.
	hide()
