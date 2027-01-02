extends SceneTree
## Makes the corals, sea animals, plants and huts of Reefhaven from the Mint models (see
## models/sea/SOURCE.txt): real size, stands and discs cut off, animals with the head towards -z.
## Corals and plants also get a light version for further away, <name>_far.res. It has no picture: the
## color of every corner is in its UV (red, green) and UV2 (blue), so the corners on both sides of a seam
## in the picture can be joined, which makes far fewer triangles possible.
## Only needed after changing this script:
## godot --headless --path <project> --script res://tools/convert_sea_models.gd -- <folder> [names]
## <folder> holds the downloaded .glb files in the folders underwater, tropical, aquarium, octopuses and birds.

const MESHES := "res://models/sea/%s.res"
const PICTURES := "res://textures/sea/%s_%s.jpg"

## size: m, the longest side. cut: everything below this share of the height is left out.
## most: triangles. picture: pixels. swims: the origin is in the middle, and it has one level.
## The front of huts, furniture and crabs is towards +z. roll: degrees, turned to its side first.
const MODELS: Dictionary[String, Dictionary] = {
	"sardine": {"file": "sardine-fish", "size": 0.34, "most": 260, "picture": 512, "swims": true},
	"blue_tang": {"file": "blue-tang-fish", "size": 0.42, "most": 700, "picture": 512, "swims": true},
	"butterflyfish": {"file": "longnose-butterflyfish", "size": 0.36, "most": 700, "picture": 512, "swims": true},
	"parrotfish": {"file": "parrotfish", "size": 0.75, "most": 1200, "picture": 512, "swims": true},
	"turtle": {"file": "green-sea-turtle", "size": 1.35, "most": 5000, "picture": 1024, "swims": true},
	"manta": {"file": "giant-manta-ray", "size": 4.6, "most": 5000, "picture": 1024, "swims": true},
	"reef_shark": {"file": "blacktip-reef-shark", "size": 1.7, "most": 4000, "picture": 1024, "swims": true},
	"staghorn": {"file": "staghorn-coral-specimen", "size": 1.5, "most": 5000, "picture": 1024, "cut": 0.27, "far": 500},
	"brain": {"file": "brain-coral-specimen", "size": 1.3, "most": 800, "picture": 1024, "cut": 0.36, "far": 90,
			"half": Vector3(-0.07, -0.19, -0.98)},
	"elkhorn": {"file": "elkhorn-coral", "size": 1.7, "most": 2500, "picture": 1024, "far": 420},
	"table": {"file": "table-coral", "size": 1.9, "most": 2500, "picture": 1024, "cut": 0.2, "far": 300},
	"sea_fan": {"file": "sea-fan-coral", "size": 1.5, "most": 1800, "picture": 1024, "far": 160},
	"tube_sponge": {"file": "tube-sponge", "size": 1.2, "most": 2000, "picture": 1024, "far": 260},
	"starfish": {"file": "orange-starfish", "size": 0.42, "most": 900, "picture": 512},
	"palm": {"file": "tropical-coconut-palm", "size": 9.0, "most": 12000, "picture": 2048, "far": 2600, "furthest": 700},
	"whale_shark": {"file": "whale-shark", "size": 9.0, "most": 5000, "picture": 1024, "swims": true},
	"humpback": {"file": "humpback-whale", "size": 13.0, "most": 6000, "picture": 1024, "swims": true},
	"hammerhead": {"file": "hammerhead-shark", "size": 3.4, "most": 3500, "picture": 1024, "swims": true},
	"stingray": {"file": "southern-stingray", "size": 1.6, "most": 2500, "picture": 512, "swims": true},
	"jellyfish": {"file": "moon-jellyfish", "size": 0.55, "most": 9000, "picture": 512, "swims": true},
	"kelp": {"file": "kelp-seaweed", "size": 9.0, "most": 3500, "picture": 1024, "cut": 0.02, "far": 800},
	"agave": {"file": "agave-plant", "size": 1.5, "most": 2500, "picture": 512, "cut": 0.3, "far": 400},
	"hibiscus": {"file": "potted-hibiscus-plant", "size": 1.6, "most": 7000, "picture": 1024, "cut": 0.31, "far": 900},
	"sago_palm": {"file": "potted-sago-palm", "size": 2.0, "most": 4000, "picture": 1024, "cut": 0.38, "far": 420},
	"strelitzia": {"file": "potted-bird-of-paradise-plant", "size": 2.5, "most": 2500, "picture": 1024, "cut": 0.42, "far": 300},
	"monstera": {"file": "potted-monstera-plant", "size": 1.9, "most": 9000, "picture": 1024, "cut": 0.41, "far": 900},
	"banana": {"file": "banana-plant-tree", "size": 4.6, "most": 5000, "picture": 1024, "far": 700},
	"windmill_palm": {"file": "windmill-palm-tree", "size": 7.0, "most": 6000, "picture": 1024, "far": 900},
	"torch": {"file": "bamboo-tiki-torch", "size": 2.1, "most": 900, "picture": 512},
	"bungalow": {"file": "tropical-beach-bungalow", "size": 9.0, "most": 9000, "picture": 2048},
	"bamboo_hut": {"file": "bamboo-hut", "size": 7.4, "most": 8000, "picture": 2048, "cut": 0.035},
	"nipa_hut": {"file": "bahay-kubo-nipa-hut", "size": 7.0, "most": 8000, "picture": 2048},
	"water_bungalow": {"file": "overwater-bungalow", "size": 11.0, "most": 14000, "picture": 2048},
	"lounger": {"file": "wooden-sun-lounger", "size": 2.0, "most": 1500, "picture": 512},
	"canoe": {"file": "outrigger-canoe", "size": 6.2, "most": 2500, "picture": 512},
	"crab": {"file": "cartoon-crab", "size": 0.46, "most": 1600, "picture": 512},
	"pearl_shell": {"file": "oyster-with-pearl", "size": 2.6, "most": 5000, "picture": 1024},
	"treasure": {"file": "open-gold-treasure-chest", "size": 1.6, "most": 6000, "picture": 1024},
	"anchor": {"file": "ship-anchor", "size": 3.4, "most": 10000, "picture": 512},
	"conch": {"file": "queen-conch-shell", "size": 2.2, "most": 4000, "picture": 1024, "roll": 74.0},
	"giant_clam": {"file": "giant-clam", "size": 1.5, "most": 3500, "picture": 1024},
	"octopus": {"file": "common-octopus", "size": 2.0, "most": 6000, "picture": 1024},
	"giant_octopus": {"file": "giant-pacific-octopus", "size": 2.6, "most": 6000, "picture": 1024},
	"blue_octopus": {"file": "blue-ringed-octopus", "size": 1.7, "most": 6000, "picture": 1024},
	"flamingo": {"file": "pink-flamingo", "size": 1.45, "most": 5000, "picture": 1024},
}


