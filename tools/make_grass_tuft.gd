extends SceneTree
## Makes textures/grass/tuft.png: a tuft of grass arranged from nine single blades.
## Needs color.jpg and opacity.jpg of ambientCG's Foliage001 in the given folder:
## godot --headless --path <project> --script res://tools/make_grass_tuft.gd -- <folder>

const OUTPUT := "res://textures/grass/tuft.png"
const SIZE := 256            # pixels
const BLADES := 46


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var color := Image.load_from_file(folder + "/color.jpg")
	var opacity := Image.load_from_file(folder + "/opacity.jpg")
	var tuft := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	tuft.fill(Color(0.27, 0.36, 0.17, 0.0))
	var random := RandomNumberGenerator.new()
	random.seed = 3
	for blade in BLADES:
		var column := random.randi_range(0, 7)  # the ninth blade is withered
		var place := random.randf_range(-1.0, 1.0)
		var foot := Vector2(SIZE * (0.5 + 0.3 * place), SIZE)
		var lean := 0.45 * place + random.randf_range(-0.22, 0.22)
		var length := SIZE * random.randf_range(0.45, 0.93) * (1.0 - 0.25 * absf(place))
		var shade := lerpf(0.65, 1.25, float(blade) / BLADES)
		for y in SIZE:
			for x in SIZE:
				# How far up the blade, bending over towards its tip.
				var up := (SIZE - y) / length
				if up > 1.0:
					continue
				var middle := foot.x + lean * length * up * (0.4 + 0.6 * up)
				var across := (x - middle) / (SIZE * 0.13)
				if absf(across) > 0.5:
					continue
				var from := Vector2i(int((column + 0.55 + across) * 1024.0 / 9.2),
						int(lerpf(925.0, 90.0, up)))
				from.x = clampi(from.x, 0, 1023)
				if opacity.get_pixelv(from).r > 0.5:
					var pixel := color.get_pixelv(from) * shade * lerpf(0.6, 1.15, up)
					pixel.a = 1.0
					tuft.set_pixel(x, y, pixel)
	print(error_string(tuft.save_png(OUTPUT)))
	quit()
