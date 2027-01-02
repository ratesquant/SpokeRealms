extends SceneTree
## Paints the sign that a crab holds up after the last big climb (SeaProps.crab_sign): the board above,
## bamboo and wood for the poles and the back below. The letters are lines of our own, not a font.
## godot --headless --path <project> --script res://tools/make_crab_sign.gd

const LINES: Array[String] = ["Good", "Job!"]
const COLORS: Array[String] = ["#0a6f72", "#ef6a1f"]
const SCALE := Vector2(13.0, 10.8)  # pixels; the letters are 10 high
const GAP := 2.1
const ROUND := "M2.4 3.8 C-0.8 3.8 -0.8 10 2.4 10 C5.6 10 5.6 3.8 2.4 3.8"
const LETTERS: Dictionary[String, Array] = {  # width and strokes
	"G": [5.8, "M5.6 1.9 C4 -0.8 0 -0.4 0 5 C0 10.7 5.8 10.9 5.8 6 L3.4 6"],
	"o": [4.8, ROUND],
	"d": [4.8, ROUND + " M4.8 0 L4.8 10"],
	"J": [4.4, "M1.6 0 L4.4 0 L4.4 7 C4.4 11 0 11 0 7.4"],
	"b": [4.8, ROUND + " M0 0 L0 10"],
	"!": [0.8, "M0.4 0 L0.4 6.4 M0.4 9.7 L0.4 10"],
}


func _initialize() -> void:
	var board := 512.0 * SeaProps.SIGN.w / SeaProps.SIGN.z
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='512' height='512'>"
	svg += "<rect width='512' height='512' fill='#8a5a30'/><rect y='%.0f' width='256' height='256' fill='#d3a95c'/>" % (board + 16.0)
	svg += "<rect x='9' y='9' width='494' height='%.0f' rx='22' fill='#fff3d2'/>" % (board - 18.0)
	for i in [1, 2]:  # between the planks
		svg += "<rect x='9' y='%.0f' width='494' height='3' fill='#e9d3a0'/>" % (board * i / 3.0)
	for star: Vector3 in [Vector3(54, 62, 27), Vector3(460, board - 62.0, 27), Vector3(52, board - 66.0, 19), Vector3(458, 64, 19)]:
		svg += _star(star)
	for i in LINES.size():
		var width := -GAP
		for letter in LINES[i]:
			width += LETTERS[letter][0] + GAP
		var x := 256.0 - 0.5 * width * SCALE.x
		for letter in LINES[i]:
			svg += "<path transform='translate(%.1f %.1f) scale(%.1f %.1f)' d='%s' fill='none' stroke='%s' stroke-width='1.9' stroke-linecap='round' stroke-linejoin='round'/>" % [
					x, board * (0.125 + 0.42 * i), SCALE.x, SCALE.y, LETTERS[letter][1], COLORS[i]]
			x += (LETTERS[letter][0] + GAP) * SCALE.x
	var image := Image.new()
	if image.load_svg_from_string(svg + "</svg>") != OK:
		push_error("Cannot draw the sign")
	image.convert(Image.FORMAT_RGB8)
	image.save_png("res://textures/sea/crab_sign.png")
	quit()


## x, y and radius.
func _star(at: Vector3) -> String:
	var points := PackedStringArray()
	for i in 10:
		var out := at.z * (1.0 if i % 2 == 0 else 0.48)
		points.append("%.1f,%.1f" % [at.x + out * sin(PI * i / 5.0), at.y - out * cos(PI * i / 5.0)])
	return "<polygon points='%s' fill='#f2b62e' stroke='#f2b62e' stroke-width='7' stroke-linejoin='round'/>" % " ".join(points)
