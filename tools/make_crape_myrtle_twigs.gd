extends SceneTree
## Makes textures/trees/crape_myrtle_twigs.png (left: a twig with leaves, right: a flower cluster)
## by photographing a 3D scan of a real crape myrtle, see textures/trees/SOURCE.txt. Needs a window:
## godot --path <project> --script res://tools/make_crape_myrtle_twigs.gd -- <folder with scene.gltf>
## Make a copy of the scan with textures of at most 4096 pixels first: the originals have 8192,
## too much for a small graphics card. Add `views <file.png>` to see both from twelve sides instead.

const OUTPUT := "res://textures/trees/crape_myrtle_twigs.png"
const SIZE := 512            # pixels of each half
const LARGER := 2            # photographed larger, then made smaller, for smooth edges
const PETAL_RED := 0.32      # average red of the petals in the scan, linear
const BRIGHTEST := 1.6       # as in blossom_leaves.gdshader
const PARTS: Array[String] = ["leaf1", "QS1310"]  # names of the objects in the scan

var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _parts: Array[Node3D] = []
var _middles: Array[Vector3] = []
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	_viewport.size = Vector2i.ONE * SIZE * LARGER
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(_viewport)
	_viewport.add_child(_camera)
	_load_scan(arguments[0])
	if arguments.size() > 2:
		var sheet := Image.create_empty(256 * 6, 256 * 4, false, Image.FORMAT_RGBA8)
		for part in 2:
			for i in 12:
				var way := Basis(Vector3.UP, TAU * (i % 6) / 6.0) * Basis(Vector3.RIGHT, 0.0 if i < 6 else -1.2)
				var image := await _photograph(part, way)
				image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(image, Rect2i(0, 0, 256, 256), Vector2i(i % 6, part * 2 + i / 6) * 256)
		sheet.save_png(arguments[2])
	else:
		_random.seed = 7
		var picture := Image.create_empty(SIZE * 2, SIZE, false, Image.FORMAT_RGBA8)
		picture.blit_rect(_finish(await _leafy_twig()), Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
		picture.blit_rect(_finish(await _flower_cluster()), Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE, 0))
		picture.save_png(OUTPUT)
	quit()


## A branch with side branches, each full of the scanned twig. Upper sides of the leaves are
## dark in the scan and undersides light, as on a real tree in the sun.
func _leafy_twig() -> Image:
	var twig := _empty()
	var places: Array[Vector3] = []  # x, y in shares of the picture, z = angle
	for i in 7:
		var side := 1.0 if i % 2 == 0 else -1.0
		var from := Vector2(0.5, 0.93 - 0.105 * i)
		var angle := side * _random.randf_range(0.85, 1.15)
		var length := 0.37 - 0.028 * i
		_draw_line(twig, from, from + Vector2.UP.rotated(angle) * length, 5.0)
		for k in 3:
			var at := from + Vector2.UP.rotated(angle) * length * (0.35 + 0.325 * k)
			places.append(Vector3(at.x, at.y, angle + _random.randf_range(-0.5, 0.5)))
	_draw_line(twig, Vector2(0.5, 1.0), Vector2(0.5, 0.16), 8.0)
	for i in 4:
		places.append(Vector3(0.5, 0.75 - 0.18 * i, _random.randf_range(-0.5, 0.5)))
	for i in range(places.size() - 1, 0, -1):
		var j := _random.randi_range(0, i)
		var swapped := places[i]
		places[i] = places[j]
		places[j] = swapped
	for place in places:
		var is_top := _random.randf() < 0.6
		var turn := _random.randf_range(-0.5, 0.5) + (0.0 if is_top else PI)
		var way := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _random.randf_range(-0.5, 0.2))
		var shade := _random.randf_range(0.85, 1.1)
		var tint := Color(1.05, 1.95, 1.2) if is_top else Color(0.75, 1.0, 0.8)
		await _add(twig, 0, way, place, 0.29 * _random.randf_range(0.85, 1.1), tint * shade)
	return twig


## A cone of many small clusters, wide below and narrow at the top.
func _flower_cluster() -> Image:
	var cluster := _empty()
	_draw_line(cluster, Vector2(0.5, 1.0), Vector2(0.5, 0.4), 7.0)
	var rows: Array[Vector2i] = [Vector2i(3, 0), Vector2i(4, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 4), Vector2i(1, 5)]
	for row in rows:
		for i in row.x:
			var across := (i - (row.x - 1) / 2.0) * 0.19
			var at := Vector2(0.5 + across + _random.randf_range(-0.03, 0.03), 0.78 - 0.12 * row.y + _random.randf_range(-0.03, 0.03) + 0.12 * absf(across))
			var way := Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf_range(-1.1, -0.3))
			# Less light reaches the lower part.
			await _add(cluster, 1, way, Vector3(at.x, at.y, 2.2 * across), 0.32 * _random.randf_range(0.9, 1.1),
					Color.WHITE * lerpf(0.82, 1.08, row.y / 5.0))
	return cluster


