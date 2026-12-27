extends SceneTree
## Draws textures/flowers/flowers.png: four kinds of wild flowers side by side.
## godot --headless --path <project> --script res://tools/make_flowers.gd

const SIZE := 256
## Petal color, middle color, petals, radius in pixels
const KINDS: Array[Array] = [
	[Color("c8281c"), Color("1d1512"), 5, 17.0],   # poppy
	[Color("f0eee6"), Color("e8b82a"), 11, 15.0],  # daisy
	[Color("4a62c8"), Color("2c2f70"), 8, 13.0],   # cornflower
	[Color("f0c21c"), Color("c98f12"), 5, 12.0],   # buttercup
]
const STEM := Color("4f7a2c")

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 5
	var image := Image.create(SIZE * KINDS.size(), SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(STEM, 0.0))
	for kind in KINDS.size():
		var heads: Array[Vector2] = []
		for i in 9:
			var head := Vector2(kind * SIZE + SIZE * (0.12 + 0.76 * (i + _random.randf() * 0.6) / 9.0),
					_random.randf_range(24.0, 125.0))
			heads.append(head)
			_draw_stem(image, Vector2(kind * SIZE + SIZE * _random.randf_range(0.35, 0.65), SIZE), head)
		for head in heads:
			_draw_head(image, head, KINDS[kind], kind)
	image.save_png("res://textures/flowers/flowers.png")
	quit()


func _draw_stem(image: Image, foot: Vector2, head: Vector2) -> void:
	for i in 400:
		var share := i / 399.0
		var at := foot.lerp(head, share)
		at.x = lerpf(foot.x, head.x, share * share)
		_dot(image, at, 2.6, STEM.darkened(0.35 * (1.0 - share)))
		if i in [120, 190, 250]:  # leaves
			var side := -1.0 if i == 190 else 1.0
			for k in 30:
				_dot(image, at + Vector2(side * k, -0.7 * k), 3.6 * sin(PI * (k + 2) / 33.0), STEM)


func _draw_head(image: Image, at: Vector2, kind: Array, index: int) -> void:
	var radius: float = kind[3] * _random.randf_range(0.8, 1.15)
	var squash := _random.randf_range(0.55, 0.95)  # seen at an angle
	var turn := _random.randf() * TAU
	for y in range(-24, 25):
		for x in range(-24, 25):
			var from := Vector2(x, y / squash)
			var wave := absf(cos(0.5 * kind[2] * (from.angle() + turn)))
			var edge := radius * lerpf(0.62, 1.0, pow(wave, 0.7))
			if from.length() > edge:
				continue
			var color: Color = kind[0]
			color = color.darkened(0.35 * (1.0 - from.length() / radius)).darkened(0.25 * (1.0 - wave))
			if from.length() < radius * 0.3:
				color = kind[1]
			var pixel := Vector2i(at) + Vector2i(x, y)
			if pixel.x >= index * SIZE and pixel.x < (index + 1) * SIZE and pixel.y >= 0:
				image.set_pixelv(pixel, color)


func _dot(image: Image, at: Vector2, radius: float, color: Color) -> void:
	for y in range(-4, 5):
		for x in range(-4, 5):
			var pixel := Vector2i(at) + Vector2i(x, y)
			if Vector2(x, y).length() <= radius and Rect2i(Vector2i.ZERO, image.get_size()).has_point(pixel):
				image.set_pixelv(pixel, color)
