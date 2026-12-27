extends SceneTree
## Turns Poly Haven trees (0.4 to 4 million triangles) into light meshes for the game.
## Their crowns are built from copies of a few small branches. Each branch is photographed
## from two sides, and every copy is replaced by a card with that picture, in exactly the
## same place. The trunk is simplified. Only needed after changing this script. Needs a window:
## godot --path <project> --script res://tools/convert_poly_haven_trees.gd -- <folder> <species>
## <folder> holds one folder per tree with its 1K glTF, for example <folder>/island_tree_02.

const MESHES := "res://models/trees/%s_%d_%s.res"
const TILE := 512            # pixels, one branch picture
const LEAF_VERTICES := 21

## The branches: a file with one copy of each, where they are in it, and how many vertices.
## Leaves can be in a mesh of their own, in the same order; `leaves` counts them.
const BRANCHES: Dictionary[String, Dictionary] = {
	"island": {"file": "island_tree_02", "twigs": 2, "leaves": 1,
			"first": [0, 271, 592], "vertices": [271, 321, 638], "leaf_counts": [37, 45, 86],
			"twig_texture": "branches", "leaf_texture": "leaves", "twig_darkest": 0.0,
			"picture": "res://textures/trees/island_twigs.png"},
	"fir": {"file": "fir_sapling_medium", "twigs": 1, "leaves": -1,
			"first": [0, 480, 1703, 2142, 96570, 98481, 102489],
			"vertices": [480, 1223, 439, 2851, 1911, 4008, 5332], "leaf_counts": [],
			"twig_texture": "twigs", "leaf_texture": "", "twig_darkest": 0.19,
			"picture": "res://textures/trees/fir_twigs.png"},
}

## meshes: one shape per mesh in the file. mirror: also make a mirror image of each.
## sink: m in the original, hides the patch of soil under the trunk.
## details: trunk triangles, share of the cards kept, how much larger they get, both sides or one.
const SPECIES: Dictionary[String, Dictionary] = {
	"island": {"file": "island_tree_02", "branches": "island", "twigs": 2, "meshes": 1,
			"mirror": true, "scale": 2.5, "sink": 0.19, "details": {
			"near": [3500, 1.0, 1.0, true],
			"mid": [900, 0.45, 1.4, false],
			"far": [110, 0.09, 2.7, false]}},
	"broad": {"file": "island_tree_01", "branches": "island", "twigs": 2, "meshes": 1,
			"mirror": true, "scale": 2.3, "sink": 0.12, "details": {
			"near": [3000, 0.72, 1.0, true],
			"mid": [800, 0.32, 1.45, false],
			"far": [110, 0.075, 3.0, false]}},
	"fir": {"file": "fir_sapling_medium", "branches": "fir", "twigs": 1, "meshes": 3,
			"mirror": false, "scale": 1.5, "sink": 0.05, "details": {
			"near": [2000, 1.0, 1.0, true],
			"mid": [300, 1.0, 1.0, true],
			"far": [60, 0.25, 1.9, true]}},
}

var _root := ""              # folder with all trees
var _species: Dictionary
var _branches: Dictionary
var _name := ""

# The file that is being read.
var _folder := ""
var _gltf: Dictionary
var _buffer: PackedByteArray

# The branches.
var _twig_positions: PackedVector3Array
var _twig_uvs: PackedVector2Array
var _twig_indices: PackedInt32Array
var _leaf_positions: PackedVector3Array
var _leaf_uvs: PackedVector2Array
var _leaf_indices: PackedInt32Array

# The crown of one tree.
var _crown_positions: PackedVector3Array
var _crown_uvs: PackedVector2Array

## Per branch: two frames (Transform3D: x = right, y = up, z = to the viewer, all for a unit
## square centered on the origin), and three vertices that fix its position.
var _frames: Array = []
var _filled: Array = []      # Vector2 per frame: the part of the square that is used
var _anchors: Array = []

## Every copy: which branch, and where it is compared with the first one.
var _copies: Array[Dictionary] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_root = OS.get_cmdline_user_args()[0]
	_name = OS.get_cmdline_user_args()[1]
	_species = SPECIES[_name]
	_branches = BRANCHES[_species["branches"]]
	_open(_branches["file"])
	_load_branches()
	for branch in _count():
		_measure_branch(branch, _branches["first"][branch])
	if _branches["file"] == _species["file"]:  # otherwise the picture is there already
		await _photograph()
	_open(_species["file"])
	var shape := 0
	for mesh: int in _species["meshes"]:
		_find_copies(mesh)
		_save_meshes(mesh, shape)
		shape += 2 if _species["mirror"] else 1
	quit()


