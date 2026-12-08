# Stage 2 of 2D -> 3D conversion for map related scenes.
# Reads JSON produced by extract_2d_data.gd and writes:
# - res://src/map/map_mesh_library.tres
# - res://src/map/map_small.tscn, res://src/map/map_big.tscn
# - "World" section of res://src/game_scene/game_scene.tscn
#
# Usage (from project root): python tools/3d_conversion/build_map_scenes.py

import json
import math
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
DATA_DIR = os.path.join(ROOT, "tools", "3d_conversion", "data")
WORLD_UNIT = 128.0

COS45 = math.cos(math.radians(45))
SIN45 = math.sin(math.radians(45))

# Mesh library items
ITEM_FLOOR = 0
ITEM_PLATFORM = 1
ITEM_PLANKS = 2
ITEM_WALL_PROP_LVL1 = 3
ITEM_PROP_LVL2 = 4
ITEM_DECO_TREE = 5
ITEM_DECO_BUSH = 6
ITEM_DECO_PROP = 7

DECO_CELL_SIZE = 0.25


def fmt(value):
	if isinstance(value, float):
		if abs(value) < 1e-9:
			return "0"
		text = ("%.6f" % value).rstrip("0").rstrip(".")
		if text == "-0":
			text = "0"
		return text
	return str(value)


def transform_text(origin=(0.0, 0.0, 0.0), rot_y_deg=0.0, scale=(1.0, 1.0, 1.0)):
	phi = math.radians(rot_y_deg)
	c = math.cos(phi)
	s = math.sin(phi)
	sx, sy, sz = scale
	# NOTE: Transform3D text format lists basis rows
	rows = [
		[c * sx, 0.0, s * sz],
		[0.0, sy, 0.0],
		[-s * sx, 0.0, c * sz],
	]
	values = [rows[0][0], rows[0][1], rows[0][2], rows[1][0], rows[1][1], rows[1][2], rows[2][0], rows[2][1], rows[2][2], origin[0], origin[1], origin[2]]

	return "Transform3D(%s)" % ", ".join(fmt(float(v)) for v in values)


