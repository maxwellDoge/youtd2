extends SceneTree

# Stage 1 of the 2D -> 3D conversion. Must be run while the
# project still contains the original 2D scenes. Extracts
# map tiles, creep paths, camera origins and sizes of
# sprites/effects into JSON files which are consumed by
# build_3d_scenes.gd.
#
# Usage:
# godot --headless --path . --script res://tools/3d_conversion/extract_2d_data.gd

const OUT_DIR: String = "res://tools/3d_conversion/data"
const LVL2_CANVAS_OFFSET: float = 128.0


func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	_extract_map("res://src/map/map_small.tscn", "map_small")
	_extract_map("res://src/map/map_big.tscn", "map_big")
	_extract_game_scene()
	_extract_effects()
	_extract_creeps()
	_extract_tower_sprites()

	print("extract_2d_data: done")
	quit()


func _canvas_to_wc3(pos_canvas: Vector2) -> Array:
	var top_down: Vector2 = pos_canvas * Vector2(1.0, 2.0)
	var wc3: Vector2 = top_down / Constants.WC3_DISTANCE_TO_PIXELS

	return [wc3.x, wc3.y]


func _save_json(file_name: String, data: Variant):
	var path: String = OUT_DIR + "/" + file_name
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	print("saved ", path)


func _extract_map(scene_path: String, out_name: String):
	var scene: PackedScene = load(scene_path)
	var map: Node = scene.instantiate()
	var result: Dictionary = {}

	var main_tilemap: TileMap = map.get_node("MainTileMap")
	result["main"] = _extract_tilemap(main_tilemap)

	var deco_tilemap: TileMap = map.get_node("DecorationTileMap")
	result["decorations"] = _extract_tilemap(deco_tilemap)

	var buildable_list: Array = []
	var buildable_parent: Node2D = map.get_node("BuildableAreaParent")
	for child in buildable_parent.get_children():
		var area: TileMapLayer = child as TileMapLayer
		var cell_list: Array = []
		var check_list: Array = []
		for cell in area.get_used_cells():
			cell_list.append([cell.x, cell.y])
			var pos_canvas: Vector2 = buildable_parent.position + area.position + area.map_to_local(cell)
			pos_canvas.y += LVL2_CANVAS_OFFSET
			check_list.append(_canvas_to_wc3(pos_canvas))
		buildable_list.append({
			"name": area.name,
			"player_id": area.get("player_id"),
			"cells": cell_list,
			"cell_centers_wc3": check_list,
		})
	result["buildable_areas"] = buildable_list

	var ground_map: TileMap = map.get_node("GroundIndicatorMap")
	var ground_list: Array = []
	for cell in ground_map.get_used_cells(0):
		var pos_canvas: Vector2 = ground_map.position + ground_map.map_to_local(cell)
		ground_list.append(_canvas_to_wc3(pos_canvas))
	result["ground_cells_wc3"] = ground_list

	var camera_limits: Polygon2D = map.get_node("CameraLimits")
	result["camera_limits_wc3"] = _polygon_to_wc3(camera_limits)
	var border: Polygon2D = map.get_node("MapBorderPoly")
	result["border_wc3"] = _polygon_to_wc3(border)

	_save_json(out_name + ".json", result)
	map.free()


func _polygon_to_wc3(poly: Polygon2D) -> Array:
	var list: Array = []
	for point in poly.polygon:
		list.append(_canvas_to_wc3(poly.position + point))

	return list


