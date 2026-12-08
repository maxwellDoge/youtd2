# Generate simple 3D placeholder scenes while keeping original paths.
# Usage (from project root): python tools/3d_conversion/generate_placeholders.py

import csv
import math
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

ELEMENT_COLORS = {
	"ice": (0.55, 0.8, 1.0),
	"nature": (0.35, 0.8, 0.35),
	"fire": (1.0, 0.35, 0.15),
	"astral": (0.75, 0.45, 1.0),
	"darkness": (0.35, 0.2, 0.5),
	"iron": (0.7, 0.7, 0.75),
	"storm": (0.95, 0.9, 0.3),
	"none": (0.8, 0.8, 0.8),
}

CREEP_COLORS = {
	"orc_normal": (0.35, 0.65, 0.3),
	"orc_mass": (0.45, 0.7, 0.35),
	"orc_champion": (0.25, 0.55, 0.25),
	"orc_boss": (0.2, 0.45, 0.15),
	"orc_air": (0.55, 0.75, 0.4),
	"challenge_mass": (0.7, 0.35, 0.35),
	"challenge_boss": (0.55, 0.15, 0.15),
}

CREEP_SCALES = {
	"orc_normal": 1.0,
	"orc_mass": 0.75,
	"orc_champion": 1.2,
	"orc_boss": 1.7,
	"orc_air": 0.85,
	"challenge_mass": 0.8,
	"challenge_boss": 1.8,
}


def fmt(value):
	if isinstance(value, float):
		if abs(value) < 1e-9:
			return "0"
		text = ("%.6f" % value).rstrip("0").rstrip(".")
		if text == "-0":
			text = "0"
		return text
	return str(value)


def color_text(rgb, a=1.0):
	r, g, b = rgb
	return "Color(%s, %s, %s, %s)" % (fmt(r), fmt(g), fmt(b), fmt(a))


def read_uid(path):
	if not os.path.exists(path):
		return None
	with open(path, "r", encoding="utf-8") as f:
		for line in f:
			m = re.search(r'uid="(uid://[^"]+)"', line)
			if m:
				return m.group(1)
	return None


def write_text(path, text):
	os.makedirs(os.path.dirname(path), exist_ok=True)
	with open(path, "w", encoding="utf-8", newline="\n") as f:
		f.write(text)


def load_tower_elements():
	path = os.path.join(ROOT, "data", "tower_properties.csv")
	sprite_to_meta = {}
	with open(path, "r", encoding="utf-8", newline="") as f:
		reader = csv.DictReader(f)
		for row in reader:
			sprite_path = row.get("sprite path", "").strip()
			if not sprite_path:
				continue
			element = row.get("element", "none").strip().lower()
			try:
				tier = int(row.get("tier", "1"))
			except ValueError:
				tier = 1
			# Keep first occurrence; family sprites share path pattern by tier
			if sprite_path not in sprite_to_meta:
				sprite_to_meta[sprite_path] = {"element": element, "tier": tier}
	return sprite_to_meta


def make_tower_scene(uid, radius, color):
	uid_line = ' uid="%s"' % uid if uid else ""
	return """[gd_scene load_steps=3 format=3%s]

[sub_resource type="SphereMesh" id="SphereMesh_main"]
radius = %s
height = %s

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_main"]
albedo_color = %s

[node name="TowerModel" type="MeshInstance3D"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)
mesh = SubResource("SphereMesh_main")
surface_material_override/0 = SubResource("StandardMaterial3D_main")
""" % (uid_line, fmt(radius), fmt(radius * 2.0), color_text(color), fmt(radius))


def make_projectile_scene(uid, name, radius, color, with_spin=False):
	uid_line = ' uid="%s"' % uid if uid else ""
	if with_spin:
		return """[gd_scene load_steps=4 format=3%s]

[ext_resource type="Script" path="res://src/projectiles/projectile_visuals/default_projectile.gd" id="1_script"]

[sub_resource type="SphereMesh" id="SphereMesh_main"]
radius = %s
height = %s

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_main"]
albedo_color = %s
emission_enabled = true
emission = %s
emission_energy_multiplier = 1.5

[node name="%s" type="Node3D"]
script = ExtResource("1_script")

[node name="Mesh" type="MeshInstance3D" parent="."]
mesh = SubResource("SphereMesh_main")
surface_material_override/0 = SubResource("StandardMaterial3D_main")
""" % (uid_line, fmt(radius), fmt(radius * 2.0), color_text(color), color_text(color), name)

	return """[gd_scene load_steps=3 format=3%s]

[sub_resource type="SphereMesh" id="SphereMesh_main"]
radius = %s
height = %s

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_main"]
albedo_color = %s
emission_enabled = true
emission = %s
emission_energy_multiplier = 1.2

[node name="%s" type="MeshInstance3D"]
mesh = SubResource("SphereMesh_main")
surface_material_override/0 = SubResource("StandardMaterial3D_main")
""" % (uid_line, fmt(radius), fmt(radius * 2.0), color_text(color), color_text(color), name)


