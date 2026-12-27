extends SceneTree
## Makes textures/sky/cloud_noise.png: seamless Perlin noise for the clouds.
## Only needed when changing the look; the game just loads the image.
## godot --headless --path <project> --script res://tools/make_cloud_noise.gd

const OUTPUT := "res://textures/sky/cloud_noise.png"
const SIZE := 1024           # pixels
const CELLS := 6             # largest blobs across the image
const OCTAVES := 6
const FALLOFF := 0.52        # strength of each octave compared with the one before


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var sums := PackedFloat32Array()
	sums.resize(SIZE * SIZE)
	var strength := 1.0
	for octave in OCTAVES:
		_add_octave(sums, CELLS << octave, strength, rng)
		strength *= FALLOFF

	# Spread the values evenly from 0 to 1. Then exactly 40% of the image is above 0.6,
	# so a cloud amount of 0.4 covers 40% of the sky.
	var sorted := sums.duplicate()
	sorted.sort()
	var bytes := PackedByteArray()
	bytes.resize(SIZE * SIZE)
	for i in sums.size():
		bytes[i] = sorted.bsearch(sums[i]) * 256 / sums.size()
	var image := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, bytes)
	var error := image.save_png(OUTPUT)
	print("Saved " + OUTPUT if error == OK else error_string(error))
	quit(0 if error == OK else 1)


## Perlin noise on a grid that wraps around, so opposite edges match.
func _add_octave(sums: PackedFloat32Array, cells: int, strength: float,
		rng: RandomNumberGenerator) -> void:
	var gradients := PackedVector2Array()
	for i in cells * cells:
		gradients.append(Vector2.from_angle(rng.randf() * TAU))
	for y in SIZE:
		var fy := float(y) * cells / SIZE
		var y0 := int(fy)
		var row0 := y0 * cells
		var row1 := (y0 + 1) % cells * cells
		fy -= y0
		var blend_y := fy * fy * fy * (fy * (fy * 6.0 - 15.0) + 10.0)
		for x in SIZE:
			var fx := float(x) * cells / SIZE
			var x0 := int(fx)
			var x1 := (x0 + 1) % cells
			fx -= x0
			var blend_x := fx * fx * fx * (fx * (fx * 6.0 - 15.0) + 10.0)
			var top := lerpf(gradients[row0 + x0].dot(Vector2(fx, fy)),
					gradients[row0 + x1].dot(Vector2(fx - 1.0, fy)), blend_x)
			var bottom := lerpf(gradients[row1 + x0].dot(Vector2(fx, fy - 1.0)),
					gradients[row1 + x1].dot(Vector2(fx - 1.0, fy - 1.0)), blend_x)
			sums[y * SIZE + x] += strength * lerpf(top, bottom, blend_y)
