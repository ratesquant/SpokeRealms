extends SceneTree
## Grows the crape myrtles and magnolias and saves their meshes in models/trees/. Only needed
## after changing a grower. godot --headless --path <project> --script res://tools/make_flowering_trees.gd

const GROWERS: Dictionary[String, GDScript] = {
	"crape_myrtle": preload("res://tools/crape_myrtle_grower.gd"),
	"magnolia": preload("res://tools/magnolia_grower.gd"),
}
const SHAPES := 4


func _initialize() -> void:
	for kind in GROWERS:
		for shape in SHAPES:
			var grower: Object = GROWERS[kind].new()
			grower.grow(300 + shape)
			var sizes := PackedStringArray()
			for detail: String in grower.details:
				var mesh: ArrayMesh = grower.mesh(detail)
				if ResourceSaver.save(mesh, "res://models/trees/%s_%d_%s.res" % [kind, shape, detail], ResourceSaver.FLAG_COMPRESS) != OK:
					push_error("Cannot save the mesh")
				@warning_ignore("integer_division")
				sizes.append("%s %d bark + %d leaf triangles" % [detail,
						mesh.surface_get_array_index_len(0) / 3, mesh.surface_get_array_index_len(1) / 3])
			print("%s %d: %s, %s" % [kind, shape, ", ".join(sizes), grower.mesh("near").get_aabb()])
	quit()