const SAWN := 0.42           # share of its depth where half a coral is cut again, because its back is uneven


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	for name in MODELS:
		if arguments.size() > 1 and name not in arguments:
			continue
		var model := MODELS[name]
		var state := GLTFState.new()
		var path := ""
		for folder: String in ["underwater", "tropical", "aquarium", "octopuses", "birds"]:
			if FileAccess.file_exists("%s/%s/%s.glb" % [arguments[0], folder, model["file"]]):
				path = "%s/%s/%s.glb" % [arguments[0], folder, model["file"]]
		if GLTFDocument.new().append_from_file(path, state) != OK:
			push_error("Could not read %s" % model["file"])
			quit(1)
			return
		var images := state.get_images()  # color, roughness (not used), normal
		for picture: Array in [["color", 0], ["normal", 2]]:
			var image: Image = images[picture[1]].get_image()
			image.decompress()
			image.resize(model["picture"], model["picture"], Image.INTERPOLATE_LANCZOS)
			image.save_jpg(PICTURES % [name, picture[0]], 0.9)
		var color: Image = images[0].get_image()
		color.decompress()
		_save(state.get_meshes()[0].mesh.get_surface_arrays(0), name, color)
	quit()


func _save(arrays: Array, name: String, color: Image) -> void:
	var model := MODELS[name]
	var swims: bool = model.get("swims", false)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if name == "starfish":  # it lies on its back edge in the file
		var lie := Basis(Vector3.RIGHT, -PI / 2.0)
		for i in points.size():
			points[i] = lie * points[i]
			normals[i] = lie * normals[i]
	if "roll" in model:
		var roll := Basis(Vector3.RIGHT, deg_to_rad(-12.0)) * Basis(Vector3.BACK, deg_to_rad(model["roll"]))
		for i in points.size():
			points[i] = roll * points[i]
			normals[i] = roll * normals[i]
	if "half" in model:  # where it was sawn through; the other half is added at the end
		var turn := Basis(Quaternion((model["half"] as Vector3).normalized(), Vector3.FORWARD))
		for i in points.size():
			points[i] = turn * points[i]
			normals[i] = turn * normals[i]
	var box := _box(points)
	var floor_at: float = box.position.y + model.get("cut", 0.0) * box.size.y
	var kept := PackedInt32Array()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in range(0, index.size(), 3):
		if maxf(points[index[i]].y, maxf(points[index[i + 1]].y, points[index[i + 2]].y)) >= floor_at:
			kept.append_array([index[i], index[i + 1], index[i + 2]])
	var is_half := "half" in model
	if is_half:  # without the sawn side
		var all := kept
		kept = PackedInt32Array()
		for i in range(0, all.size(), 3):
			var furthest := maxf(points[all[i]].z, maxf(points[all[i + 1]].z, points[all[i + 2]].z))
			if furthest > box.position.z + SAWN * box.size.z:
				kept.append_array([all[i], all[i + 1], all[i + 2]])
	var scale: float = model["size"] / maxf(box.size.x, maxf(box.size.y, box.size.z))
	var origin := box.get_center()
	if not swims:
		origin.y = floor_at
	if is_half:
		origin.z = box.position.z + SAWN * box.size.z
	for i in points.size():
		points[i] = (points[i] - origin) * scale
		if swims:  # head towards -z
			points[i] = Vector3(-points[i].x, points[i].y, -points[i].z)
			normals[i] = Vector3(-normals[i].x, normals[i].y, -normals[i].z)
	for part: Array in [["far", "_far"], ["furthest", "_furthest"]]:
		if part[0] in model:
			_save_far(points, normals, arrays[Mesh.ARRAY_TEX_UV], kept, color, model[part[0]], name + part[1], is_half)
	var full := _with_details(points, normals, arrays[Mesh.ARRAY_TEX_UV], kept)
	for lod in full.get_surface_lod_count(0):
		if kept.size() / 3 <= int(model["most"]):
			break
		kept = full.get_surface_lod_indices(0, lod)
	# Without the corners it does not use.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: Vector3 in _sides(is_half):
		for k in kept.size():
			var i := kept[k if side.z > 0.0 else kept.size() - 1 - k]
			surface.set_normal(normals[i] * side)
			surface.set_uv(arrays[Mesh.ARRAY_TEX_UV][i])
			surface.add_vertex(points[i] * side)
	surface.index()
	surface.generate_tangents()
	var light := ImporterMesh.new()
	light.add_surface(Mesh.PRIMITIVE_TRIANGLES, surface.commit_to_arrays())
	if not swims:
		light.generate_lods(60.0, -1.0, [])
	var counts := [kept.size() / 3]
	for lod in light.get_surface_lod_count(0):
		counts.append(light.get_surface_lod_indices(0, lod).size() / 3)
	print("%s: triangles %s, %s" % [name, counts, light.get_mesh().get_aabb()])
	ResourceSaver.save(light.get_mesh(), MESHES % name, ResourceSaver.FLAG_COMPRESS)


