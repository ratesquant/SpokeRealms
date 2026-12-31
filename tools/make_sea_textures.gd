extends SceneTree
## Makes the pictures for the water of Reefhaven: caustics.png (the net of light on the seabed) and
## waves.png (normals of small waves). Both repeat without a seam. Only needed after changing this script:
## godot --headless --path <project> --script res://tools/make_sea_textures.gd

const SIZE := 512
const FOLDER := "res://textures/sea/"


func _initialize() -> void:
	_make_caustics()
	_make_waves()
	quit()


## Bright lines where neighbouring rays meet: a place moved by a few turning sines, which all
## repeat after one picture.
func _make_caustics() -> void:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_L8)
	const TIME := 23.4
	for y in SIZE:
		for x in SIZE:
			var p := Vector2(x, y) / SIZE * TAU - Vector2(250.0, 250.0)
			var i := p
			var c := 1.0
			for n in 5:
				var t := TIME * (1.0 - 3.5 / (n + 1))
				i = p + Vector2(cos(t - i.x) + sin(t + i.y), sin(t - i.y) + cos(t + i.x))
				c += 1.0 / Vector2(p.x / (sin(i.x + t) / 0.005), p.y / (cos(i.y + t) / 0.005)).length()
			c = 1.17 - pow(c / 5.0, 1.4)
			var light := clampf(pow(absf(c), 8.0), 0.0, 1.0)
			image.set_pixel(x, y, Color(light, light, light))
	image.save_png(FOLDER + "caustics.png")


func _make_waves() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 5
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var heights := noise.get_seamless_image(SIZE, SIZE)
	heights.convert(Image.FORMAT_RF)
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var dx := heights.get_pixel((x + 1) % SIZE, y).r - heights.get_pixel(posmod(x - 1, SIZE), y).r
			var dy := heights.get_pixel(x, (y + 1) % SIZE).r - heights.get_pixel(x, posmod(y - 1, SIZE)).r
			var normal := Vector3(-dx * 14.0, -dy * 14.0, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5))
	image.save_png(FOLDER + "waves.png")