func _count() -> int:
	return _branches["vertices"].size()


# Reading the glTF file

func _open(file: String) -> void:
	_folder = _root + "/" + file
	_gltf = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.gltf" % [_folder, file]))
	_buffer = FileAccess.get_file_as_bytes(_folder + "/" + _gltf["buffers"][0]["uri"])


func _primitive(mesh: int, index: int) -> Dictionary:
	return _gltf["meshes"][mesh]["primitives"][index]


func _bytes(accessor_index: int) -> PackedByteArray:
	var accessor: Dictionary = _gltf["accessors"][accessor_index]
	var view: Dictionary = _gltf["bufferViews"][accessor["bufferView"]]
	var start := int(view.get("byteOffset", 0)) + int(accessor.get("byteOffset", 0))
	var parts: int = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
	var width := 2 if int(accessor["componentType"]) == 5123 else 4
	return _buffer.slice(start, start + int(accessor["count"]) * parts * width)


func _vectors(accessor_index: int) -> PackedVector3Array:
	var numbers := _bytes(accessor_index).to_float32_array()
	var result := PackedVector3Array()
	result.resize(numbers.size() / 3)
	for i in result.size():
		result[i] = Vector3(numbers[3 * i], numbers[3 * i + 1], numbers[3 * i + 2])
	return result


func _flat_vectors(accessor_index: int) -> PackedVector2Array:
	var numbers := _bytes(accessor_index).to_float32_array()
	var result := PackedVector2Array()
	result.resize(numbers.size() / 2)
	for i in result.size():
		result[i] = Vector2(numbers[2 * i], numbers[2 * i + 1])
	return result


func _indices(accessor_index: int) -> PackedInt32Array:
	var bytes := _bytes(accessor_index)
	if int(_gltf["accessors"][accessor_index]["componentType"]) != 5123:
		return bytes.to_int32_array()
	var result := PackedInt32Array()
	result.resize(bytes.size() / 2)
	for i in result.size():
		result[i] = bytes.decode_u16(2 * i)
	return result


func _load_branches() -> void:
	var twigs := _primitive(0, _branches["twigs"])
	_twig_positions = _vectors(int(twigs["attributes"]["POSITION"]))
	_twig_uvs = _flat_vectors(int(twigs["attributes"]["TEXCOORD_0"]))
	_twig_indices = _indices(int(twigs["indices"]))
	if _branches["leaves"] >= 0:
		var leaves := _primitive(0, _branches["leaves"])
		_leaf_positions = _vectors(int(leaves["attributes"]["POSITION"]))
		_leaf_uvs = _flat_vectors(int(leaves["attributes"]["TEXCOORD_0"]))
		_leaf_indices = _indices(int(leaves["indices"]))


# Finding the branches

func _first_leaf(branch: int) -> int:
	var leaf := 0
	for i in branch:
		leaf += _branches["leaf_counts"][i]
	return leaf


func _leaf_vertices(branch: int) -> int:
	return 0 if _branches["leaves"] < 0 else _branches["leaf_counts"][branch] * LEAF_VERTICES


func _measure_branch(branch: int, first: int) -> void:
	var points := _twig_positions.slice(first, first + int(_branches["vertices"][branch]))
	var leaf := 0 if _branches["leaves"] < 0 else _first_leaf(branch) * LEAF_VERTICES
	points.append_array(_leaf_positions.slice(leaf, leaf + _leaf_vertices(branch)))
	var middle := Vector3.ZERO
	for point in points:
		middle += point / points.size()
	# The longest direction becomes "up" in the picture.
	var farthest := middle
	for point in points:
		if point.distance_to(middle) > farthest.distance_to(middle):
			farthest = point
	var up := (farthest - middle).normalized()
	var some_side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var widest := 0.0
	var right := some_side
	for i in 18:
		var side := some_side.rotated(up, PI * i / 18.0)
		var spread := 0.0
		for point in points:
			spread += absf((point - middle).dot(side))
		if spread > widest:
			widest = spread
			right = side
	_filled.append([])
	_frames.append([_frame(points, right, up, branch),
			_frame(points, right.rotated(up, PI / 2.0), up, branch)])

	# Three vertices far apart, to recognize where each copy went.
	var a := first
	var b := first
	for i in range(first, first + int(_branches["vertices"][branch])):
		if _twig_positions[i].distance_to(_twig_positions[a]) \
				> _twig_positions[b].distance_to(_twig_positions[a]):
			b = i
	var line := (_twig_positions[b] - _twig_positions[a]).normalized()
	var c := first
	var best := 0.0
	for i in range(first, first + int(_branches["vertices"][branch])):
		var away := (_twig_positions[i] - _twig_positions[a]).cross(line).length()
		if away > best:
			best = away
			c = i
	_anchors.append([first, a - first, b - first, c - first])