func _extract_tilemap(tilemap: TileMap) -> Array:
	var cell_list: Array = []
	var tile_set: TileSet = tilemap.tile_set

	for layer in range(tilemap.get_layers_count()):
		var layer_name: String = tilemap.get_layer_name(layer)
		var is_lvl2: bool = layer_name.begins_with("lvl2")
		var is_tall: bool = layer_name.ends_with("tall")

		for cell in tilemap.get_used_cells(layer):
			var source_id: int = tilemap.get_cell_source_id(layer, cell)
			var atlas: Vector2i = tilemap.get_cell_atlas_coords(layer, cell)
			var pos_canvas: Vector2 = tilemap.position + tilemap.map_to_local(cell)
			if is_lvl2:
				pos_canvas.y += LVL2_CANVAS_OFFSET

			var region_size: Vector2i = Vector2i(64, 64)
			var texture_name: String = ""
			if tile_set.has_source(source_id):
				var source: TileSetSource = tile_set.get_source(source_id)
				if source is TileSetAtlasSource:
					var atlas_source: TileSetAtlasSource = source as TileSetAtlasSource
					region_size = atlas_source.texture_region_size
					if atlas_source.has_tile(atlas):
						region_size = atlas_source.get_tile_texture_region(atlas).size
					if atlas_source.texture != null:
						texture_name = atlas_source.texture.resource_path.get_file().get_basename()

			cell_list.append({
				"layer": layer_name,
				"lvl2": is_lvl2,
				"tall": is_tall,
				"source": source_id,
				"atlas": [atlas.x, atlas.y],
				"texture": texture_name,
				"size_px": [region_size.x, region_size.y],
				"wc3": _canvas_to_wc3(pos_canvas),
			})

	return cell_list


func _extract_game_scene():
	var scene: PackedScene = load("res://src/game_scene/game_scene.tscn")
	var game_scene: Node = scene.instantiate()
	var result: Dictionary = {}

	var path_list: Array = []
	var path_container: Node = game_scene.get_node("World/PathContainer")
	for child in path_container.get_children():
		var path: Path2D = child as Path2D
		var point_list: Array = []
		for i in range(path.curve.point_count):
			var point: Vector2 = path.position + path.curve.get_point_position(i)
			point_list.append(_canvas_to_wc3(point))
		path_list.append({
			"name": path.name,
			"is_air": path.get("is_air"),
			"player_id": path.get("player_id"),
			"points_wc3": point_list,
		})
	result["paths"] = path_list

	var origin_list: Array = []
	var origin_container: Node = game_scene.get_node("World/CameraOriginContainer")
	for child in origin_container.get_children():
		var origin: Node2D = child as Node2D
		origin_list.append({
			"name": origin.name,
			"player_id": origin.get("player_id"),
			"wc3": _canvas_to_wc3(origin.position),
		})
	result["camera_origins"] = origin_list

	var aura: Node2D = game_scene.get_node("World/EffectsContainer/VampiricAura")
	result["portal_effect"] = {
		"wc3": _canvas_to_wc3(aura.position),
		"scale": [aura.scale.x, aura.scale.y],
		"color": aura.modulate.to_html(),
	}

	_save_json("game_scene.json", result)
	game_scene.free()


func _extract_effects():
	var result: Dictionary = {}
	var path_list: Array = []

	for file_name in DirAccess.get_files_at("res://src/effects"):
		if file_name.ends_with(".tscn"):
			path_list.append("res://src/effects/" + file_name)
	for file_name in DirAccess.get_files_at("res://src/projectiles/projectile_visuals"):
		if file_name.ends_with(".tscn"):
			path_list.append("res://src/projectiles/projectile_visuals/" + file_name)
	path_list.append("res://src/sprites/lightning_animation.tscn")
	path_list.append("res://src/sprites/pulsing_dot.tscn")

	for path in path_list:
		var scene: PackedScene = load(path)
		var node: Node = scene.instantiate()
		result[path] = _describe_visual(node)
		node.free()

	_save_json("effects.json", result)


