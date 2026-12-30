extends SceneTree
## Grows the crape myrtles, magnolias, ginkgos and hollies and saves their meshes in models/trees/. Only needed
## after changing a grower. godot --headless --path <project> --script res://tools/make_flowering_trees.gd

const GROWERS: Dictionary[String, GDScript] = {
	"crape_myrtle": preload("res://tools/crape_myrtle_grower.gd"),
	"magnolia": preload("res://tools/magnolia_grower.gd"),
	"ginkgo": preload("res://tools/ginkgo_grower.gd"),
	"holly": preload("res://tools/holly_grower.gd"),
}
const SHAPES := 4


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()  # names, or none for all
	for kind in GROWERS:
		if not only.is_empty() and kind not in only:
			continue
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