def classify_effect(name):
	n = name.lower()
	if any(k in n for k in ("missile", "bolt", "glaive", "mortar", "arrow")):
		return "missile"
	if any(k in n for k in ("explode", "nova", "clap", "boom", "death", "frag", "stampede", "wisp")):
		return "explode"
	if any(k in n for k in ("aura", "cycle", "buff", "shield", "fog", "cloud", "roots", "shackle")):
		return "aura"
	return "generic"


def effect_color(name):
	n = name.lower()
	if any(k in n for k in ("frost", "ice", "freezing", "ziggurat")):
		return (0.55, 0.8, 1.0)
	if any(k in n for k in ("fire", "flame", "immolat", "incinerate", "ember")):
		return (1.0, 0.4, 0.15)
	if any(k in n for k in ("nature", "root", "grove", "flower", "holy_bolt_green")):
		return (0.35, 0.85, 0.35)
	if any(k in n for k in ("storm", "thunder", "lightning", "monsoon", "shock")):
		return (0.95, 0.9, 0.25)
	if any(k in n for k in ("dark", "death", "doom", "blood", "undead", "vampir", "zomb")):
		return (0.45, 0.2, 0.55)
	if any(k in n for k in ("iron", "warstomp", "impale")):
		return (0.7, 0.7, 0.75)
	if any(k in n for k in ("astral", "arcane", "mana", "spell", "teleport", "blink")):
		return (0.7, 0.45, 1.0)
	if "gold" in n:
		return (1.0, 0.85, 0.2)
	return (0.85, 0.85, 0.9)


def make_effect_scene(uid, root_name, path_name):
	uid_line = ' uid="%s"' % uid if uid else ""
	kind = classify_effect(path_name)
	color = effect_color(path_name)
	# Mesh is created by PlaceholderEffect3D if missing; still embed one so
	# scenes are visually meaningful even without running play().
	if kind == "missile":
		mesh_block = """[sub_resource type="SphereMesh" id="Mesh_main"]
radius = 0.12
height = 0.24
"""
		y = 0.12
	elif kind == "explode":
		mesh_block = """[sub_resource type="SphereMesh" id="Mesh_main"]
radius = 0.35
height = 0.7
"""
		y = 0.35
	elif kind == "aura":
		mesh_block = """[sub_resource type="TorusMesh" id="Mesh_main"]
inner_radius = 0.25
outer_radius = 0.4
rings = 24
ring_segments = 12
"""
		y = 0.05
	else:
		mesh_block = """[sub_resource type="BoxMesh" id="Mesh_main"]
size = Vector3(0.25, 0.25, 0.25)
"""
		y = 0.125

	return """[gd_scene load_steps=4 format=3%s]

[ext_resource type="Script" path="res://src/effects/placeholder_effect_3d.gd" id="1_script"]

%s
[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_main"]
transparency = 1
albedo_color = %s
emission_enabled = true
emission = %s
emission_energy_multiplier = 1.4

[node name="%s" type="Node3D"]
script = ExtResource("1_script")

[node name="Mesh" type="MeshInstance3D" parent="."]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)
mesh = SubResource("Mesh_main")
surface_material_override/0 = SubResource("StandardMaterial3D_main")
""" % (uid_line, mesh_block, color_text(color, 0.9), color_text(color), root_name, fmt(y))


def make_lightning_scene(uid):
	uid_line = ' uid="%s"' % uid if uid else ""
	return """[gd_scene load_steps=3 format=3%s]

[sub_resource type="CylinderMesh" id="CylinderMesh_main"]
top_radius = 0.04
bottom_radius = 0.04
height = 1.0
radial_segments = 8

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_main"]
shading_mode = 0
albedo_color = Color(0.7, 0.85, 1, 0.9)
emission_enabled = true
emission = Color(0.7, 0.85, 1, 1)
emission_energy_multiplier = 2.5

[node name="Lightning" type="MeshInstance3D"]
# Cylinder is Y-up; InterpolatedSprite stretches along local -Z after look_at,
# so rotate cylinder to align with local Z.
transform = Transform3D(1, 0, 0, 0, 0, -1, 0, 1, 0, 0, 0, 0)
mesh = SubResource("CylinderMesh_main")
surface_material_override/0 = SubResource("StandardMaterial3D_main")
""" % uid_line


