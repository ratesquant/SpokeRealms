extends SceneTree
## Photographs 3D scans of real flowers and leaves, and composes twig pictures from them. The
## tools for each tree extend this. Needs a window. Make a copy of the scan with textures of at
## most 4096 pixels first: the originals have 8192, too much for a small graphics card.
## Add `views <file.png>` after the folder of the scan to see its parts from twelve sides instead.

const SIZE := 512            # pixels of each half of a picture
const LARGER := 2            # composed larger, then made smaller, for smooth edges

var _viewport := SubViewport.new()
var _camera := Camera3D.new()
var _parts: Array[Node3D] = []
var _middles: Array[Vector3] = []
var _lengths: Array[float] = []  # of the longest side; scans have different units
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


## parts: names of the objects in the scan. halves: functions that give the two halves.
func _make(parts: Array[String], halves: Array[Callable], output: String) -> void:
	var arguments := OS.get_cmdline_user_args()
	_viewport.size = Vector2i.ONE * SIZE * LARGER
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(_viewport)
	_viewport.add_child(_camera)
	_load_scan(arguments[0], parts)
	if arguments.size() > 2:
		await _save_views(arguments[2])
	else:
		_random.seed = 7
		var picture := Image.create_empty(SIZE * 2, SIZE, false, Image.FORMAT_RGBA8)
		for i in 2:
			picture.blit_rect(_finish(await halves[i].call()), Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE * i, 0))
		picture.save_png(output)
		await _make_more()
	quit()


func _run() -> void:
	pass


## Other pictures from the same scan.
func _make_more() -> void:
	pass


## What to do with a pixel of a photograph before it goes into the picture; alpha 0 leaves it out.
func _change(color: Color, _part: int) -> Color:
	return color


## Rows of six: from the side all around, then the same from above.
func _save_views(file: String) -> void:
	var sheet := Image.create_empty(256 * 6, 512 * _parts.size(), false, Image.FORMAT_RGBA8)
	for part in _parts.size():
		for i in 12:
			var way := Basis(Vector3.UP, TAU * (i % 6) / 6.0) * Basis(Vector3.RIGHT, 0.0 if i < 6 else -1.2)
			var image := await _photograph(part, way, 1.15 * _lengths[part])
			image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(image, Rect2i(0, 0, 256, 256), Vector2i(i % 6, part * 2 + (0 if i < 6 else 1)) * 256)
	sheet.save_png(file)


func _load_scan(folder: String, parts: Array[String]) -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(folder + "/scene.gltf", state) != OK:
		push_error("Cannot read the scan")
		return
	var scan := document.generate_scene(state)
	_viewport.add_child(scan)
	for part in parts:
		var node: Node3D = scan.find_child(part + "*", true, false)
		_parts.append(node)
		var box := AABB()
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			var own := mesh.global_transform * mesh.get_aabb()
			box = own if box.size == Vector3.ZERO else box.merge(own)
		_middles.append(box.get_center())
		_lengths.append(box.get_longest_axis_size())
		print(part, " ", box)


## `way`: x = to the right in the picture, y = up, z = towards the viewer.
func _photograph(part: int, way: Basis, size := 7.0, middle := Vector2.ZERO) -> Image:
	for i in _parts.size():
		_parts[i].visible = i == part
	for other: Node3D in _viewport.find_children("*Cube*", "", true, false):
		other.visible = false
	_camera.size = size
	_camera.far = 50.0
	_camera.global_transform = Transform3D(way, _middles[part] + way * Vector3(middle.x, middle.y, 20.0))
	for i in 3:
		await process_frame
	return _viewport.get_texture().get_image()


func _empty() -> Image:
	return Image.create_empty(SIZE * LARGER, SIZE * LARGER, false, Image.FORMAT_RGBA8)


func _draw_line(on: Image, from: Vector2, to: Vector2, width: float) -> void:
	var length := from.distance_to(to) * on.get_width()
	for i in int(length):
		var at := from.lerp(to, i / length) * on.get_width()
		var half := width * lerpf(1.0, 0.5, i / length)
		on.fill_rect(Rect2i(int(at.x - half), int(at.y - half), int(half * 2.0), int(half * 2.0)), Color(0.36, 0.29, 0.17))


## Adds one photograph. size: share of the picture; place: x, y and the angle, 0 = upright;
## frame: how much of the scan is in the photograph.
func _add(on: Image, part: int, way: Basis, place: Vector3, size: float, frame: float, tint := Color.WHITE) -> void:
	var image := await _photograph(part, way * Basis(Vector3.BACK, place.z), frame)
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
			color = _change(color, part)
			if color.a > 0.5:
				on.set_pixelv(at, color)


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
