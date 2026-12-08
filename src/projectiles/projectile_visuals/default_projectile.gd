extends Node3D


# Spins the placeholder projectile mesh.

func _process(delta: float):
	rotate_y(delta * 8.0)
