extends Node


# Conversion between wc3 coordinates (used by game logic)
# and 3D world coordinates (used by visuals). wc3 z is
# height, world y is height. 1 world meter = 1 tile.

const RAY_LENGTH: float = 1000.0


func wc3_to_world(pos_wc3: Vector3) -> Vector3:
	var pos_world: Vector3 = Vector3(pos_wc3.x, pos_wc3.z, pos_wc3.y) / Constants.WORLD_UNIT

	return pos_world


func wc3_2d_to_world(pos_wc3_2d: Vector2, z: float = 0.0) -> Vector3:
	var pos_world: Vector3 = wc3_to_world(Vector3(pos_wc3_2d.x, pos_wc3_2d.y, z))

	return pos_world


func world_to_wc3(pos_world: Vector3) -> Vector3:
	var pos_wc3: Vector3 = Vector3(pos_world.x, pos_world.z, pos_world.y) * Constants.WORLD_UNIT

	return pos_wc3


func world_to_wc3_2d(pos_world: Vector3) -> Vector2:
	var pos_wc3: Vector3 = world_to_wc3(pos_world)
	var pos_wc3_2d: Vector2 = Vector2(pos_wc3.x, pos_wc3.y)

	return pos_wc3_2d


func wc3_distance_to_world(distance_wc3: float) -> float:
	return distance_wc3 / Constants.WORLD_UNIT


func vector3_to_vector2(vec3: Vector3) -> Vector2:
	return Vector2(vec3.x, vec3.y)


func in_range(start: Vector2, end: Vector2, radius: float) -> bool:
	var distance_squared: float = start.distance_squared_to(end)
	var radius_squared: float = radius * radius
	var result: bool = distance_squared <= radius_squared

	return result


func get_camera() -> Camera3D:
	var viewport: Viewport = get_viewport()
	if viewport == null:
		return null

	var camera: Camera3D = viewport.get_camera_3d()

	return camera


# Projects world position onto the screen (viewport coords).
func world_to_screen(pos_world: Vector3) -> Vector2:
	var camera: Camera3D = get_camera()
	if camera == null:
		return Vector2.ZERO

	var pos_screen: Vector2 = camera.unproject_position(pos_world)

	return pos_screen


func wc3_to_screen(pos_wc3: Vector3) -> Vector2:
	var pos_world: Vector3 = wc3_to_world(pos_wc3)
	var pos_screen: Vector2 = world_to_screen(pos_world)

	return pos_screen


func get_mouse_screen_pos() -> Vector2:
	return get_viewport().get_mouse_position()


# Intersects mouse ray with a horizontal plane at given
# world height.
func get_mouse_world_pos_on_plane(plane_height_world: float) -> Vector3:
	var camera: Camera3D = get_camera()
	if camera == null:
		return Vector3.ZERO

	var mouse_pos: Vector2 = get_mouse_screen_pos()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)
	var plane: Plane = Plane(Vector3.UP, plane_height_world)
	var intersection: Variant = plane.intersects_ray(ray_origin, ray_dir)

	if intersection == null:
		return Vector3(ray_origin.x, plane_height_world, ray_origin.z)

	return intersection


# Returns wc3 position of the map surface under the mouse.
# Uses map collision and falls back to ground plane.
func get_mouse_pos_wc3() -> Vector3:
	var camera: Camera3D = get_camera()
	if camera == null:
		return Vector3.ZERO

	var mouse_pos: Vector2 = get_mouse_screen_pos()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_pos)
	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * RAY_LENGTH, Constants.COLLISION_LAYER_MAP)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var result: Dictionary = space_state.intersect_ray(query)

	var pos_world: Vector3
	if !result.is_empty():
		pos_world = result["position"]
	else:
		pos_world = get_mouse_world_pos_on_plane(0.0)

	var pos_wc3: Vector3 = world_to_wc3(pos_world)

	return pos_wc3


func get_mouse_pos_wc3_2d() -> Vector2:
	var pos_wc3: Vector3 = get_mouse_pos_wc3()
	var pos_wc3_2d: Vector2 = Vector2(pos_wc3.x, pos_wc3.y)

	return pos_wc3_2d


# Returns wc3 2d position of the mouse on the build floor
# (second floor, where towers are built).
func get_mouse_build_pos_wc3_2d() -> Vector2:
	var plane_height: float = wc3_distance_to_world(Constants.BUILD_FLOOR_HEIGHT_WC3)
	var pos_world: Vector3 = get_mouse_world_pos_on_plane(plane_height)
	var pos_wc3_2d: Vector2 = world_to_wc3_2d(pos_world)

	return pos_wc3_2d


# Converts wc3 2d position (on build floor) to position in
# the buildable "quarter-tile" grid. Rotated by -45 degrees
# because buildable grid is diagonal relative to wc3 axes.
# NOTE: the extra offset of 2 quarter tiles on y axis keeps
# grid indices identical to the original isometric tilemap
# indices.
func wc3_2d_to_buildable_grid(pos_wc3_2d: Vector2) -> Vector2:
	var pos_pixels: Vector2 = pos_wc3_2d * Constants.WC3_DISTANCE_TO_PIXELS - Vector2(0, Constants.TILE_SIZE.y * 2)
	var pos_rotated: Vector2 = pos_pixels.rotated(deg_to_rad(-45))
	var pos_grid: Vector2 = pos_rotated / Constants.TILE_SIZE_PIXELS_HALF

	return pos_grid


func buildable_grid_to_wc3_2d(pos_grid: Vector2) -> Vector2:
	var pos_rotated: Vector2 = pos_grid * Constants.TILE_SIZE_PIXELS_HALF
	var pos_pixels: Vector2 = pos_rotated.rotated(deg_to_rad(45)) + Vector2(0, Constants.TILE_SIZE.y * 2)
	var pos_wc3_2d: Vector2 = pos_pixels / Constants.WC3_DISTANCE_TO_PIXELS

	return pos_wc3_2d


# Snaps wc3 position to nearest buildable position (an
# intersection of 4 quarter tiles).
func snap_wc3_to_buildable_pos(pos_wc3_2d: Vector2) -> Vector2:
	var pos_grid: Vector2 = wc3_2d_to_buildable_grid(pos_wc3_2d)
	var pos_grid_snapped: Vector2 = pos_grid.round()
	var pos_snapped: Vector2 = buildable_grid_to_wc3_2d(pos_grid_snapped)

	return pos_snapped


# Returns center of a quarter tile in wc3 coordinates.
func buildable_cell_to_wc3_2d(cell: Vector2i) -> Vector2:
	var pos_grid: Vector2 = Vector2(cell) + Vector2(0.5, -0.5)
	var pos_wc3_2d: Vector2 = buildable_grid_to_wc3_2d(pos_grid)

	return pos_wc3_2d
