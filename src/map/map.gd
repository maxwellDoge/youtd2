class_name Map extends Node3D

# Map contains GridMaps which are drawn in the world and
# extra non-visual map data which is used for gameplay
# purposes.
# 
# MainGridMap is for tiles which are aligned with the tile
# grid (1 tile = 1 world meter = 128 wc3 units). Contains
# floors, platforms and walls. The grid is rotated by 45
# degrees around the vertical axis because map tiles are
# diagonal relative to wc3 axes. MainGridMap also provides
# collision on the MAP collision layer which is used for
# mouse raycasts.
# 
# DecorationGridMap is for decorations which need to have
# more free positioning. Uses a smaller cell size.
# 
# There are two variants of the map: small and big. Small
# contains 2 lanes and is used for singleplayer. Big
# contains 8 lanes and is used for multiplayer. Swapping is
# done in GameScene._ready().
# 
# Heights: lvl1 floor top is at world y = 0, lvl2 floor
# (where towers are built) top is at world y = 1.


# Camera limits in wc3 coordinates
@export var _camera_limits_wc3: Rect2
# Main grid cells which are on the ground level (lvl1). Used
# to check whether a position is on the ground.
@export var _ground_cells: Array[Vector2i] = []

var _ground_cell_map: Dictionary = {}


#########################
###     Built-in      ###
#########################

func _ready():
	for cell in _ground_cells:
		_ground_cell_map[cell] = true

	EventBus.player_started_build_process.connect(_on_player_started_build_process)
	EventBus.player_stopped_build_process.connect(_on_player_stopped_build_process)


#########################
###       Public      ###
#########################

func get_camera_limits() -> Rect2:
	return _camera_limits_wc3


func get_buildable_cells(player: Player) -> Array[Vector2i]:
	var buildable_area: BuildableArea = _get_buildable_area(player)
	var buildable_cells: Array[Vector2i] = buildable_area.get_used_cells()

	return buildable_cells


func pos_is_on_ground(pos_wc3_2d: Vector2) -> bool:
	var cell: Vector2i = Map.wc3_2d_to_main_cell(pos_wc3_2d)
	var tile_exists: bool = _ground_cell_map.has(cell)

	return tile_exists


# Converts wc3 position to a cell index of main grid
static func wc3_2d_to_main_cell(pos_wc3_2d: Vector2) -> Vector2i:
	var pos_rotated: Vector2 = pos_wc3_2d.rotated(deg_to_rad(-45)) / Constants.TILE_SIZE_WC3
	var cell: Vector2i = Vector2i(pos_rotated.round())

	return cell


# NOTE: if "allow_shared_build_space" option is enabled,
# then need to make all local team's players buildable areas
# visible.
func _set_buildable_area_visible(value: bool):
	var local_player: Player = PlayerManager.get_local_player()
	var local_team: Team = local_player.get_team()
	var allow_shared_build_space: bool = local_team.get_allow_shared_build_space()

	var player_list: Array[Player] = []
	if allow_shared_build_space:
		player_list = local_team.get_players()
	else:
		player_list.append(local_player)

	for the_player in player_list:
		var buildable_area: BuildableArea = _get_buildable_area(the_player)
		buildable_area.visible = value


#########################
###      Private      ###
#########################

func _get_buildable_area(player: Player) -> BuildableArea:
	var buildable_area_list: Array = get_tree().get_nodes_in_group("buildable_areas")

	for buildable_area in buildable_area_list:
		var player_match: bool = buildable_area.player_id == player.get_id()

		if player_match:
			return buildable_area

	return null


#########################
###     Callbacks     ###
#########################

func _on_player_started_build_process():
	_set_buildable_area_visible(true)


func _on_player_stopped_build_process():
	_set_buildable_area_visible(false)
