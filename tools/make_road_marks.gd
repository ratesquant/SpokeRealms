extends SceneTree
## Makes the pictures of the marks on the road (RoadMarks): textures/road_marks/marks.png and
## marks_normal.png. The repair patch and the worn spots are photos, the rest is made here.
## godot --headless --path <project> --script res://tools/make_road_marks.gd -- <folder with the ambientCG files>

const SIZE := 2048
const HALF := 1024
const BRIGHTNESS := 0.2      # average (linear) of asphalt in the picture, RoadMarks.BRIGHTNESS

var _color := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var _normal := Image.create(SIZE, HALF, false, Image.FORMAT_RGB8)  # only the upper half has relief
var _fine := FastNoiseLite.new()
var _coarse := FastNoiseLite.new()


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	_color.fill(Color(0.1, 0.1, 0.1, 0.0))
	_normal.fill(Color(0.5, 0.5, 1.0))
	_fine.frequency = 0.22
	_coarse.frequency = 0.011
	_add_photo(folder + "/AsphaltDamage001_2K-JPG", Rect2i(0, 0, 2048, 2048), Vector2i(HALF, HALF), false, Vector2i.ZERO)
	_add_new_patch(Rect2i(HALF, 0, 512, HALF))
	var worn := folder + "/AsphaltDamageSet001_2K-JPG"
	_add_photo(worn, Rect2i(0, 0, 2048, 500), Vector2i(256, HALF), true, Vector2i(1536, 0))
	_add_photo(worn, Rect2i(0, 1000, 2048, 490), Vector2i(256, HALF), true, Vector2i(1792, 0))
	for i in 4:
		_add_stain(Rect2i(i * 512, HALF, 512, 512), i)
		_add_tire_mark(Rect2i(i * 256, 1536, 256, 512), i)
	_color.save_png("res://textures/road_marks/marks.png")
	_normal.save_png("res://textures/road_marks/marks_normal.png")
	for texture: String in RoadSurface.TEXTURES:
		var road := Image.load_from_file("res://textures/road/%s/color.jpg" % texture)
		print("%s: average %.3f" % [texture, _average(road, null) * RoadSurface.TEXTURES[texture]["brightness"]])
	quit()


func _add_photo(name: String, from: Rect2i, size: Vector2i, turned: bool, to: Vector2i) -> void:
	var maps: Array[Image] = []
	for map: String in ["Color", "Opacity", "NormalGL"]:
		var image := Image.load_from_file("%s_%s.jpg" % [name, map]).get_region(from)
		image.convert(Image.FORMAT_RGB8)
		if turned:
			image.rotate_90(CLOCKWISE)
		image.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
		maps.append(image)
	var scale := BRIGHTNESS / _average(maps[0], maps[1])
	for y in size.y:
		for x in size.x:
			var color := maps[0].get_pixel(x, y).srgb_to_linear() * scale
			# Less color than in the photo: the road itself is gray.
			color = color.lerp(Color(color.v, color.v, color.v), 0.45).linear_to_srgb()
			color.a = maps[1].get_pixel(x, y).r * _inside(Vector2(x, y), size, 5.0)
			_color.set_pixel(to.x + x, to.y + y, color)
			var normal := maps[2].get_pixel(x, y)
			_normal.set_pixel(to.x + x, to.y + y, Color(normal.g, 1.0 - normal.r, normal.b) if turned else normal)


## Newer, darker asphalt with a seam of tar, twice as long as it is wide.
func _add_new_patch(to: Rect2i) -> void:
	var asphalt := Image.load_from_file("res://textures/road/asphalt_pit_lane/color.jpg")
	var bumps := Image.load_from_file("res://textures/road/asphalt_pit_lane/normal.jpg")
	for image: Image in [asphalt, bumps]:
		image.resize(700, 700, Image.INTERPOLATE_LANCZOS)  # 2 m; the patch is 512 pixels = 1.46 m wide
	var scale := BRIGHTNESS / _average(asphalt, null)
	for y in to.size.y:
		for x in to.size.x:
			var at := Vector2(x, y)
			var edge := minf(minf(x, to.size.x - x), minf(y, to.size.y - y)) \
					- 26.0 + 9.0 * _coarse.get_noise_2dv(at * 1.3) + 3.0 * _fine.get_noise_2dv(at * 0.6)
			var color := asphalt.get_pixel(x % 700, y % 700).srgb_to_linear() * scale
			color = color.lerp(Color(color.v, color.v, color.v), 0.65)
			var tar := smoothstep(13.0, 6.0, absf(edge))
			color = color.lerp(Color(0.035, 0.035, 0.037), 0.85 * tar).linear_to_srgb()
			color.a = smoothstep(-12.0, -8.0, edge)
			_color.set_pixel(to.position.x + x, to.position.y + y, color)
			_normal.set_pixel(to.position.x + x, to.position.y + y, bumps.get_pixel(x % 700, y % 700).lerp(Color(0.5, 0.5, 1.0), tar))