## Square around all points, seen along right x up.
func _frame(points: PackedVector3Array, right: Vector3, up: Vector3, branch: int) -> Transform3D:
	var back := right.cross(up)
	var low := Vector3.INF
	var high := -Vector3.INF
	for point in points:
		var seen := Vector3(point.dot(right), point.dot(up), point.dot(back))
		low = low.min(seen)
		high = high.max(seen)
	var center := (low + high) / 2.0
	var size := 1.04 * maxf(high.x - low.x, high.y - low.y)
	_filled[branch].append(1.02 * Vector2(high.x - low.x, high.y - low.y) / size)
	return Transform3D(Basis(right * size, up * size, back * size),
			right * center.x + up * center.y + back * center.z)


## Copies have the same texture coordinates in the same order.
func _find_copies(mesh: int) -> void:
	var twigs := _primitive(mesh, _species["twigs"])
	_crown_positions = _vectors(int(twigs["attributes"]["POSITION"]))
	_crown_uvs = _flat_vectors(int(twigs["attributes"]["TEXCOORD_0"]))
	_copies.clear()
	var counts: Array[int] = []
	counts.resize(_count())
	var errors := PackedFloat32Array()
	var missed := 0
	var at := 0
	while at < _crown_uvs.size():
		var found := -1
		for branch in _count():
			if _is_copy(branch, at):
				found = branch
		if found < 0:
			at += 1
			missed += 1
			continue
		var from := _pose(_twig_positions, found, _anchors[found][0])
		var to := _pose(_crown_positions, found, at)
		var place := to * from.affine_inverse()
		var error := 0.0
		for k in range(0, _branches["vertices"][found], 40):
			error = maxf(error, (place * _twig_positions[_anchors[found][0] + k]).distance_to(
					_crown_positions[at + k]))
		errors.append(error)
		_copies.append({"branch": found, "place": place})
		counts[found] += 1
		at += _branches["vertices"][found]
	errors.sort()
	print("Copies of each branch: %s, position error: %.4f m typical, %.4f m worst, %.1f%% not used" % [
			counts, errors[errors.size() / 2], errors[-1], 100.0 * missed / _crown_uvs.size()])


func _is_copy(branch: int, at: int) -> bool:
	var length: int = _branches["vertices"][branch]
	if at + length > _crown_uvs.size():
		return false
	var first: int = _anchors[branch][0]
	for k in range(0, length, 9):
		if not _twig_uvs[first + k].is_equal_approx(_crown_uvs[at + k]):
			return false
	return true


func _pose(positions: PackedVector3Array, branch: int, at: int) -> Transform3D:
	var a := positions[at + _anchors[branch][1]]
	var b := positions[at + _anchors[branch][2]] - a
	var c := positions[at + _anchors[branch][3]] - a
	var x := b.normalized()
	var z := x.cross(c).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * b.length(), a)


# Making the pictures

func _photograph() -> void:
	var sheet := Image.create(_count() * TILE, 2 * TILE, false, Image.FORMAT_RGBA8)
	for branch in _count():
		for side in 2:
			var picture := await _photo(branch, _frames[branch][side])
			sheet.blit_rect(picture, Rect2i(0, 0, TILE, TILE), Vector2i(branch, side) * TILE)
	print("Pictures: ", error_string(sheet.save_png(_branches["picture"])))


