extends SceneTree
## Grows the crape myrtles and saves their meshes in models/trees/. Only needed after changing
## crape_myrtle_grower.gd. godot --headless --path <project> --script res://tools/make_crape_myrtle.gd

const Grower := preload("res://tools/crape_myrtle_grower.gd")
const SHAPES := 4


func _initialize() -> void:
	for shape in SHAPES:
		var grower := Grower.new()
		grower.grow(300 + shape)
		var sizes := PackedStringArray()
		for detail: String in grower.details:
			var mesh := grower.mesh(detail)
			if ResourceSaver.save(mesh, "res://models/trees/crape_myrtle_%d_%s.res" % [shape, detail], ResourceSaver.FLAG_COMPRESS) != OK:
				push_error("Cannot save the mesh")
			@warning_ignore("integer_division")
			sizes.append("%s %d bark + %d leaf triangles" % [detail,
					mesh.surface_get_array_index_len(0) / 3, mesh.surface_get_array_index_len(1) / 3])
		print("Crape myrtle %d: %s, %s" % [shape, ", ".join(sizes), grower.mesh("near").get_aabb()])
	quit()