def make_creep_base_scene(uid):
	uid_line = ' uid="%s"' % uid if uid else ""
	return """[gd_scene load_steps=6 format=3%s]

[ext_resource type="Script" path="res://src/creeps/creep.gd" id="1_pofyw"]
[ext_resource type="Script" path="res://src/creeps/creep_model_3d.gd" id="2_412am"]
[ext_resource type="Script" path="res://src/unit/bar_3d.gd" id="3_bsm61"]

[sub_resource type="CylinderShape3D" id="CylinderShape3D_select"]
height = 0.9
radius = 0.3

[sub_resource type="CapsuleMesh" id="CapsuleMesh_body"]
radius = 0.28
height = 0.9

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_body"]
albedo_color = Color(0.35, 0.65, 0.3, 1)

[node name="Creep" type="Node3D"]
script = ExtResource("1_pofyw")

[node name="Visual" type="Node3D" parent="."]

[node name="SpriteParent" type="Node3D" parent="Visual"]

[node name="Sprite" type="Node3D" parent="Visual/SpriteParent"]
script = ExtResource("2_412am")

[node name="Body" type="MeshInstance3D" parent="Visual/SpriteParent/Sprite"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.45, 0)
mesh = SubResource("CapsuleMesh_body")
surface_material_override/0 = SubResource("StandardMaterial3D_body")

[node name="HealthBar" type="Node3D" parent="Visual"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.05, 0)
script = ExtResource("3_bsm61")
bar_size = Vector2(0.6, 0.06)
use_gradient = true
color3 = Color(0.176471, 0.960784, 0, 1)
color2 = Color(1, 0.635294, 0.0745098, 1)
color1 = Color(0.698039, 0, 0, 1)

[node name="SelectionArea" type="Area3D" parent="Visual"]
collision_layer = 2
collision_mask = 0
input_ray_pickable = false
monitoring = false

[node name="CollisionShape3D" type="CollisionShape3D" parent="Visual/SelectionArea"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.45, 0)
shape = SubResource("CylinderShape3D_select")
""" % uid_line


def make_creep_instance_scene(uid, base_uid, key, is_air=False):
	uid_line = ' uid="%s"' % uid if uid else ""
	color = CREEP_COLORS[key]
	scale = CREEP_SCALES[key]
	radius = 0.28 * scale
	height = 0.9 * scale
	select_h = height
	select_r = radius + 0.02
	body_y = height * 0.5
	bar_y = height + 0.15
	root_name = "".join(part.title() for part in key.split("_")) + "Creep"
	# Air creeps get a slightly flatter capsule look via scale on body
	extra_scale = "Vector3(1.1, 0.7, 1.1)" if is_air else "Vector3(1, 1, 1)"
	return """[gd_scene load_steps=5 format=3%s]

[ext_resource type="PackedScene" uid="%s" path="res://src/creeps/instances/creep.tscn" id="1_base"]

[sub_resource type="CapsuleMesh" id="CapsuleMesh_body"]
radius = %s
height = %s

[sub_resource type="StandardMaterial3D" id="StandardMaterial3D_body"]
albedo_color = %s

[sub_resource type="CylinderShape3D" id="CylinderShape3D_select"]
height = %s
radius = %s

[node name="%s" instance=ExtResource("1_base")]

[node name="Body" parent="Visual/SpriteParent/Sprite" index="0"]
transform = Transform3D(%s, 0, 0, 0, %s, 0, 0, 0, %s, 0, %s, 0)
mesh = SubResource("CapsuleMesh_body")
surface_material_override/0 = SubResource("StandardMaterial3D_body")

[node name="HealthBar" parent="Visual" index="1"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)

[node name="CollisionShape3D" parent="Visual/SelectionArea" index="0"]
transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, %s, 0)
shape = SubResource("CylinderShape3D_select")
""" % (
		uid_line,
		base_uid or "uid://cmcahg14hpv5j",
		fmt(radius),
		fmt(height),
		color_text(color),
		fmt(select_h),
		fmt(select_r),
		root_name,
		fmt(1.1 if is_air else 1.0),
		fmt(0.7 if is_air else 1.0),
		fmt(1.1 if is_air else 1.0),
		fmt(body_y),
		fmt(bar_y),
		fmt(body_y),
	)


