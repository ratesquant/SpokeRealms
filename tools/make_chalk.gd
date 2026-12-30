extends SceneTree
## Draws the chalk messages of ChalkMessage: textures/road_marks/chalk_<name>.png. The letters are
## lines of our own, not a font. They are tall, because the rider sees the road at a flat angle.
## godot --headless --path <project> --script res://tools/make_chalk.gd

const WIDTH := 1024          # pixels, for ChalkMessage.WIDTH metres
const LINE := 300.0          # height of the letters
const GAP := 80.0
const MARGIN := 34.0
const DRAWING := 500.0
const STROKE := 23.0
const COLORS: Array[String] = ["#f7f6ef", "#ffd94f", "#ff8fb4", "#7fd0f5", "#9be08a", "#ffab5e"]
const WHITE := "#f7f6ef"

## Width and strokes of each letter, 10 high.
const LETTERS: Dictionary[String, Array] = {
	"A": [6.0, "M0 10 L3 0 L6 10 M1.2 6.6 L4.9 6.4"],
	"B": [5.0, "M0 0 L0 10 M0 0 C5.4 0 5.4 4.7 0 4.8 C6.7 4.8 6.7 10 0 10"],
	"C": [5.7, "M5.5 1.9 C4 -0.8 0 -0.4 0 5 C0 10.4 4.2 10.7 5.7 8.2"],
	"D": [5.6, "M0 0 L0 10 M0 0 C7.5 0 7.5 10 0 10"],
	"E": [5.0, "M4.9 0 L0 0 L0 10 L5 10 M0 5 L4.1 4.8"],
	"F": [4.8, "M4.8 0 L0 0 L0 10 M0 5 L4 4.8"],
	"G": [5.8, "M5.6 1.9 C4 -0.8 0 -0.4 0 5 C0 10.7 5.8 10.9 5.8 6 L3.4 6"],
	"H": [5.4, "M0 0 L0 10 M5.4 0 L5.4 10 M0 5 L5.4 4.8"],
	"I": [0.6, "M0.3 0 L0.3 10"],
	"K": [5.4, "M0 0 L0 10 M5 0 L0 5.8 M1.6 4.2 L5.4 10"],
	"L": [4.8, "M0 0 L0 10 L4.8 10"],
	"M": [7.4, "M0 10 L0.6 0 L3.7 6.6 L6.8 0 L7.4 10"],
	"N": [5.6, "M0 10 L0 0 L5.6 10 L5.6 0"],
	"O": [6.0, "M3 0 C-1 0 -1 10 3 10 C7 10 7 0 3 0"],
	"P": [4.9, "M0 10 L0 0 C6.5 0 6.5 5.7 0 5.7"],
	"R": [5.2, "M0 10 L0 0 C6.5 0 6.5 5.4 0 5.4 M2 5.4 L5.2 10"],
	"S": [5.6, "M5.2 1.6 C3.8 -0.7 0 -0.4 0.2 2.5 C0.4 5.1 5.6 4.7 5.6 7.6 C5.6 10.8 1 10.7 0 8.2"],
	"T": [6.0, "M0 0 L6 0 M3 0 L3 10"],
	"U": [5.6, "M0 0 L0 6.5 C0 11.2 5.6 11.2 5.6 6.5 L5.6 0"],
	"V": [6.0, "M0 0 L3 10 L6 0"],
	"W": [8.0, "M0 0 L1.9 10 L4 3.6 L6.1 10 L8 0"],
	"Y": [6.0, "M0 0 L3 5 L6 0 M3 5 L3 10"],
	"'": [0.8, "M0.7 0 L0.3 2.2"],
	",": [1.0, "M0.9 9.3 L0.2 11.6"],
	"!": [0.8, "M0.4 0 L0.4 7 M0.4 9.7 L0.4 10"],
	" ": [2.6, ""],
}

var _random := RandomNumberGenerator.new()
var _streaks := FastNoiseLite.new()