## Dark spots that have soaked in, and one of pale dust.
func _add_stain(to: Rect2i, number: int) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 11 + number
	var spots: Array[Vector3] = [Vector3(256, 256, 118)]
	for i in 9:
		var out := Vector2.from_angle(random.randf() * TAU) * random.randf_range(70.0, 175.0)
		spots.append(Vector3(256 + out.x, 256 + out.y, random.randf_range(7.0, 48.0)))
	var shade := Color(0.42, 0.39, 0.35) if number == 3 else Color(0.045, 0.043, 0.042)
	for y in to.size.y:
		for x in to.size.x:
			var at := Vector2(x, y)
			var moved := at + Vector2(_coarse.get_noise_2dv(at + Vector2(900 * number, 0)), _coarse.get_noise_2dv(at + Vector2(0, 700 + 900 * number))) * 75.0
			var depth := 0.0
			for spot in spots:
				var share := 1.0 - moved.distance_to(Vector2(spot.x, spot.y)) / spot.z
				depth = maxf(depth, smoothstep(0.0, 0.5, share) * (0.75 + 0.25 * smoothstep(0.25, 0.0, share)))
			var grain := 0.8 + 0.35 * _fine.get_noise_2dv(at)
			var color := shade.linear_to_srgb()
			color.a = clampf(depth * grain * 0.85 * (0.85 + 0.4 * _coarse.get_noise_2dv(at * 2.0)), 0.0, 1.0) * _inside(at, to.size, 30.0)
			_color.set_pixel(to.position.x + x, to.position.y + y, color)


## Rubber of one braking tire: ribs along the road, starting softly and ending more suddenly.
func _add_tire_mark(to: Rect2i, number: int) -> void:
	for y in to.size.y:
		for x in to.size.x:
			var across := (x - 0.5 * to.size.x) / (0.36 * to.size.x)
			var along := 1.0 - float(y) / to.size.y  # 0 where braking began
			var rib := 0.72 + 0.28 * cos(across * PI * (3.0 + number % 2))
			var edge := smoothstep(1.0, 0.86, absf(across)) * (1.0 + 0.35 * smoothstep(0.6, 0.85, absf(across)))
			var streaks := 0.75 + 0.6 * _coarse.get_noise_2d(x * 9.0 + 500 * number, y * 0.7)
			var grain := 0.75 + 0.55 * _fine.get_noise_2d(x + 700 * number, y * 0.5)
			var color := Color(0.03, 0.03, 0.032).linear_to_srgb()
			color.a = clampf(1.15 * rib * edge * streaks * grain, 0.0, 1.0) * smoothstep(0.02, 0.45, along) * smoothstep(0.99, 0.9, along)
			_color.set_pixel(to.position.x + x, to.position.y + y, color)


## 0 at the border of a picture, 1 further in, so nothing of its neighbor shows.
func _inside(at: Vector2, size: Vector2i, width: float) -> float:
	return clampf((minf(minf(at.x, size.x - 1 - at.x), minf(at.y, size.y - 1 - at.y)) - 2.0) / width, 0.0, 1.0)


func _average(image: Image, mask: Image) -> float:
	var sum := 0.0
	var count := 0.0
	for y in range(0, image.get_height(), 7):
		for x in range(0, image.get_width(), 7):
			var share := mask.get_pixel(x, y).r if mask != null else 1.0
			var color := image.get_pixel(x, y).srgb_to_linear()
			sum += share * (color.r + color.g + color.b) / 3.0
			count += share
	return sum / count
