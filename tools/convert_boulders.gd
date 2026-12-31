extends SceneTree
## Makes the boulders from two sets of scanned mossy rocks (see models/boulders/SOURCE.txt): each one
## 2 m long, standing on y = 0, with lighter levels of detail that Godot picks by the size on the screen.
## Only needed after changing this script:
## godot --headless --path <project> --script res://tools/convert_boulders.gd -- <folder>
## <folder> holds gltf_01 and gltf_02, the unpacked downloads.

const MESHES := "res://models/boulders/%s.res"
const PICTURES := "res://textures/boulders/set_%s_%s.jpg"
const MOST_TRIANGLES := 5000
const LARGEST_PICTURE: Dictionary[String, int] = {"diff": 4096, "nor_gl": 2048}
const LENGTH := 2.0          # m

var _made := 0               # the first 6 are from set 01


func _initialize() -> void:
	for made: String in [MESHES, PICTURES]:
		DirAccess.make_dir_recursive_absolute(made.get_base_dir())
	for number: String in ["01", "02"]:
		var folder := "%s/gltf_%s" % [OS.get_cmdline_user_args()[0], number]
		for picture in LARGEST_PICTURE:
			var image := Image.load_from_file("%s/textures/rock_moss_set_%s_%s_4k.jpg" % [folder, number, picture])
			image.resize(LARGEST_PICTURE[picture], LARGEST_PICTURE[picture], Image.INTERPOLATE_LANCZOS)
			image.save_jpg(PICTURES % [number, "color" if picture == "diff" else "normal"], 0.88)
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if document.append_from_file("%s/rock_moss_set_%s_4k.gltf" % [folder, number], state) != OK:
			push_error("Could not read %s" % folder)
			quit(1)
			return
		for mesh in state.get_meshes():
			_made += 1
			_save(mesh.mesh.get_surface_arrays(0), "boulder_%02d" % _made)
	quit()


func _save(arrays: Array, name: String) -> void:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	var scale := LENGTH / maxf(box.size.x, box.size.z)
	var foot := Vector3(box.get_center().x, box.position.y, box.get_center().z)
	for i in points.size():
		points[i] = (points[i] - foot) * scale
	var full := _with_details([points, arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_TEX_UV]], arrays[Mesh.ARRAY_INDEX])
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for lod in full.get_surface_lod_count(0):
		if index.size() / 3 <= MOST_TRIANGLES:
			break
		index = full.get_surface_lod_indices(0, lod)
	# Without the corners it does not use.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in index:
		surface.set_normal(arrays[Mesh.ARRAY_NORMAL][i])
		surface.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
		surface.add_vertex(points[i])
	surface.index()
	surface.generate_tangents()
	var light := ImporterMesh.new()
	light.add_surface(Mesh.PRIMITIVE_TRIANGLES, surface.commit_to_arrays())
	light.generate_lods(60.0, -1.0, [])
	var counts := [index.size() / 3]
	for lod in light.get_surface_lod_count(0):
		counts.append(light.get_surface_lod_indices(0, lod).size() / 3)
	print("%s: triangles %s, %s" % [name, counts, light.get_mesh().get_aabb()])
	ResourceSaver.save(light.get_mesh(), MESHES % name, ResourceSaver.FLAG_COMPRESS)


func _with_details(parts: Array, index: PackedInt32Array) -> ImporterMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = parts[0]
	arrays[Mesh.ARRAY_NORMAL] = parts[1]
	arrays[Mesh.ARRAY_TEX_UV] = parts[2]
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, -1.0, [])
	return mesh