func _describe_visual(node: Node) -> Dictionary:
	var info: Dictionary = {
		"root_type": node.get_class(),
		"root_name": String(node.name),
		"has_script": node.get_script() != null,
	}

	if node is Node2D:
		info["scale"] = [node.scale.x, node.scale.y]
		info["modulate"] = node.modulate.to_html()

	var anim_sprite: AnimatedSprite2D = _find_first(node, "AnimatedSprite2D") as AnimatedSprite2D
	if anim_sprite != null && anim_sprite.sprite_frames != null:
		var frames: SpriteFrames = anim_sprite.sprite_frames
		var anim_name: StringName = anim_sprite.animation
		if !frames.has_animation(anim_name):
			anim_name = frames.get_animation_names()[0]
		var frame_count: int = frames.get_frame_count(anim_name)
		var speed: float = frames.get_animation_speed(anim_name)
		var frame_size: Vector2 = Vector2(64, 64)
		if frame_count > 0 && frames.get_frame_texture(anim_name, 0) != null:
			frame_size = frames.get_frame_texture(anim_name, 0).get_size()
		info["loop"] = frames.get_animation_loop(anim_name)
		info["frame_count"] = frame_count
		info["fps"] = speed
		info["frame_size"] = [frame_size.x, frame_size.y]
		info["sprite_scale"] = [anim_sprite.scale.x, anim_sprite.scale.y]
		info["sprite_modulate"] = anim_sprite.modulate.to_html()
		info["autoplay"] = anim_sprite.autoplay

	var sprite: Sprite2D = _find_first(node, "Sprite2D") as Sprite2D
	if sprite != null && sprite.texture != null:
		info["sprite_size"] = [sprite.texture.get_width() * sprite.scale.x, sprite.texture.get_height() * sprite.scale.y]

	var audio_list: Array = []
	for child in node.get_children():
		if child is AudioStreamPlayer2D || child is AudioStreamPlayer:
			var stream_path: String = ""
			if child.stream != null:
				stream_path = child.stream.resource_path
			audio_list.append({
				"stream": stream_path,
				"volume_db": child.volume_db,
				"pitch_scale": child.pitch_scale,
				"autoplay": child.autoplay,
			})
	info["audio"] = audio_list

	return info


func _find_first(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child in node.get_children():
		var found: Node = _find_first(child, type_name)
		if found != null:
			return found

	return null


func _extract_creeps():
	var result: Dictionary = {}
	var path_list: Array = [
		"res://src/creeps/instances/orc/orc_air_creep.tscn",
		"res://src/creeps/instances/orc/orc_boss_creep.tscn",
		"res://src/creeps/instances/orc/orc_champion_creep.tscn",
		"res://src/creeps/instances/orc/orc_mass_creep.tscn",
		"res://src/creeps/instances/orc/orc_normal_creep.tscn",
		"res://src/creeps/instances/challenge/challenge_boss_creep.tscn",
		"res://src/creeps/instances/challenge/challenge_mass_creep.tscn",
	]

	for path in path_list:
		var scene: PackedScene = load(path)
		var creep: Node = scene.instantiate()
		var sprite: AnimatedSprite2D = creep.get_node("Visual/SpriteParent/Sprite")
		var frames: SpriteFrames = sprite.sprite_frames
		var anim_name: String = "fly_E" if frames.has_animation("fly_E") else "slow_run_E"
		var frame_size: Vector2 = frames.get_frame_texture(anim_name, 0).get_size()
		result[path] = {
			"name": String(creep.name),
			"sprite_scale": [sprite.scale.x, sprite.scale.y],
			"sprite_position": [sprite.position.x, sprite.position.y],
			"frame_size": [frame_size.x, frame_size.y],
			"is_air": anim_name == "fly_E",
		}
		creep.free()

	_save_json("creeps.json", result)


func _extract_tower_sprites():
	var result: Dictionary = {}
	var dir: String = "res://src/towers/tower_sprites"

	for file_name in DirAccess.get_files_at(dir):
		if !file_name.ends_with(".tscn"):
			continue
		var path: String = dir + "/" + file_name
		var scene: PackedScene = load(path)
		var node: Node = scene.instantiate()
		var size: Vector2 = Vector2(100, 100)
		if node is Sprite2D && node.texture != null:
			size = node.texture.get_size() * node.scale
		result[path] = {
			"size": [size.x, size.y],
		}
		node.free()

	_save_json("tower_sprites.json", result)
