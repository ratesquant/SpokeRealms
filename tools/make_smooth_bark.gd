extends SceneTree
## Draws the smooth bark of the flowering trees, textures/trees/<kind>_bark_color.jpg and
## _bark_normal.jpg: pale crape myrtles with cinnamon patches where old bark came off, and gray magnolias.
## godot --headless --path <project> --script res://tools/make_smooth_bark.gd

const SIZE := 512
## Main color, spots, and larger patches.
const COLORS: Dictionary[String, Array] = {
	"crape_myrtle": [Color("cdbda6"), Color("9c9385"), Color("a67852")],
	"magnolia": [Color("a09a92"), Color("77726c"), Color("b5b0a6")],
	"ginkgo": [Color("8a7f72"), Color("5f564c"), Color("9d9384")],
}


func _initialize() -> void:
	for kind in COLORS:
		_draw(kind, COLORS[kind][0], COLORS[kind][1], COLORS[kind][2])
	quit()


func _draw(kind: String, main: Color, spots: Color, larger: Color) -> void:
	var patches := _noise(3, 0.006, 3)
	var gray := _noise(8, 0.010, 2)
	var grain := _noise(21, 0.05, 4)
	var color := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var at := main.lerp(spots, 0.6 * smoothstep(0.45, 0.7, gray.get_pixel(x, y).r))
			at = at.lerp(larger, smoothstep(0.55, 0.60, patches.get_pixel(x, y).r))
			var shade := 0.88 + 0.24 * grain.get_pixel(x, y).r
			color.set_pixel(x, y, Color(at.r * shade, at.g * shade, at.b * shade))
	color.save_jpg("res://textures/trees/%s_bark_color.jpg" % kind, 0.9)
	patches.bump_map_to_normal_map(2.0)
	patches.convert(Image.FORMAT_RGB8)
	patches.save_jpg("res://textures/trees/%s_bark_normal.jpg" % kind, 0.9)


## Repeats without a seam, and is stretched along the stem.
func _noise(number: int, frequency: float, octaves: int) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = number
	noise.frequency = frequency
	noise.fractal_octaves = octaves
	var image := noise.get_seamless_image(SIZE, SIZE / 2)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_CUBIC)
	image.convert(Image.FORMAT_RGB8)
	return image