def generate_towers():
	sprite_meta = load_tower_elements()
	tower_dir = os.path.join(ROOT, "src", "towers", "tower_sprites")
	count = 0
	for filename in sorted(os.listdir(tower_dir)):
		if not filename.endswith(".tscn"):
			continue
		path = os.path.join(tower_dir, filename)
		res_path = "res://src/towers/tower_sprites/%s" % filename
		meta = sprite_meta.get(res_path, {"element": "none", "tier": 1})
		# Infer tier from filename suffix _N
		m = re.search(r"_(\d)\.tscn$", filename)
		tier = int(m.group(1)) if m else meta["tier"]
		element = meta["element"]
		color = ELEMENT_COLORS.get(element, ELEMENT_COLORS["none"])
		radius = 0.28 + 0.05 * (tier - 1)
		uid = read_uid(path)
		write_text(path, make_tower_scene(uid, radius, color))
		count += 1
	print("towers:", count)


def generate_effects():
	effect_dir = os.path.join(ROOT, "src", "effects")
	skip = {
		"effects_container.tscn",
		"interpolated_sprite.tscn",
	}
	count = 0
	for filename in sorted(os.listdir(effect_dir)):
		if not filename.endswith(".tscn"):
			continue
		if filename in skip:
			continue
		# Keep target_arrow specially handled if already 3D with script
		path = os.path.join(effect_dir, filename)
		uid = read_uid(path)
		name = filename[:-5]
		root_name = "".join(part.title() for part in name.split("_"))
		if filename == "target_arrow.tscn":
			# Leave target_arrow if it already has target_arrow.gd
			with open(path, "r", encoding="utf-8") as f:
				content = f.read()
			if "target_arrow.gd" in content and 'type="Node3D"' in content:
				continue
		write_text(path, make_effect_scene(uid, root_name, name))
		count += 1
	print("effects:", count)


def generate_projectiles():
	proj_dir = os.path.join(ROOT, "src", "projectiles", "projectile_visuals")
	configs = {
		"default_projectile.tscn": ("DefaultProjectile", 0.1, (1.0, 0.95, 0.4), True),
		"energy_ball.tscn": ("EnergyBall", 0.14, (0.4, 0.7, 1.0), False),
		"flying_pork.tscn": ("FlyingPork", 0.16, (0.9, 0.5, 0.55), False),
		"quillspray_projectile.tscn": ("QuillsprayProjectile", 0.1, (0.5, 0.85, 0.4), False),
		"ball_lightning_projectile.tscn": ("BallLightningProjectile", 0.13, (0.95, 0.95, 0.4), False),
		"omnislasher_mirror_image.tscn": ("OmnislasherMirrorImage", 0.2, (0.7, 0.7, 0.85), False),
	}
	count = 0
	for filename, (name, radius, color, spin) in configs.items():
		path = os.path.join(proj_dir, filename)
		uid = read_uid(path)
		write_text(path, make_projectile_scene(uid, name, radius, color, spin))
		count += 1
	print("projectiles:", count)


def generate_lightning():
	path = os.path.join(ROOT, "src", "sprites", "lightning_animation.tscn")
	uid = read_uid(path)
	write_text(path, make_lightning_scene(uid))
	print("lightning: 1")


def generate_creeps():
	base_path = os.path.join(ROOT, "src", "creeps", "instances", "creep.tscn")
	base_uid = read_uid(base_path) or "uid://cmcahg14hpv5j"
	write_text(base_path, make_creep_base_scene(base_uid))

	instances = [
		("orc", "orc_normal_creep.tscn", "orc_normal", False),
		("orc", "orc_mass_creep.tscn", "orc_mass", False),
		("orc", "orc_champion_creep.tscn", "orc_champion", False),
		("orc", "orc_boss_creep.tscn", "orc_boss", False),
		("orc", "orc_air_creep.tscn", "orc_air", True),
		("challenge", "challenge_mass_creep.tscn", "challenge_mass", False),
		("challenge", "challenge_boss_creep.tscn", "challenge_boss", False),
	]
	for folder, filename, key, is_air in instances:
		path = os.path.join(ROOT, "src", "creeps", "instances", folder, filename)
		uid = read_uid(path)
		write_text(path, make_creep_instance_scene(uid, base_uid, key, is_air))
	print("creeps:", 1 + len(instances))


def fix_default_projectile_script():
	path = os.path.join(ROOT, "src", "projectiles", "projectile_visuals", "default_projectile.gd")
	write_text(path, """extends Node3D


# Spins the placeholder projectile mesh.

func _process(delta: float):
	rotate_y(delta * 8.0)
""")
	print("default_projectile.gd updated")


def main():
	generate_towers()
	generate_effects()
	generate_projectiles()
	generate_lightning()
	generate_creeps()
	fix_default_projectile_script()
	print("done")


if __name__ == "__main__":
	main()