func _photo(branch: int, frame: Transform3D) -> Image:
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * TILE * 2
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var first: int = _anchors[branch][0]
	viewport.add_child(_part(_twig_positions, _twig_uvs, _twig_indices, first,
			first + int(_branches["vertices"][branch]), _branches["twig_texture"], _branches["twig_darkest"]))
	if _branches["leaves"] >= 0:
		var leaf := _first_leaf(branch) * LEAF_VERTICES
		viewport.add_child(_part(_leaf_positions, _leaf_uvs, _leaf_indices, leaf,
				leaf + _leaf_vertices(branch), _branches["leaf_texture"], 0.19))
	var camera := Camera3D.new()
	var size := frame.basis.x.length()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.near = 0.01
	camera.far = 4.0 * size
	viewport.add_child(camera)
	camera.global_transform = Transform3D(frame.basis.orthonormalized(),
			frame.origin + frame.basis.z.normalized() * 2.0 * size)
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	viewport.queue_free()
	picture.convert(Image.FORMAT_RGBA8)
	_fill_background(picture)
	picture.resize(TILE, TILE, Image.INTERPOLATE_BILINEAR)
	return picture


func _part(positions: PackedVector3Array, uvs: PackedVector2Array, indices: PackedInt32Array,
		from: int, to: int, texture: String, darkest: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		if index >= from and index < to:
			st.set_uv(uvs[index])
			st.add_vertex(positions[index])
	st.generate_normals()
	var shader := Shader.new()
	# The leaf photos have a black background instead of a transparent one.
	shader.code = "shader_type spatial;
		render_mode unshaded, cull_disabled;
		uniform sampler2D map : source_color, filter_linear_mipmap;
		uniform float darkest;
		void fragment() {
			vec3 color = texture(map, UV).rgb;
			if (max(color.r, color.g) < darkest) { discard; }
			ALBEDO = color * mix(0.7, 1.1, abs(NORMAL.z));
		}"
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("darkest", darkest * darkest)
	var image := Image.load_from_file("%s/textures/%s_%s_diff_1k.jpg" % [_folder, _branches["file"], texture])
	image.generate_mipmaps()
	material.set_shader_parameter("map", ImageTexture.create_from_image(image))
	var instance := MeshInstance3D.new()
	instance.mesh = st.commit()
	instance.material_override = material
	return instance


## Clear pixels get the average color, so edges get no dark outline.
func _fill_background(picture: Image) -> void:
	var sum := Color(0, 0, 0)
	var count := 0
	for y in picture.get_height():
		for x in picture.get_width():
			var color := picture.get_pixel(x, y)
			if color.a > 0.5:
				sum += color
				count += 1
	var average := sum / maxi(1, count)
	for y in picture.get_height():
		for x in picture.get_width():
			if picture.get_pixel(x, y).a <= 0.5:
				picture.set_pixel(x, y, Color(average, 0.0))


# Building the meshes

func _save_meshes(from_mesh: int, first_shape: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 1
	for i in range(_copies.size() - 1, 0, -1):  # mixed order, to thin the crown evenly
		var j := random.randi_range(0, i)
		var swapped := _copies[i]
		_copies[i] = _copies[j]
		_copies[j] = swapped
	for copy in _copies:
		copy["tint"] = random.randf()
	var box := AABB(_copies[0]["place"] * (_frames[_copies[0]["branch"]][0] as Transform3D).origin,
			Vector3.ZERO)
	for copy in _copies:
		box = box.expand(copy["place"] * (_frames[copy["branch"]][0] as Transform3D).origin)

	var trunk := _primitive(from_mesh, 0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vectors(int(trunk["attributes"]["POSITION"]))
	arrays[Mesh.ARRAY_NORMAL] = _vectors(int(trunk["attributes"]["NORMAL"]))
	arrays[Mesh.ARRAY_TEX_UV] = _trunk_uvs(trunk)
	arrays[Mesh.ARRAY_INDEX] = _indices(int(trunk["indices"]))
	# glTF winds triangles the other way round.
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, indices.size(), 3):
		var swapped := indices[i]
		indices[i] = indices[i + 1]
		indices[i + 1] = swapped
	arrays[Mesh.ARRAY_INDEX] = indices
	var simplifier := ImporterMesh.new()
	simplifier.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	simplifier.generate_lods(25.0, 60.0, [])

	for mirrored in 2 if _species["mirror"] else 1:
		var details: Dictionary = _species["details"]
		for detail: String in details:
			var mesh := _trunk_mesh(arrays, simplifier, details[detail][0], box, mirrored == 1)
			_add_cards(mesh, details[detail], box, mirrored == 1)
			var error := ResourceSaver.save(mesh, MESHES % [_name, first_shape + mirrored, detail],
					ResourceSaver.FLAG_COMPRESS)
			print("%s %d %s: %d trunk + %d leaf triangles, %s, %s" % [_name, first_shape + mirrored,
					detail, mesh.surface_get_array_index_len(0) / 3,
					mesh.surface_get_array_index_len(1) / 3, mesh.get_aabb(), error_string(error)])


## Texture coordinates of the trunk, with the scale and offset that its material asks for.
func _trunk_uvs(trunk: Dictionary) -> PackedVector2Array:
	var uvs := _flat_vectors(int(trunk["attributes"]["TEXCOORD_0"]))
	var look: Dictionary = _gltf["materials"][int(trunk["material"])]["pbrMetallicRoughness"]
	var change: Dictionary = look["baseColorTexture"].get("extensions", {}).get(
			"KHR_texture_transform", {})
	if not change.is_empty():
		var size := Vector2(change["scale"][0], change["scale"][1])
		var offset := Vector2(change["offset"][0], change["offset"][1])
		for i in uvs.size():
			uvs[i] = uvs[i] * size + offset
	return uvs


func _place(at: Vector3, mirror: bool) -> Vector3:
	return Vector3(-at.x if mirror else at.x, at.y - float(_species["sink"]), at.z) \
			* float(_species["scale"])


func _trunk_mesh(arrays: Array, simplifier: ImporterMesh, most: int, box: AABB,
		mirror: bool) -> ArrayMesh:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for lod in simplifier.get_surface_lod_count(0):
		if indices.size() / 3 <= most:
			break
		indices = simplifier.get_surface_lod_indices(0, lod)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, indices.size(), 3):
		for k: int in [0, 2, 1] if mirror else [0, 1, 2]:
			var index := indices[i + k]
			var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][index]
			var normal: Vector3 = arrays[Mesh.ARRAY_NORMAL][index]
			st.set_normal(Vector3(-normal.x, normal.y, normal.z) if mirror else normal)
			st.set_uv(arrays[Mesh.ARRAY_TEX_UV][index])
			st.set_color(Color(1.0 - 0.35 * smoothstep(0.35, 0.9, at.y / box.end.y), _sway(at, box), 0.5))
			st.add_vertex(_place(at, mirror))
	st.index()
	st.generate_tangents()
	return st.commit()