func _initialize() -> void:
	_streaks.frequency = 0.05
	for message in ChalkMessage.MESSAGES:
		_random.seed = hash(message["name"])
		var lines: Array = message["lines"]
		var height := 2.0 * MARGIN + lines.size() * LINE + (lines.size() - 1) * GAP
		if message["drawing"] != "":
			height += DRAWING + GAP
		height = ceilf(height / 4.0) * 4.0
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' fill='none' stroke-linecap='round' stroke-linejoin='round'>" % [WIDTH, height]
		for i in lines.size():
			svg += _line(lines[i], MARGIN + i * (LINE + GAP), i)
		if message["drawing"] != "":
			svg += _drawing(message["drawing"], height - MARGIN - DRAWING)
		var image := Image.new()
		if image.load_svg_from_string(svg + "</svg>") != OK:
			push_error("Cannot draw " + message["name"])
		_wear(image)
		image.save_png("res://textures/road_marks/chalk_%s.png" % message["name"])
	quit()


func _line(text: String, top: float, number: int) -> String:
	const SPACE := 1.7
	var total := -SPACE
	for letter in text:
		total += LETTERS[letter][0] + SPACE
	var wide := minf((WIDTH - 2.0 * MARGIN - STROKE) / total, 21.0)
	var x := (WIDTH - total * wide) / 2.0
	var svg := ""
	var color := COLORS[(number * 2 + _random.randi() % 2) % COLORS.size()]
	for letter in text:
		var tilt := _random.randf_range(-1.6, 1.6)
		var y := top + _random.randf_range(-8.0, 8.0)
		# Written twice, like a person who wants it to be seen.
		for i in 2:
			var moved := Vector2(_random.randf_range(-3.0, 3.0), _random.randf_range(-3.0, 3.0))
			svg += _path(_scaled(LETTERS[letter][1], Vector2(wide, LINE / 10.0), Vector2(x, y) + moved), color, STROKE - 6.0 * i,
					"", "rotate(%f %f %f)" % [tilt, x, y])
		x += (LETTERS[letter][0] + SPACE) * wide
	return svg


func _path(d: String, stroke: String, width: float, fill := "", transform := "") -> String:
	return "" if d == "" else "<path d='%s' stroke='%s' stroke-width='%.1f'%s%s/>" % [d, stroke, width,
			" fill='%s' fill-opacity='0.6'" % fill if fill != "" else "", " transform='%s'" % transform if transform != "" else ""]


## Stretches and moves all points of a path. It may hold only M, L and C.
func _scaled(d: String, by: Vector2, to: Vector2) -> String:
	var result := ""
	var is_x := true
	for word in d.split(" ", false):
		var command := word[0] if word[0] in "MLC" else ""
		var number := float(word.trim_prefix(command))
		result += "%s%.1f " % [command, number * (by.x if is_x else by.y) + (to.x if is_x else to.y)]
		is_x = not is_x
	return result