func _empty() -> Image:
	return Image.create_empty(SIZE * LARGER, SIZE * LARGER, false, Image.FORMAT_RGBA8)


func _draw_line(on: Image, from: Vector2, to: Vector2, width: float) -> void:
	var length := from.distance_to(to) * on.get_width()
	for i in int(length):
		var at := from.lerp(to, i / length) * on.get_width()
		var half := width * lerpf(1.0, 0.5, i / length)
		on.fill_rect(Rect2i(int(at.x - half), int(at.y - half), int(half * 2.0), int(half * 2.0)), Color(0.36, 0.29, 0.17))


## Adds one photograph. size: share of the picture; place: x, y and the angle, 0 = upright.
func _add(on: Image, part: int, way: Basis, place: Vector3, size: float, tint: Color) -> void:
	var image := await _photograph(part, way * Basis(Vector3.BACK, place.z), 9.5 if part == 0 else 7.6)
	var pixels := int(size * on.get_width() * 1.15)
	image.resize(pixels, pixels, Image.INTERPOLATE_NEAREST if pixels > image.get_width() else Image.INTERPOLATE_TRILINEAR)
	var corner := Vector2i(int(place.x * on.get_width()), int(place.y * on.get_height())) - Vector2i.ONE * (pixels / 2)
	for y in pixels:
		for x in pixels:
			var color := image.get_pixel(x, y)
			var at := corner + Vector2i(x, y)
			if color.a < 0.5 or at.x < 8 or at.y < 8 or at.x >= on.get_width() - 8 or at.y >= on.get_height():
				continue
			color = Color(color.r / color.a * tint.r, color.g / color.a * tint.g, color.b / color.a * tint.b).clamp()
			on.set_pixelv(at, _mark_petal(color) if part == 1 else color)


## In the flower half, blue is how bright a petal is, whatever its color in the game, and
## everything else has no blue. So the colors stay clean in smaller copies of the picture too.
func _mark_petal(color: Color) -> Color:
	var linear := color.srgb_to_linear()
	if linear.r > 1.5 * linear.g and linear.b > 0.10 * linear.r:
		return Color(0.0, 0.0, clampf(linear.r / PETAL_RED, 0.6, BRIGHTEST) / BRIGHTEST).linear_to_srgb()
	return Color(color.r, color.g, 0.0)


## Gives the transparent pixels the color of their surroundings, so edges do not turn black,
## then makes the picture smaller.
func _finish(image: Image) -> Image:
	var levels: Array[Image] = [image]
	while levels[-1].get_width() > 1:
		var from := levels[-1]
		var half := Image.create_empty(from.get_width() / 2, from.get_height() / 2, false, Image.FORMAT_RGBA8)
		for y in half.get_height():
			for x in half.get_width():
				var sum := Color(0, 0, 0, 0)
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
					var color := from.get_pixel(x * 2 + corner.x, y * 2 + corner.y)
					if color.a > 0.5:
						sum += Color(color.r, color.g, color.b, 1.0)
				if sum.a > 0.0:
					half.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, 1.0))
		levels.append(half)
	var colors := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var alpha := 0.0
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				alpha += image.get_pixel(x * 2 + corner.x, y * 2 + corner.y).a / 4.0
			for level in range(1, levels.size()):
				var color := levels[level].get_pixel(x >> (level - 1), y >> (level - 1))
				if color.a > 0.5:
					colors.set_pixel(x, y, Color(color.r, color.g, color.b, alpha))
					break
	return colors


func _load_scan(folder: String) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(folder + "/scene.gltf", state) != OK:
		push_error("Cannot read the scan")
		return
	var scan := document.generate_scene(state)
	_viewport.add_child(scan)
	for part in PARTS:
		var node: Node3D = scan.find_child(part + "*", true, false)
		_parts.append(node)
		var box := AABB()
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var own := mesh.global_transform * mesh.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
		_middles.append(box.get_center())
		print(part, " ", box)


## `way`: x = to the right in the picture, y = up, z = towards the viewer.
func _photograph(part: int, way: Basis, size := 7.0, middle := Vector2.ZERO) -> Image:
	for i in _parts.size():
		_parts[i].visible = i == part
	for other: Node3D in _viewport.find_children("Cube*", "", true, false):
		other.visible = false
	_camera.size = size
	_camera.far = 50.0
	_camera.global_transform = Transform3D(way, _middles[part] + way * Vector3(middle.x, middle.y, 20.0))
	for i in 3:
		await process_frame
	return _viewport.get_texture().get_image()