# Basis = RotY(yaw) * RotX(pitch)
def rotation_xy_transform_text(pitch_deg, yaw_deg, origin):
	p = math.radians(pitch_deg)
	y = math.radians(yaw_deg)
	rot_x = [[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]]
	rot_y = [[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]]
	rows = [[sum(rot_y[i][k] * rot_x[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
	values = [rows[0][0], rows[0][1], rows[0][2], rows[1][0], rows[1][1], rows[1][2], rows[2][0], rows[2][1], rows[2][2], origin[0], origin[1], origin[2]]

	return "Transform3D(%s)" % ", ".join(fmt(float(v)) for v in values)


def wc3_to_world(x, y, z=0.0):
	return (x / WORLD_UNIT, z / WORLD_UNIT, y / WORLD_UNIT)


def wc3_to_rotated_index(x, y, cell_size_wc3):
	# Rotate by -45 degrees, same as Map.wc3_2d_to_main_cell()
	rx = x * COS45 + y * SIN45
	ry = -x * SIN45 + y * COS45
	return (int(round(rx / cell_size_wc3)), int(round(ry / cell_size_wc3)))


def to_int32(value):
	value &= 0xFFFFFFFF
	if value >= 0x80000000:
		value -= 0x100000000
	return value


def encode_gridmap_cells(cell_dict):
	# NOTE: matches GridMap::_get_data() encoding. IndexKey
	# is 3 x int16 (x, y, z) packed into uint64, cell value
	# is item in low 16 bits and orientation in next 5 bits.
	values = []
	for (x, y, z), item in sorted(cell_dict.items()):
		low = (x & 0xFFFF) | ((y & 0xFFFF) << 16)
		high = z & 0xFFFF
		values.append(to_int32(low))
		values.append(to_int32(high))
		values.append(to_int32(item))

	return "PackedInt32Array(%s)" % ", ".join(str(v) for v in values)


def write_file(path, text):
	with open(path, "w", encoding="utf-8", newline="\n") as f:
		f.write(text)
	print("wrote", os.path.relpath(path, ROOT))


#########################
###   Mesh library    ###
#########################

MESH_LIBRARY_ITEMS = [
	# id, name, size, color, mesh_y, has_collision
	(ITEM_FLOOR, "floor", (1.0, 0.2, 1.0), (0.36, 0.33, 0.28), -0.1, True),
	(ITEM_PLATFORM, "platform", (1.0, 1.2, 1.0), (0.48, 0.5, 0.45), 0.4, True),
	(ITEM_PLANKS, "planks", (1.0, 1.2, 1.0), (0.55, 0.38, 0.2), 0.4, True),
	# NOTE: lvl1 props are placed one level up in grid
	# (level 1) so they don't replace floor cells, therefore
	# mesh is shifted down by one level.
	(ITEM_WALL_PROP_LVL1, "wall_prop_lvl1", (0.6, 0.6, 0.6), (0.3, 0.3, 0.33), -1.0 + 0.3, False),
	(ITEM_PROP_LVL2, "prop_lvl2", (0.5, 0.5, 0.5), (0.35, 0.35, 0.38), 0.25, False),
	(ITEM_DECO_TREE, "deco_tree", (0.35, 1.0, 0.35), (0.15, 0.45, 0.15), 0.5, False),
	(ITEM_DECO_BUSH, "deco_bush", (0.35, 0.3, 0.35), (0.2, 0.55, 0.2), 0.15, False),
	(ITEM_DECO_PROP, "deco_prop", (0.3, 0.3, 0.3), (0.5, 0.35, 0.2), 0.15, False),
]


def build_mesh_library():
	lines = []
	sub_lines = []
	res_lines = []

	for item_id, name, size, color, mesh_y, has_collision in MESH_LIBRARY_ITEMS:
		sub_lines.append('[sub_resource type="StandardMaterial3D" id="mat_%d"]' % item_id)
		sub_lines.append("albedo_color = Color(%s, %s, %s, 1)" % tuple(fmt(c) for c in color))
		sub_lines.append("")
		sub_lines.append('[sub_resource type="BoxMesh" id="mesh_%d"]' % item_id)
		sub_lines.append('material = SubResource("mat_%d")' % item_id)
		sub_lines.append("size = Vector3(%s, %s, %s)" % tuple(fmt(v) for v in size))
		sub_lines.append("")

		if has_collision:
			sub_lines.append('[sub_resource type="BoxShape3D" id="shape_%d"]' % item_id)
			sub_lines.append("size = Vector3(%s, %s, %s)" % tuple(fmt(v) for v in size))
			sub_lines.append("")

		mesh_transform = transform_text((0.0, mesh_y, 0.0))
		res_lines.append('item/%d/name = "%s"' % (item_id, name))
		res_lines.append('item/%d/mesh = SubResource("mesh_%d")' % (item_id, item_id))
		res_lines.append("item/%d/mesh_transform = %s" % (item_id, mesh_transform))
		res_lines.append("item/%d/mesh_cast_shadow = 1" % item_id)
		if has_collision:
			res_lines.append('item/%d/shapes = [SubResource("shape_%d"), %s]' % (item_id, item_id, mesh_transform))
		else:
			res_lines.append("item/%d/shapes = []" % item_id)
		res_lines.append("item/%d/navigation_mesh_transform = %s" % (item_id, transform_text()))
		res_lines.append("item/%d/navigation_layers = 1" % item_id)

	sub_count = sum(1 for l in sub_lines if l.startswith("[sub_resource"))
	lines.append('[gd_resource type="MeshLibrary" load_steps=%d format=3]' % (sub_count + 1))
	lines.append("")
	lines.extend(sub_lines)
	lines.append("[resource]")
	lines.extend(res_lines)
	lines.append("")

	write_file(os.path.join(ROOT, "src", "map", "map_mesh_library.tres"), "\n".join(lines))


#########################
###        Map        ###
#########################

def classify_decoration(texture):
	if texture.startswith("trees"):
		return "tree"
	if texture.startswith("bushes"):
		return "bush"
	return "prop"


def build_map(map_name, root_name, uid):
	data = json.load(open(os.path.join(DATA_DIR, "%s.json" % map_name), encoding="utf-8"))

	platform_cells = {}
	floor_cells = set()
	lvl1_props = set()
	lvl2_props = set()

	for cell in data["main"]:
		layer = cell["layer"]
		texture = cell.get("texture", "")
		x, y = cell["wc3"]
		index = wc3_to_rotated_index(x, y, WORLD_UNIT)

		if layer == "lvl2-flat":
			platform_cells[index] = ITEM_PLANKS if texture == "planks" else ITEM_PLATFORM
		elif layer == "lvl1-flat":
			floor_cells.add(index)
		elif layer == "lvl1-tall":
			lvl1_props.add(index)
		elif layer == "lvl2-tall":
			lvl2_props.add(index)

	main_cells = {}
	for index in floor_cells:
		main_cells[(index[0], 0, index[1])] = ITEM_FLOOR
	for index, item in platform_cells.items():
		main_cells[(index[0], 0, index[1])] = item
	for index in lvl1_props:
		if index in platform_cells:
			continue
		main_cells[(index[0], 1, index[1])] = ITEM_WALL_PROP_LVL1
	for index in lvl2_props:
		main_cells[(index[0], 1, index[1])] = ITEM_PROP_LVL2

	deco_cells = {}
	deco_cell_size_wc3 = DECO_CELL_SIZE * WORLD_UNIT
	levels_per_floor = int(round(1.0 / DECO_CELL_SIZE))
	for cell in data["decorations"]:
		layer = cell["layer"]
		if not layer.endswith("tall"):
			continue
		texture = cell.get("texture", "")
		kind = classify_decoration(texture)
		item = {"tree": ITEM_DECO_TREE, "bush": ITEM_DECO_BUSH, "prop": ITEM_DECO_PROP}[kind]
		x, y = cell["wc3"]
		index = wc3_to_rotated_index(x, y, deco_cell_size_wc3)
		level = levels_per_floor if layer.startswith("lvl2") else 0
		deco_cells[(index[0], level, index[1])] = item

	ground_cells = sorted(set(wc3_to_rotated_index(p[0], p[1], WORLD_UNIT) for p in data["ground_cells_wc3"]))

	limits = data["camera_limits_wc3"]
	min_x = min(p[0] for p in limits)
	max_x = max(p[0] for p in limits)
	min_y = min(p[1] for p in limits)
	max_y = max(p[1] for p in limits)

	def vector2i_array(cells):
		return "Array[Vector2i]([%s])" % ", ".join("Vector2i(%d, %d)" % (c[0], c[1]) for c in cells)

	grid_rotation = -45.0

	lines = []
	lines.append('[gd_scene load_steps=4 format=3 uid="%s"]' % uid)
	lines.append("")
	lines.append('[ext_resource type="Script" path="res://src/map/map.gd" id="1_map"]')
	lines.append('[ext_resource type="MeshLibrary" path="res://src/map/map_mesh_library.tres" id="2_lib"]')
	lines.append('[ext_resource type="Script" path="res://src/map/buildable_area.gd" id="3_area"]')
	lines.append("")
	lines.append('[node name="%s" type="Node3D"]' % root_name)
	lines.append('script = ExtResource("1_map")')
	lines.append("_camera_limits_wc3 = Rect2(%s, %s, %s, %s)" % (fmt(min_x), fmt(min_y), fmt(max_x - min_x), fmt(max_y - min_y)))
	lines.append("_ground_cells = %s" % vector2i_array(ground_cells))
	lines.append("")
	lines.append('[node name="MainGridMap" type="GridMap" parent="."]')
	lines.append("transform = %s" % transform_text(rot_y_deg=grid_rotation))
	lines.append('mesh_library = ExtResource("2_lib")')
	lines.append("cell_size = Vector3(1, 1, 1)")
	lines.append("cell_center_x = false")
	lines.append("cell_center_y = false")
	lines.append("cell_center_z = false")
	lines.append("collision_layer = 1")
	lines.append("collision_mask = 0")
	lines.append("data = {")
	lines.append('"cells": %s' % encode_gridmap_cells(main_cells))
	lines.append("}")
	lines.append("")
	lines.append('[node name="DecorationGridMap" type="GridMap" parent="."]')
	lines.append("transform = %s" % transform_text(rot_y_deg=grid_rotation))
	lines.append('mesh_library = ExtResource("2_lib")')
	lines.append("cell_size = Vector3(%s, %s, %s)" % (fmt(DECO_CELL_SIZE), fmt(DECO_CELL_SIZE), fmt(DECO_CELL_SIZE)))
	lines.append("cell_center_x = false")
	lines.append("cell_center_y = false")
	lines.append("cell_center_z = false")
	lines.append("collision_layer = 0")
	lines.append("collision_mask = 0")
	lines.append("data = {")
	lines.append('"cells": %s' % encode_gridmap_cells(deco_cells))
	lines.append("}")
	lines.append("")
	lines.append('[node name="BuildableAreaParent" type="Node3D" parent="."]')
	lines.append("")

	for area in data["buildable_areas"]:
		lines.append('[node name="%s" type="Node3D" parent="BuildableAreaParent"]' % area["name"])
		lines.append("visible = false")
		lines.append('script = ExtResource("3_area")')
		lines.append("player_id = %d" % area["player_id"])
		lines.append("cells = %s" % vector2i_array([tuple(c) for c in area["cells"]]))
		lines.append("")

	write_file(os.path.join(ROOT, "src", "map", "%s.tscn" % map_name), "\n".join(lines))
	print("  main cells:", len(main_cells), "deco cells:", len(deco_cells), "ground cells:", len(ground_cells))


#########################
###    Game scene     ###
#########################

def build_game_scene():
	path = os.path.join(ROOT, "src", "game_scene", "game_scene.tscn")
	text = open(path, encoding="utf-8").read()
	data = json.load(open(os.path.join(DATA_DIR, "game_scene.json"), encoding="utf-8"))

	if '[node name="World" type="Node3D"' in text:
		print("game_scene.tscn already converted, skipping")
		return

	# Remove Curve2D sub resources
	text = re.sub(r'\[sub_resource type="Curve2D" id="[^"]+"\]\n(?:(?!\n\[).)*?\n\n', "", text, flags=re.S)

	curve_lines = []
	path_ids = {}
	for path_data in data["paths"]:
		curve_id = "Curve3D_%s" % path_data["name"].lower()
		path_ids[path_data["name"]] = curve_id
		points = []
		for p in path_data["points_wc3"]:
			wx, wy, wz = wc3_to_world(p[0], p[1], 0.0)
			points.extend([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, wx, wy, wz])
		curve_lines.append('[sub_resource type="Curve3D" id="%s"]' % curve_id)
		curve_lines.append("_data = {")
		curve_lines.append('"points": PackedVector3Array(%s),' % ", ".join(fmt(float(v)) for v in points))
		curve_lines.append('"tilts": PackedFloat32Array(%s)' % ", ".join("0" for _ in path_data["points_wc3"]))
		curve_lines.append("}")
		curve_lines.append("point_count = %d" % len(path_data["points_wc3"]))
		curve_lines.append("")

	env_lines = [
		'[sub_resource type="Environment" id="Environment_world"]',
		"background_mode = 1",
		"background_color = Color(0.08, 0.09, 0.1, 1)",
		"ambient_light_source = 2",
		"ambient_light_color = Color(0.75, 0.78, 0.85, 1)",
		"ambient_light_energy = 0.6",
		"tonemap_mode = 2",
		"",
	]

	insert_at = text.index('[sub_resource type="ShaderMaterial"')
	text = text[:insert_at] + "\n".join(curve_lines + env_lines) + "\n" + text[insert_at:]

	world_start = text.index('[node name="World" type="Node2D"')
	world_end = text.index('[node name="UI" type="CanvasLayer"')

	world = []
	world.append('[node name="World" type="Node3D" parent="."]')
	world.append("process_mode = 1")
	world.append("")
	world.append('[node name="WorldEnvironment" type="WorldEnvironment" parent="World"]')
	world.append('environment = SubResource("Environment_world")')
	world.append("")
	world.append('[node name="Sun" type="DirectionalLight3D" parent="World"]')
	world.append("transform = %s" % rotation_xy_transform_text(-55.0, 30.0, (0.0, 20.0, 0.0)))
	world.append("light_energy = 1.1")
	world.append("shadow_enabled = true")
	world.append("directional_shadow_max_distance = 60.0")
	world.append("")
	world.append('[node name="MapSmall" parent="World" instance=ExtResource("17_td8cv")]')
	world.append("")
	world.append('[node name="PathContainer" type="Node3D" parent="World"]')
	world.append("")

	for path_data in data["paths"]:
		world.append('[node name="%s" type="Path3D" parent="World/PathContainer"]' % path_data["name"])
		world.append('curve = SubResource("%s")' % path_ids[path_data["name"]])
		world.append('script = ExtResource("18_m2fcq")')
		if path_data["is_air"]:
			world.append("is_air = true")
		if path_data["player_id"] != 0:
			world.append("player_id = %d" % path_data["player_id"])
		world.append("")

	world.append('[node name="CameraOriginContainer" type="Node3D" parent="World"]')
	world.append("")
	for origin in data["camera_origins"]:
		pos = wc3_to_world(origin["wc3"][0], origin["wc3"][1], 0.0)
		world.append('[node name="%s" parent="World/CameraOriginContainer" instance=ExtResource("19_icnp7")]' % origin["name"])
		world.append("transform = %s" % transform_text(pos))
		if origin["player_id"] != 0:
			world.append("player_id = %d" % origin["player_id"])
		world.append("")

	portal = data["portal_effect"]
	portal_pos = wc3_to_world(portal["wc3"][0], portal["wc3"][1], 0.0)
	portal_color = portal["color"]
	r = int(portal_color[0:2], 16) / 255.0
	g = int(portal_color[2:4], 16) / 255.0
	b = int(portal_color[4:6], 16) / 255.0
	a = int(portal_color[6:8], 16) / 255.0

	world.append('[node name="ObjectContainer" type="Node3D" parent="World"]')
	world.append("")
	world.append('[node name="EffectsContainer" type="Node3D" parent="World"]')
	world.append('script = ExtResource("20_rnpn6")')
	world.append("")
	world.append('[node name="VampiricAura" parent="World/EffectsContainer" instance=ExtResource("21_5ytv3")]')
	world.append("transform = %s" % transform_text(portal_pos, scale=(6.0, 6.0, 3.0)))
	world.append("modulate = Color(%s, %s, %s, %s)" % (fmt(r), fmt(g), fmt(b), fmt(a)))
	world.append("autoplay = true")
	world.append("")
	world.append('[node name="FloatingTextContainer" type="Node3D" parent="World"]')
	world.append("")
	world.append('[node name="Camera3D" type="Camera3D" parent="World"]')
	world.append("transform = Transform3D(1, 0, 0, 0, 0.573576, 0.819152, 0, -0.819152, 0.573576, 0, 20, 14)")
	world.append("current = true")
	world.append("fov = 40.0")
	world.append("near = 0.5")
	world.append("far = 400.0")
	world.append("")
	world.append('[node name="TowerPreview" parent="World" node_paths=PackedStringArray("_build_space") instance=ExtResource("22_53ta1")]')
	world.append("visible = false")
	world.append('_build_space = NodePath("../../Gameplay/BuildSpace")')
	world.append("")
	world.append('[node name="RangeChecker" parent="World" node_paths=PackedStringArray("_build_space") instance=ExtResource("22_53ta1")]')
	world.append("visible = false")
	world.append('_build_space = NodePath("../../Gameplay/BuildSpace")')
	world.append("")
	world.append("")

	text = text[:world_start] + "\n".join(world) + text[world_end:]
	text = text.replace('_camera = NodePath("World/Camera2D")', '_camera = NodePath("World/Camera3D")')
	text = text.replace('_camera = NodePath("../../World/Camera2D")', '_camera = NodePath("../../World/Camera3D")')

	ext_count = len(re.findall(r"^\[ext_resource", text, flags=re.M))
	sub_count = len(re.findall(r"^\[sub_resource", text, flags=re.M))
	text = re.sub(r"^\[gd_scene load_steps=\d+", "[gd_scene load_steps=%d" % (ext_count + sub_count + 1), text, count=1, flags=re.M)

	write_file(path, text)


def main():
	build_mesh_library()
	build_map("map_small", "MapSmall", "uid://bjvafnsglmpin")
	build_map("map_big", "MapBig", "uid://chgit105npt34")
	build_game_scene()


if __name__ == "__main__":
	main()