func _drawing(kind: String, top: float) -> String:
	var middle := Vector2(WIDTH / 2.0, top + DRAWING / 2.0)
	match kind:
		"flowers":
			return _flower(Vector2(210, top + 165), 125.0, COLORS[2], COLORS[1]) \
					+ _flower(Vector2(512, top + 150), 142.0, WHITE, COLORS[1]) \
					+ _flower(Vector2(814, top + 165), 125.0, COLORS[3], COLORS[5])
		"sun":
			var svg := _ellipse(middle, Vector2(125, 135), COLORS[1], COLORS[1])
			for i in 12:
				var out := Vector2.from_angle(TAU * i / 12.0)
				svg += _path(_line_to(middle + out * Vector2(165, 175), middle + out * Vector2(225 + 25 * (i % 2), 215 + 25 * (i % 2))), COLORS[5], STROKE)
			svg += _ellipse(middle + Vector2(-42, -30), Vector2(6, 14), WHITE, WHITE) + _ellipse(middle + Vector2(42, -30), Vector2(6, 14), WHITE, WHITE)
			return svg + _path("M%f %f Q%f %f %f %f" % [middle.x - 62, middle.y + 32, middle.x, middle.y + 105, middle.x + 62, middle.y + 32], WHITE, 15.0)
		"heart":
			var d := "M0 9.6 C-2 7.6 -5 5.6 -5 2.9 C-5 -0.6 -1 -0.8 0 2.4 C1 -0.8 5 -0.6 5 2.9 C5 5.6 2 7.6 0 9.6"
			return _path(_scaled(d, Vector2(46, 46), Vector2(middle.x, top + 30)), COLORS[2], STROKE, COLORS[2]) \
					+ _flower(Vector2(140, top + 190), 88.0, WHITE, COLORS[1]) + _flower(Vector2(884, top + 190), 88.0, COLORS[1], COLORS[5])
		"mountain":
			var svg := _path("M90 %f L370 %f L520 %f L690 %f L940 %f" % [top + 470, top + 150, top + 330, top + 95, top + 470], COLORS[3], STROKE, COLORS[3])
			svg += _path("M615 %f L660 %f L700 %f L740 %f L775 %f" % [top + 200, top + 235, top + 195, top + 240, top + 215], WHITE, 16.0)
			svg += _path("M690 %f L690 %f" % [top + 95, top + 5], WHITE, 15.0)
			svg += _path("M690 %f L790 %f L690 %f" % [top + 5, top + 32, top + 62], COLORS[5], 13.0, COLORS[5])
			return svg + _ellipse(Vector2(190, top + 90), Vector2(62, 68), COLORS[1], COLORS[1])
		"bike":
			var back := Vector2(270, top + 330)
			var front := Vector2(754, top + 330)
			var pedals := Vector2(480, top + 340)
			var saddle := Vector2(410, top + 120)
			var head := Vector2(676, top + 125)
			var svg := _ellipse(back, Vector2(150, 150), WHITE) + _ellipse(front, Vector2(150, 150), WHITE)
			for i in 6:
				var out := Vector2.from_angle(PI * i / 6.0 + 0.2) * 138.0
				svg += _path(_line_to(back - out, back + out), COLORS[3], 7.0) + _path(_line_to(front - out, front + out), COLORS[3], 7.0)
			for bar: Array in [[back, pedals], [back, saddle], [saddle, pedals], [saddle, head], [pedals, head], [head, front], [head, head + Vector2(-14, -60)],
					[head + Vector2(-14, -60), head + Vector2(62, -66)], [saddle, saddle + Vector2(-12, -45)]]:
				svg += _path(_line_to(bar[0], bar[1]), COLORS[5], STROKE)
			return svg + _path(_line_to(saddle + Vector2(-60, -48), saddle + Vector2(36, -48)), COLORS[1], STROKE)
	push_error("Unknown drawing " + kind)
	return ""


func _flower(head: Vector2, radius: float, petals: String, heart: String) -> String:
	var foot := head + Vector2(_random.randf_range(-20, 20), radius + 190.0)
	var svg := _path("M%f %f Q%f %f %f %f" % [head.x, head.y + 0.4 * radius, head.x + 26, head.y + radius + 70, foot.x, foot.y], COLORS[4], 17.0)
	for side: float in [-1.0, 1.0]:
		var from := head.lerp(foot, 0.8)
		var tip := from + Vector2(side * 0.68 * radius, -75)
		svg += _path("M%f %f Q%f %f %f %f Q%f %f %f %f" % [from.x, from.y, from.x + side * 10, tip.y - 8, tip.x, tip.y,
				tip.x - side * 5, from.y, from.x, from.y], COLORS[4], 11.0, COLORS[4])
	var count := 7
	var turn := _random.randf()
	for i in count:
		var angle := TAU * (i + turn) / count
		var middle := head + Vector2.from_angle(angle) * radius * 0.62
		svg += "<g transform='rotate(%f %f %f)'>%s</g>" % [rad_to_deg(angle), middle.x, middle.y, _ellipse(middle, Vector2(0.40, 0.23) * radius, petals, petals, 12.0)]
	return svg + _ellipse(head, Vector2(0.25, 0.25) * radius, heart, heart, 12.0)


func _ellipse(middle: Vector2, radii: Vector2, stroke: String, fill := "none", width := 18.0) -> String:
	return "<ellipse cx='%f' cy='%f' rx='%f' ry='%f' stroke='%s' stroke-width='%f' fill='%s' fill-opacity='0.6'/>" % [
			middle.x, middle.y, radii.x, radii.y, stroke, width, fill]


func _line_to(from: Vector2, to: Vector2) -> String:
	return "M%f %f L%f %f" % [from.x, from.y, to.x, to.y]


## Uneven pressure. The shader leaves chalk out where the asphalt is low.
func _wear(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a > 0.0:
				color.a *= clampf(0.93 + 0.35 * _streaks.get_noise_2d(x + 0.6 * y, 1.6 * y - x), 0.0, 1.0)
				image.set_pixel(x, y, color)
