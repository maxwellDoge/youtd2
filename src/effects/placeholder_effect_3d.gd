class_name PlaceholderEffect3D
extends Node3D


# Stand-in for missing 3D effect scenes. Mimics AnimatedSprite2D API
# used by the Effect singleton.


signal animation_finished
signal animation_looped


const DEFAULT_DURATION: float = 0.6
const LOOP_EMIT_INTERVAL: float = 1.0


var speed_scale: float = 1.0
var offset: Vector3 = Vector3.ZERO
@export var autoplay: bool = false

var modulate: Color = Color.WHITE:
	set(value):
		modulate = value
		Tint3D.apply(self, value)


var _mesh: MeshInstance3D
var _playing: bool = false
var _elapsed: float = 0.0
var _loop_emit_elapsed: float = 0.0
var _is_looping: bool = false
var _is_expanding: bool = false
var _mesh_base_scale: Vector3 = Vector3.ONE
var _ready_done: bool = false


func _ready():
	_mesh = _find_mesh_child()

	if _mesh == null:
		_mesh = _create_mesh_from_name_heuristic()
		add_child(_mesh)

	_mesh.position += offset
	_classify_behavior_from_name()
	_mesh_base_scale = _mesh.scale
	_ready_done = true

	if autoplay:
		play()


func play():
	_playing = true
	_elapsed = 0.0
	_loop_emit_elapsed = 0.0

	if _mesh != null:
		_mesh.scale = _mesh_base_scale
		if _ready_done:
			Tint3D.apply(self, modulate)


func _process(delta: float):
	if !_playing:
		return

	var scaled_delta: float = delta * speed_scale
	_elapsed += scaled_delta

	if _is_looping:
		rotate_y(scaled_delta * 3.0)

		_loop_emit_elapsed += scaled_delta
		if _loop_emit_elapsed >= LOOP_EMIT_INTERVAL:
			_loop_emit_elapsed = 0.0
			animation_looped.emit()

		return

	if _is_expanding && _mesh != null:
		var progress: float = clampf(_elapsed / DEFAULT_DURATION, 0.0, 1.0)
		_mesh.scale = _mesh_base_scale * (1.0 + progress * 2.5)
		modulate = Color(1.0, 1.0, 1.0, 1.0 - progress)

	if _elapsed >= DEFAULT_DURATION:
		_playing = false
		animation_finished.emit()


func _find_mesh_child() -> MeshInstance3D:
	for child in get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D

	return null


func _classify_behavior_from_name():
	var node_name_lower: String = name.to_lower()

	_is_looping = (
		"aura" in node_name_lower
		|| "cycle" in node_name_lower
		|| "buff" in node_name_lower
		|| "loop" in node_name_lower
	)

	_is_expanding = (
		"explode" in node_name_lower
		|| "nova" in node_name_lower
		|| "clap" in node_name_lower
	)


func _create_mesh_from_name_heuristic() -> MeshInstance3D:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	var node_name_lower: String = name.to_lower()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.9, 0.95, 1.0, 0.85)

	if "missile" in node_name_lower || "bolt" in node_name_lower:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.15
		sphere.height = 0.3
		mesh_instance.mesh = sphere
	elif "explode" in node_name_lower || "nova" in node_name_lower || "clap" in node_name_lower:
		var sphere: SphereMesh = SphereMesh.new()
		sphere.radius = 0.2
		sphere.height = 0.4
		mesh_instance.mesh = sphere
		_is_expanding = true
	elif "aura" in node_name_lower || "cycle" in node_name_lower || "buff" in node_name_lower:
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.25
		torus.outer_radius = 0.45
		mesh_instance.mesh = torus
		_is_looping = true
	else:
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.35, 0.35, 0.35)
		mesh_instance.mesh = box

	mesh_instance.material_override = material

	return mesh_instance