## Once as it is, and for half a coral also its mirror image.
func _sides(is_half: bool) -> Array[Vector3]:
	var sides: Array[Vector3] = [Vector3.ONE]
	if is_half:
		sides.append(Vector3(1, 1, -1))
	return sides


func _save_far(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		index: PackedInt32Array, picture: Image, most: int, name: String, is_half: bool) -> void:
	picture = picture.duplicate()
	picture.resize(256, 256, Image.INTERPOLATE_LANCZOS)  # one corner stands for a larger area
	var numbers: Dictionary[Vector3i, int] = {}
	var joined := PackedInt32Array()
	var places := PackedVector3Array()
	var directions := PackedVector3Array()
	var colors := PackedVector3Array()
	var counts := PackedInt32Array()
	for i in index:
		var key := Vector3i((points[i] * 2000.0).round())
		if key not in numbers:
			numbers[key] = places.size()
			places.append(points[i])
			directions.append(Vector3.ZERO)
			colors.append(Vector3.ZERO)
			counts.append(0)
		var k := numbers[key]
		joined.append(k)
		directions[k] += normals[i]
		var at := Vector2i((uvs[i] * 256.0).floor()).clamp(Vector2i.ZERO, Vector2i(255, 255))
		var here := picture.get_pixelv(at)
		colors[k] += Vector3(here.r, here.g, here.b)
		counts[k] += 1
	var red_green := PackedVector2Array()
	var blue := PackedVector2Array()
	for k in places.size():
		directions[k] = directions[k].normalized() if directions[k].length() > 0.01 else Vector3.UP
		red_green.append(Vector2(colors[k].x, colors[k].y) / counts[k])
		blue.append(Vector2(colors[k].z / counts[k], 0.0))
	var details := _with_details(places, directions, red_green, joined)
	for lod in details.get_surface_lod_count(0):
		if joined.size() / 3 <= most:
			break
		joined = details.get_surface_lod_indices(0, lod)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: Vector3 in _sides(is_half):
		for i in joined.size():
			var k := joined[i if side.z > 0.0 else joined.size() - 1 - i]
			surface.set_normal(directions[k] * side)
			surface.set_uv(red_green[k])
			surface.set_uv2(blue[k])
			surface.add_vertex(places[k] * side)
	surface.index()
	print("%s: triangles %d of %d" % [name, joined.size() / 3, index.size() / 3])
	ResourceSaver.save(surface.commit(), MESHES % name, ResourceSaver.FLAG_COMPRESS)


func _box(points: PackedVector3Array) -> AABB:
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


func _with_details(points: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		index: PackedInt32Array) -> ImporterMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, -1.0, [])
	return mesh
