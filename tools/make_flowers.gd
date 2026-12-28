extends SceneTree
## Draws textures/flowers/flowers.png: wild flowers side by side (poppy, daisy, cornflower,
## buttercup, pink cosmos), then lavender and sunflowers, in the order of TrackZone.FLOWERS.
## godot --headless --path <project> --script res://tools/make_flowers.gd

const SIZE := 256
## Petal color, middle color, petals, radius in pixels
const KINDS: Array[Array] = [
	[Color("c8281c"), Color("1d1512"), 5, 17.0],   # poppy
	[Color("f0eee6"), Color("e8b82a"), 11, 15.0],  # daisy
	[Color("4a62c8"), Color("2c2f70"), 8, 13.0],   # cornflower
	[Color("f0c21c"), Color("c98f12"), 5, 12.0],   # buttercup
	[Color("e27aa8"), Color("e8c23a"), 8, 19.0],   # cosmos
]
const STEM := Color("4f7a2c")

var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 5
	var image := Image.create(SIZE * (KINDS.size() + 2), SIZE, false, Image.FORMAT_RGBA8)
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
	_draw_lavender(image, KINDS.size() * SIZE)
	_draw_sunflowers(image, KINDS.size() + 1)
	image.save_png("res://textures/flowers/flowers.png")
	quit()


func _draw_lavender(image: Image, left: int) -> void:
	for i in 26:
		var foot := Vector2(left + SIZE * _random.randf_range(0.38, 0.62), SIZE)
		var head := Vector2(left + SIZE * (0.07 + 0.86 * (i + _random.randf()) / 26.0), 0.0)
		var middle := absf(head.x - left - SIZE * 0.5) / SIZE
		head.y = _random.randf_range(12.0, 50.0) + 170.0 * middle * middle
		for k in 260:
			var share := k / 259.0
			_dot(image, Vector2(lerpf(foot.x, head.x, share * share), lerpf(foot.y, head.y, share)), 1.5, Color("6f8a5c").darkened(0.35 * (1.0 - share)))
		var spike := _random.randf_range(60.0, 90.0)
		for k in 34:
			var share := k / 33.0
			var down := head.y + spike * share
			var up := (foot.y - down) / (foot.y - head.y)
			var at := Vector2(lerpf(foot.x, head.x, up * up) + _random.randf_range(-3.4, 3.4), down)
			_dot(image, at, 3.6 * lerpf(0.7, 1.0, share), Color("7d5fc0").lightened(_random.randf() * 0.28).darkened(_random.randf() * 0.25))


func _draw_sunflowers(image: Image, index: int) -> void:
	for spot: Array in [[0.25, 62.0, 0.34], [0.72, 42.0, 0.62], [0.5, 112.0, 0.5]]:
		var head := Vector2((index + spot[0]) * SIZE, spot[1])
		var foot := Vector2((index + spot[2]) * SIZE, SIZE)
		for k in 300:
			var share := k / 299.0
			_dot(image, Vector2(lerpf(foot.x, head.x, share * share), lerpf(foot.y, head.y, share)), 3.6, STEM.darkened(0.3 * (1.0 - share)))
			if k in [70, 120, 165, 205]:  # large leaves
				var side := -1.0 if k in [70, 165] else 1.0
				for m in 40:
					_dot(image, Vector2(lerpf(foot.x, head.x, share * share) + side * m, lerpf(foot.y, head.y, share) - 14.0 * sin(m / 13.0)), 4.0 * sin(PI * (m + 4) / 46.0) + 1.5, STEM.darkened(0.1 + 0.004 * m))
		for y in range(-42, 43):
			for x in range(-42, 43):
				var from := Vector2(x, y / 0.92)
				var wave := absf(cos(8.5 * from.angle()))
				var reach := from.length()
				if reach > 39.0 * lerpf(0.72, 1.0, wave):
					continue
				var color := Color("f2b51c").darkened(0.3 * (1.0 - wave)).lerp(Color("d98a10"), 1.0 - reach / 39.0)
				if reach < 17.0:
					color = Color("3a2413").lightened(0.12 * _random.randf())
				var pixel := Vector2i(head) + Vector2i(x, y)
				if pixel.x >= index * SIZE and pixel.x < (index + 1) * SIZE and pixel.y >= 0:
					image.set_pixelv(pixel, color)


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