func _add_cards(to: ArrayMesh, settings: Array, box: AABB, mirror: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var middle := box.get_center() - Vector3(0.0, 0.15 * box.size.y, 0.0)
	var half := box.size / 2.0
	var count := 0
	for i in int(_copies.size() * settings[1]):
		var copy := _copies[i]
		for side in 2 if settings[3] else 1:
			var frame: Transform3D = copy["place"] * (_frames[copy["branch"]][side] as Transform3D)
			var filled: Vector2 = _filled[copy["branch"]][side]
			for unit: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5),
					Vector2(-0.5, 0.5)]:
				var corner := unit * filled
				var at := frame.origin + (frame.basis.x * corner.x + frame.basis.y * corner.y) \
						* float(settings[2])
				var from_middle := (at - middle) / half
				var normal := (from_middle + Vector3(0, 0.3, 0)).normalized()
				if mirror:
					normal.x = -normal.x
				st.set_normal(normal)
				st.set_uv(Vector2((copy["branch"] + 0.5 + corner.x) / _count(), (side + 0.5 - corner.y) / 2.0))
				var light := clampf(0.5 + 0.45 * smoothstep(0.3, 1.0, from_middle.length())
						+ 0.1 * from_middle.y, 0.4, 1.0)
				st.set_color(Color(light, _sway(at, box), copy["tint"]))
				st.add_vertex(_place(at, mirror))
			for index: int in [0, 1, 2, 0, 2, 3]:
				st.add_index(count * 4 + index)
			count += 1
	st.commit(to)


func _sway(at: Vector3, box: AABB) -> float:
	return smoothstep(0.3, 1.0, at.y / box.end.y) * 0.8
