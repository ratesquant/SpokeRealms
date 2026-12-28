extends SceneTree
## Draws textures/shrubs/twigs.png: the leafy twig four times, plain and with white, pink and
## purple blossoms. godot --headless --path <project> --script res://tools/make_shrub_twigs.gd

const SIZE := 512
const BLOSSOMS: Array[Color] = [Color("f4f2ea"), Color("ea74a4"), Color("9a6ad2")]
const CLUSTERS := 11

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 11
	var twig := Image.load_from_file("res://textures/trees/leafy_twig.png")
	twig.convert(Image.FORMAT_RGBA8)
	var image := Image.create(SIZE * 4, SIZE, false, Image.FORMAT_RGBA8)
	for i in 4:
		image.blit_rect(twig, Rect2i(0, 0, SIZE, SIZE), Vector2i(i * SIZE, 0))
	for kind in BLOSSOMS.size():
		var middles: Array[Vector2] = []
		for attempt in 4000:
			if middles.size() == CLUSTERS:
				break
			var at := Vector2(_random.randf_range(60, 450), _random.randf_range(45, 380))
			if twig.get_pixelv(at).a > 0.5 and middles.all(func(other: Vector2) -> bool: return other.distance_to(at) > 66.0):
				middles.append(at)
		for middle in middles:
			_draw_cluster(image, middle, Rect2i((kind + 1) * SIZE, 0, SIZE, SIZE), BLOSSOMS[kind])
	DirAccess.make_dir_recursive_absolute("res://textures/shrubs")
	image.save_png("res://textures/shrubs/twigs.png")
	quit()


## About forty small flowers in a ball, darker towards the bottom.
func _draw_cluster(image: Image, middle: Vector2, area: Rect2i, color: Color) -> void:
	var radius := _random.randf_range(34.0, 48.0)
	for i in 46:
		var away := Vector2.from_angle(_random.randf() * TAU) * radius * sqrt(_random.randf())
		var shade := remap(away.y, -radius, radius, 1.08, 0.72) * _random.randf_range(0.88, 1.08)
		_draw_flower(image, middle + away, area, Color(color.r * shade, color.g * shade, color.b * shade))


func _draw_flower(image: Image, at: Vector2, area: Rect2i, color: Color) -> void:
	var radius := _random.randf_range(8.0, 11.5)
	var turn := _random.randf() * TAU
	for y in range(-12, 13):
		for x in range(-12, 13):
			var from := Vector2(x, y)
			var petal := absf(cos(2.5 * (from.angle() + turn)))
			if from.length() > radius * lerpf(0.6, 1.0, petal):
				continue
			var pixel := Vector2i(at) + Vector2i(x, y)
			if pixel.x < 0 or pixel.x >= SIZE or pixel.y < 0 or pixel.y >= SIZE:
				continue
			var shade := lerpf(0.78, 1.0, from.length() / radius)
			image.set_pixelv(pixel + area.position, Color(color.r * shade, color.g * shade, color.b * shade).clamp())
