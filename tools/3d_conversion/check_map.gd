extends SceneTree

# Sanity check for generated 3D map scenes.
# Usage: godot --headless --path . --script res://tools/3d_conversion/check_map.gd


func _init():
	for path in ["res://src/map/map_small.tscn", "res://src/map/map_big.tscn"]:
		var scene: PackedScene = load(path)
		var map: Node3D = scene.instantiate()
		var grid: GridMap = map.get_node("MainGridMap")
		var deco: GridMap = map.get_node("DecorationGridMap")
		var cells: Array[Vector3i] = grid.get_used_cells()
		var min_cell: Vector3i = cells[0]
		var max_cell: Vector3i = cells[0]
		for c in cells:
			min_cell = Vector3i(mini(min_cell.x, c.x), mini(min_cell.y, c.y), mini(min_cell.z, c.z))
			max_cell = Vector3i(maxi(max_cell.x, c.x), maxi(max_cell.y, c.y), maxi(max_cell.z, c.z))
		print(path, " main=", cells.size(), " deco=", deco.get_used_cells().size(), " min=", min_cell, " max=", max_cell)
		print("  item at first cell: ", grid.get_cell_item(cells[0]), " lib items: ", grid.mesh_library.get_item_list())
		var area_parent: Node = map.get_node("BuildableAreaParent")
		for area in area_parent.get_children():
			print("  ", area.name, " player=", area.player_id, " cells=", area.cells.size())
		map.free()

	quit()
