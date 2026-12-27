extends SceneTree
## Grows the trees and saves their meshes in models/trees/. Only needed after changing
## tree_grower.gd; the game just loads the meshes.
## godot --headless --path <project> --script res://tools/make_trees.gd

const TreeGrower := preload("res://tools/tree_grower.gd")
const FOLDER := "res://models/trees"
const SHAPES := 4


func _initialize() -> void:
	for shape in SHAPES:
		var grower := TreeGrower.new()
		grower.grow(100 + shape)
		var sizes := PackedStringArray()
		for detail: String in TreeGrower.DETAILS:
			var mesh := grower.mesh(detail)
			var error := ResourceSaver.save(mesh, "%s/leafy_%d_%s.res" % [FOLDER, shape, detail],
					ResourceSaver.FLAG_COMPRESS)
			if error != OK:
				push_error(error_string(error))
			sizes.append("%s %d bark + %d leaf triangles" % [detail,
					mesh.surface_get_array_index_len(0) / 3, mesh.surface_get_array_index_len(1) / 3])
		print("Tree %d: %s, %.1f m high" % [shape, ", ".join(sizes),
				grower.mesh("near").get_aabb().end.y])
	quit()
