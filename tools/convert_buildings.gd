extends SceneTree
## Makes the buildings from the Mint models (see models/buildings/SOURCE.txt): real size,
## front towards -z, ground floor at y = 0, and lighter levels of detail that Godot picks by
## the size on the screen. The sails of the windmill become a mesh of their own, around their
## axle. Only needed after changing this script:
## godot --headless --path <project> --script res://tools/convert_buildings.gd -- <folder>
## <folder> holds the downloaded .glb files. Add the name of a building to make only that one.

const MESHES := "res://models/buildings/%s.res"
const PICTURES := "res://textures/buildings/%s_%s.jpg"
const MOST_TRIANGLES := 5500
const LARGEST_PICTURE: Dictionary[String, int] = {"color": 2048, "normal": 1024}

## File, and m per unit of the file.
const BUILDINGS: Dictionary[String, Array] = {
	"english_cottage": ["english-stone-cottage", 4.4],
	"rose_cottage": ["cottage-house", 3.9],
	"timbered_house": ["german-half-timbered-house", 5.8],
	"manor": ["french-country-manor", 7.0],
	"italian_farmhouse": ["italian-stone-farmhouse", 5.4],
	"yellow_house": ["european-house", 4.9],
	"brick_farmhouse": ["old-farmhouse", 5.3],
	"church": ["old-stone-church", 9.0],
	"windmill": ["dutch-wooden-windmill", 7.3],
	"red_barn": ["red-wooden-barn", 5.8],
	"well": ["medieval-stone-well", 1.65],
}
## The windmill is one piece, and only its thin axle joins the sails to the roof. It is cut
## there: middle of the axle, where the cut is, and how far around it (units of the file).
const AXLE := Vector2(0.0, 0.178)
const AXLE_CUT := 0.415
const AXLE_AROUND := 0.06


func _initialize() -> void:
	var options := OS.get_cmdline_user_args()
	var folder := options[0]
	for made: String in [MESHES, PICTURES]:
		DirAccess.make_dir_recursive_absolute(made.get_base_dir())
	for name in BUILDINGS:
		if options.size() > 1 and name != options[1]:
			continue
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file("%s/%s.glb" % [folder, BUILDINGS[name][0]], state) != OK:
			push_error("Could not read %s" % BUILDINGS[name][0])
			quit(1)
			return
		var images := state.get_images()  # color, roughness (not used), normal
		for picture: Array in [["color", 0], ["normal", 2]]:
			var image: Image = images[picture[1]].get_image()
			image.decompress()
			var side := mini(image.get_width(), LARGEST_PICTURE[picture[0]])
			image.resize(side, side, Image.INTERPOLATE_LANCZOS)
			image.save_jpg(PICTURES % [name, picture[0]], 0.88)
		var arrays := state.get_meshes()[0].mesh.get_surface_arrays(0)
		var scale: float = BUILDINGS[name][1]
		var lowest := INF
		for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			lowest = minf(lowest, point.y)
		if name != "windmill":
			_save(arrays, Vector3(0, lowest, 0), scale, MESHES % name)
			continue
		var tower := arrays.duplicate()
		var sails := arrays.duplicate()
		var axle := _split(arrays, tower, sails)
		_save(tower, Vector3(0, lowest, 0), scale, MESHES % name)
		_save(sails, axle, scale, MESHES % "windmill_sails")
		var hub := (axle - Vector3(0, lowest, 0)) * scale
		print("axle of the sails at ", Vector3(-hub.x, hub.y, -hub.z))
	quit()


## Divides the triangles and returns the middle of the sails. Starts at the tip of a sail and
## takes everything that is joined to it, but does not go past the cut in the axle.
func _split(arrays: Array, tower: Array, sails: Array) -> Vector3:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# Corners in the same place are one corner, also where the picture has a seam.
	var corners: Dictionary[Vector3i, int] = {}
	var corner_of := PackedInt32Array()
	var joined: Array[PackedInt32Array] = []
	var tip := 0
	for i in points.size():
		var place := Vector3i((points[i] * 20000.0).round())
		if place not in corners:
			corners[place] = joined.size()
			joined.append(PackedInt32Array())
		corner_of.append(corners[place])
		if points[i].x > points[tip].x:
			tip = i
	var may_pass := PackedByteArray()
	may_pass.resize(joined.size())
	for i in points.size():
		may_pass[corner_of[i]] = int(points[i].z > AXLE_CUT
				or AXLE.distance_to(Vector2(points[i].x, points[i].y)) > AXLE_AROUND)
	for t in range(0, index.size(), 3):
		for k in 3:
			for other in [1, 2]:
				joined[corner_of[index[t + k]]].append(corner_of[index[t + (k + other) % 3]])
	var is_sail := PackedByteArray()
	is_sail.resize(joined.size())
	is_sail[corner_of[tip]] = 1
	var to_do := PackedInt32Array([corner_of[tip]])
	while not to_do.is_empty():
		var at := to_do[-1]
		to_do.remove_at(to_do.size() - 1)
		for next in joined[at]:
			if may_pass[next] and not is_sail[next]:
				is_sail[next] = 1
				to_do.append(next)

	var parts: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
	for t in range(0, index.size(), 3):
		var part := 1
		for k in 3:
			part = mini(part, is_sail[corner_of[index[t + k]]])
		for k in 3:
			parts[part].append(index[t + k])
	tower[Mesh.ARRAY_INDEX] = parts[0]
	sails[Mesh.ARRAY_INDEX] = parts[1]
	return Vector3(AXLE.x, AXLE.y, AXLE_CUT)


func _save(arrays: Array, origin: Vector3, scale: float, path: String) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	for i in points.size():
		var at := (points[i] - origin) * scale
		points[i] = Vector3(-at.x, at.y, -at.z)
		normals[i] = Vector3(-normals[i].x, normals[i].y, -normals[i].z)
	var turned := []
	turned.resize(Mesh.ARRAY_MAX)
	turned[Mesh.ARRAY_VERTEX] = points
	turned[Mesh.ARRAY_NORMAL] = normals
	turned[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV]
	turned[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var full := _with_details(turned)
	# Start from the first level that is light enough, without the corners it does not use.
	for lod in full.get_surface_lod_count(0):
		if turned[Mesh.ARRAY_INDEX].size() / 3 <= MOST_TRIANGLES:
			break
		turned[Mesh.ARRAY_INDEX] = full.get_surface_lod_indices(0, lod)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in turned[Mesh.ARRAY_INDEX]:
		surface.set_normal(normals[index])
		surface.set_uv(turned[Mesh.ARRAY_TEX_UV][index])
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
