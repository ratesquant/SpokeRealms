extends SceneTree
## Makes textures/trees/leafy_twig.png: one twig full of leaves, arranged from a set of
## nine single leaves. Trees are covered with many copies of this picture.
## Needs color.jpg and opacity.jpg of ambientCG's LeafSet024 in the given folder:
## godot --headless --path <project> --script res://tools/make_leaf_twig.gd -- <folder>

const OUTPUT := "res://textures/trees/leafy_twig.png"
const SIZE := 512            # pixels
const LEAF := 76.0           # pixels, length of a leaf
const TWIG := Color(0.30, 0.24, 0.17)

var _color: Image
var _opacity: Image
var _twig := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	_color = Image.load_from_file(folder + "/color.jpg")
	_opacity = Image.load_from_file(folder + "/opacity.jpg")
	_random.seed = 5
	# Side twigs first, so the main one lies on top.
	for i in 9:
		var side := 1.0 if i % 2 == 0 else -1.0
		var from := Vector2(SIZE / 2.0, SIZE * (0.88 - 0.078 * i))
		var angle := side * _random.randf_range(0.75, 1.1)
		_add_twig(from, angle, SIZE * (0.40 - 0.024 * i))
	_add_twig(Vector2(SIZE / 2.0, SIZE - 1.0), 0.0, SIZE * 0.8)
	_fill_background()
	print(error_string(_twig.save_png(OUTPUT)))
	quit()


## Angle 0 points up the picture. Leaves alternate left and right.
func _add_twig(from: Vector2, angle: float, length: float) -> void:
	var along := Vector2.UP.rotated(angle)
	for i in int(length):
		var at := from + along * i
		var half := 2.5 * (1.0 - 0.6 * i / length)
		for x in range(int(at.x - half), int(at.x + half) + 1):
			if x >= 0 and x < SIZE and at.y >= 0 and at.y < SIZE:
				_twig.set_pixel(x, int(at.y), TWIG)
	var count := int(length / 17.0)
	for i in count:
		var side := 1.0 if i % 2 == 0 else -1.0
		var place := float(i + 1) / count
		_add_leaf(from + along * length * place, angle + side * _random.randf_range(0.5, 1.1),
				LEAF * _random.randf_range(0.75, 1.05))
	_add_leaf(from + along * length, angle, LEAF)


func _add_leaf(base: Vector2, angle: float, length: float) -> void:
	var cell := _color.get_width() / 3.0
	var corner := Vector2(_random.randi_range(0, 2), _random.randi_range(0, 2)) * cell
	var shade := _random.randf_range(0.72, 1.1)
	var reach := int(length * 1.2)
	for y in range(maxi(0, int(base.y) - reach), mini(SIZE, int(base.y) + reach)):
		for x in range(maxi(0, int(base.x) - reach), mini(SIZE, int(base.x) + reach)):
			# Leaves lie with the stalk at the bottom middle of their cell.
			var at := (Vector2(x, y) - base).rotated(-angle) / length
			if at.y > 0.0 or at.y < -1.0 or absf(at.x) > 0.5:
				continue
			var from := corner + Vector2(0.5 + at.x, 0.97 + 0.94 * at.y) * cell
			var pixel := Vector2i(from.clampf(0.0, _color.get_width() - 1.0))
			if _opacity.get_pixelv(pixel).r > 0.5:
				var color := _color.get_pixelv(pixel) * shade
				color.a = 1.0
				_twig.set_pixel(x, y, color)


## Gives clear pixels the average leaf color, so edges get no dark outline.
func _fill_background() -> void:
	var sum := Color(0, 0, 0)
	var count := 0
	for y in SIZE:
		for x in SIZE:
			if _twig.get_pixel(x, y).a > 0.5:
				sum += _twig.get_pixel(x, y)
				count += 1
	var average := sum / count
	print("%.0f%% covered, average %s" % [100.0 * count / SIZE / SIZE, average])
	for y in SIZE:
		for x in SIZE:
			if _twig.get_pixel(x, y).a < 0.5:
				_twig.set_pixel(x, y, Color(average, 0.0))
