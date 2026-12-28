extends SceneTree
## Makes the cows and sheep from the Mint models (see models/animals/SOURCE.txt): real size,
## head towards -z, feet at the origin, a standing and a grazing pose, and lighter levels of
## detail that Godot picks by the size on the screen. Only needed after changing this script:
## godot --headless --path <project> --script res://tools/convert_animals.gd -- <folder>
## <folder> holds the downloaded .glb files.

const MESHES := "res://models/animals/%s_%s.res"
const PICTURES := "res://textures/animals/%s_%s.jpg"
const PICTURE_SIZE := 1024
const MOST_TRIANGLES := 10000  # never closer than 9 m, where more cannot be seen

## In the units of the file, with the head towards +z; the points are (z, y).
## neck: middle of its base. skull: where it joins the head. down, nod: how far the neck
## turns, and the head compared with the neck (degrees). stretch: of the neck, which reaches
## further when an animal grazes. drop: how much the shoulders sink.
const ANIMALS: Dictionary[String, Dictionary] = {
	"simmental": {"file": "simmental-cow", "scale": 1.12, "neck": Vector2(0.3, 0.38),
			"skull": Vector2(0.6, 0.52), "down": 82.0, "nod": -24.0, "stretch": 2.3, "drop": 0.1},
	"charolais": {"file": "charolais-bull", "scale": 1.28, "neck": Vector2(0.36, 0.34),
			"skull": Vector2(0.68, 0.42), "down": 70.0, "nod": -18.0, "stretch": 1.8, "drop": 0.08},
	"holstein": {"file": "holstein-cow", "scale": 1.07, "neck": Vector2(0.3, 0.4),
			"skull": Vector2(0.62, 0.56), "down": 84.0, "nod": -24.0, "stretch": 2.3, "drop": 0.1},
	"white": {"file": "white-sheep", "scale": 0.50, "neck": Vector2(0.3, 0.42),
			"skull": Vector2(0.58, 0.68), "down": 94.0, "nod": -38.0, "stretch": 2.2, "drop": 0.14},
	"black_faced": {"file": "black-faced-sheep", "scale": 0.53, "neck": Vector2(0.3, 0.4),
			"skull": Vector2(0.58, 0.64), "down": 94.0, "nod": -38.0, "stretch": 2.2, "drop": 0.14},
}

var _animal: Dictionary


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	for made: String in [MESHES, PICTURES]:
		DirAccess.make_dir_recursive_absolute(made.get_base_dir())
	for name in ANIMALS:
		_animal = ANIMALS[name]
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		var error := document.append_from_file("%s/%s.glb" % [folder, _animal["file"]], state)
		if error != OK:
			push_error("Could not read %s" % _animal["file"])
			quit(1)
			return
		var images := state.get_images()  # color, roughness (not used), normal
		for picture: Array in [["color", 0], ["normal", 2]]:
			var image: Image = images[picture[1]].get_image()
			image.decompress()
			image.resize(PICTURE_SIZE, PICTURE_SIZE, Image.INTERPOLATE_LANCZOS)
			image.save_jpg(PICTURES % [name, picture[0]], 0.9)
		var arrays := state.get_meshes()[0].mesh.get_surface_arrays(0)
		for pose: String in ["standing", "grazing"]:
			_save(arrays, pose == "grazing", MESHES % [name, pose])
	quit()


func _save(original: Array, grazing: bool, path: String) -> void:
	var points: PackedVector3Array = original[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL].duplicate()
	var lowest := INF
	for point in points:
		lowest = minf(lowest, point.y)
	for i in points.size():
		var at := points[i]
		if grazing:
			points[i] = _graze(at)
			# How the surface around this point turns and stretches.
			const STEP := 0.001
			var turned := Basis((_graze(at + Vector3(STEP, 0, 0)) - points[i]) / STEP,
					(_graze(at + Vector3(0, STEP, 0)) - points[i]) / STEP,
					(_graze(at + Vector3(0, 0, STEP)) - points[i]) / STEP)
			if absf(turned.determinant()) > 0.01:
				normals[i] = (turned.inverse().transposed() * normals[i]).normalized()
		points[i] = Vector3(-points[i].x, points[i].y - lowest, -points[i].z) * float(_animal["scale"])
		normals[i] = Vector3(-normals[i].x, normals[i].y, -normals[i].z)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = original[Mesh.ARRAY_TEX_UV]
	arrays[Mesh.ARRAY_INDEX] = original[Mesh.ARRAY_INDEX]
	var full := _with_details(arrays)
	# Start from the first level that is light enough, without the corners it does not use.
	for lod in full.get_surface_lod_count(0):
		arrays[Mesh.ARRAY_INDEX] = full.get_surface_lod_indices(0, lod)
		if arrays[Mesh.ARRAY_INDEX].size() / 3 <= MOST_TRIANGLES:
			break
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		surface.set_normal(normals[index])
		surface.set_uv(arrays[Mesh.ARRAY_TEX_UV][index])
		surface.add_vertex(points[index])
	surface.index()
	surface.generate_tangents()
	var light := _with_details(surface.commit_to_arrays())
	var counts := [light.get_surface_arrays(0)[Mesh.ARRAY_INDEX].size() / 3]
	for lod in light.get_surface_lod_count(0):
		counts.append(light.get_surface_lod_indices(0, lod).size() / 3)
	print(path.get_file(), ": triangles ", counts, ", ", light.get_mesh().get_aabb())
	ResourceSaver.save(light.get_mesh(), path, ResourceSaver.FLAG_COMPRESS)


func _with_details(arrays: Array) -> ImporterMesh:
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, -1.0, [])
	return mesh


## Stretches the neck, turns the head at the skull and then the neck at its base. The turns
## come in gradually along the neck, so the skin stays smooth. The legs are behind the neck
## and do not move.
func _graze(point: Vector3) -> Vector3:
	var neck: Vector2 = _animal["neck"]
	var skull: Vector2 = _animal["skull"]
	var along := (skull - neck).normalized()
	var length := neck.distance_to(skull)
	var at := Vector2(point.z, point.y)
	var t := (at - neck).dot(along)
	var turn := smoothstep(-0.22, 0.30, t)
	var nod := smoothstep(length - 0.12, length + 0.12, t)
	var longer: float = (_animal["stretch"] - 1.0) * length
	at += along * longer * clampf(t / length, 0.0, 1.0)
	var joint := skull + along * longer
	at = joint + (at - joint).rotated(-deg_to_rad(_animal["nod"]) * nod)
	at = neck + (at - neck).rotated(-deg_to_rad(_animal["down"]) * turn)
	at.y -= _animal["drop"] * turn
	return Vector3(point.x, at.y, at.x)
