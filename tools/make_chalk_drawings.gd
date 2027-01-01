extends SceneTree
## Draws the small pictures of ChalkDrawings, all in one file: textures/chalk/drawings.png. They are
## our own, in pastel colors, with bent lines and scribbled areas as if children made them.
## godot --headless --path <project> --script res://tools/make_chalk_drawings.gd

const CELL := 512            # pixels, for ChalkDrawings.WIDTH metres; a drawing is 100 x 100 units
const LINE := 3.6            # units
const BEND := 6.0            # pixels
const SCRIBBLE := 19.0       # pixels between the strokes in a filled area
const P := "#ffacc8"
const O := "#ffc294"
const Y := "#ffec94"
const G := "#a9e8b0"
const B := "#9fd9f8"
const V := "#cdb8f7"
const W := "#fbf9f2"

var _areas := ""
var _lines := ""
var _bend := FastNoiseLite.new()
var _pressure := FastNoiseLite.new()
var _layers: Array[Image] = []   # areas and lines of each drawing
var _done: Array[Image] = []


func _initialize() -> void:
	_bend.frequency = 0.011
	_bend.fractal_type = FastNoiseLite.FRACTAL_NONE  # soft bends, no ragged edges
	_pressure.frequency = 0.05
	for title in ChalkDrawings.NAMES:
		_areas = ""
		_lines = ""
		call("_" + title)
		for shapes: String in [_areas, _lines]:
			var image := Image.new()
			if image.load_svg_from_string(("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 100 100' " % [CELL, CELL]) \
					+ "fill='none' stroke-linecap='round' stroke-linejoin='round'>" + shapes + "</svg>") != OK:
				push_error("Cannot draw " + title)
			image.convert(Image.FORMAT_RGBA8)
			_layers.append(image)
	_done.resize(ChalkDrawings.NAMES.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_draw_by_hand, _done.size()))
	var rows := ceili(float(_done.size()) / ChalkDrawings.COLUMNS)
	var all := Image.create_empty(CELL * ChalkDrawings.COLUMNS, CELL * rows, false, Image.FORMAT_RGBA8)
	for i in _done.size():
		@warning_ignore("integer_division")
		all.blit_rect(_done[i], Rect2i(0, 0, CELL, CELL), Vector2i(i % ChalkDrawings.COLUMNS, i / ChalkDrawings.COLUMNS) * CELL)
	all.save_png("res://textures/chalk/drawings.png")
	quit()


## Bends everything a little, scribbles the areas and puts the lines on top.
func _draw_by_hand(number: int) -> void:
	var areas := _layers[2 * number]
	var lines := _layers[2 * number + 1]
	var image := Image.create_empty(CELL, CELL, false, Image.FORMAT_RGBA8)
	var turn := 0.6 + 0.5 * sin(number * 2.4)
	var across := Vector2.from_angle(turn)
	var from := number * 1000.0
	for y in CELL:
		for x in CELL:
			var bend := Vector2(_bend.get_noise_2d(from + x, y), _bend.get_noise_2d(from + x, y + 5000.0)) * 2.0 * BEND
			var at := Vector2i((Vector2(x, y) + bend).round()).clampi(0, CELL - 1)
			var area := areas.get_pixelv(at)
			var line := lines.get_pixelv(at)
			if area.a + line.a <= 0.0:
				continue
			var pressure := _pressure.get_noise_2d(from + x + 0.6 * y, 1.6 * y - x)
			line.a *= clampf(0.95 + 0.35 * pressure, 0.0, 1.0)
			var stroke := sin(TAU * Vector2(x, y).dot(across) / SCRIBBLE + 3.0 * _bend.get_noise_2d(from + 2.0 * x, 2.0 * y + 9000.0))
			area.a *= clampf(0.80 + 0.17 * stroke + 0.35 * pressure, 0.0, 1.0)
			image.set_pixel(x, y, area.blend(line))
	_done[number] = image


## An outline, and an area if `fill` is not empty.
func _shape(d: String, stroke: String, fill := "", width := LINE) -> void:
	if fill != "":
		_areas += "<path d='%s' fill='%s'/>" % [d, fill]
	if stroke != "":
		_lines += "<path d='%s' stroke='%s' stroke-width='%.2f'/>" % [d, stroke, width]


func _oval(x: float, y: float, rx: float, ry: float, stroke: String, fill := "", width := LINE) -> void:
	_shape("M%.2f %.2f A%.2f %.2f 0 1 1 %.2f %.2f A%.2f %.2f 0 1 1 %.2f %.2f Z" % [x - rx, y, rx, ry, x + rx, y, rx, ry, x - rx, y], stroke, fill, width)


func _dot(x: float, y: float, radius: float, color: String) -> void:
	_lines += "<circle cx='%.2f' cy='%.2f' r='%.2f' fill='%s'/>" % [x, y, radius, color]


## Petals around a point: ovals that point outward.
func _petals(x: float, y: float, count: int, out: float, along: float, across: float, stroke: String, fill: String) -> void:
	for i in count:
		var place := "transform='rotate(%.1f %.2f %.2f)' cx='%.2f' cy='%.2f' rx='%.2f' ry='%.2f'" % [360.0 * (i + 0.25) / count, x, y, x + out, y, along, across]
		_areas += "<ellipse %s fill='%s'/>" % [place, fill]
		_lines += "<ellipse %s stroke='%s' stroke-width='2.8'/>" % [place, stroke]


func _rays(x: float, y: float, count: int, from: float, to: float, color: String) -> void:
	for i in count:
		var out := Vector2.from_angle(TAU * i / count)
		var far := to if i % 2 == 0 else 0.5 * (from + to) + 1.0
		_shape("M%.2f %.2f L%.2f %.2f" % [x + out.x * from, y + out.y * from, x + out.x * far, y + out.y * far], color)


func _face(x: float, y: float, size: float, color := W) -> void:
	_dot(x - 0.42 * size, y - 0.2 * size, 0.13 * size, color)
	_dot(x + 0.42 * size, y - 0.2 * size, 0.13 * size, color)
	_shape("M%.2f %.2f Q%.2f %.2f %.2f %.2f" % [x - 0.5 * size, y + 0.25 * size, x, y + 0.95 * size, x + 0.5 * size, y + 0.25 * size], color, "", 2.8)


func _grass(from: float, to: float, y: float) -> void:
	var d := "M%.1f %.1f" % [from, y]
	var x := from
	while x < to:
		d += " L%.1f %.1f L%.1f %.1f" % [x + 2.5, y - 7.0, x + 5.0, y]
		x += 5.0
	_shape(d, G, "", 2.6)


func _flower() -> void:
	_shape("M50 40 Q53 66 49 93", G, "", 4.2)
	_shape("M50 80 Q33 80 28 64 Q45 64 50 80 Z", G, G)
	_shape("M50 74 Q66 73 72 58 Q55 58 50 74 Z", G, G)
	_petals(50, 32, 6, 16.5, 10.5, 8.0, W, P)
	_oval(50, 32, 7.5, 7.5, O, Y)


func _hot_air_balloon() -> void:
	_shape("M50 6 C20 6 13 31 22 46 C28 56 37 62 41 71 L59 71 C63 62 72 56 78 46 C87 31 80 6 50 6 Z", W, B)
	_shape("M50 6 C35 12 34 48 45 71 L55 71 C66 48 65 12 50 6 Z", W, P)
	_shape("M19 34 Q50 45 81 34", Y, "", 5.0)
	_shape("M42 71 L43 81 M58 71 L57 81", W, "", 2.4)
	_shape("M40 81 L60 81 L58 94 L42 94 Z", O, O)


func _cupcake() -> void:
	_shape("M27 58 L73 58 L66 93 L34 93 Z", W, B)
	_shape("M39 59 L42 92 M50 59 L50 92 M61 59 L58 92", W, "", 2.6)
	_shape("M23 58 C11 52 17 39 27 41 C23 28 37 23 42 29 C43 17 58 17 60 29 C68 24 77 31 73 41 C84 40 88 52 77 58 Z", W, P)
	_oval(50, 13, 6.5, 6.5, O, O)
	_shape("M51 8 Q53 3 59 4", G, "", 2.6)
	for at: Vector2 in [Vector2(33, 49), Vector2(45, 40), Vector2(56, 50), Vector2(66, 44), Vector2(52, 29)]:
		_shape("M%.1f %.1f l4 -2.5" % [at.x, at.y], Y, "", 3.2)


func _bike() -> void:
	for x: float in [25.0, 75.0]:
		_oval(x, 65, 18, 18, W)
		_shape("M%.1f 48 L%.1f 82 M%.1f 65 L%.1f 65" % [x, x, x - 17, x + 17], V, "", 1.8)
	_shape("M25 65 L40 38 L68 38 L49 66 Z M40 38 L49 66", P, "", 4.2)
	_shape("M75 65 L66 29 L76 26", P, "", 4.2)
	_shape("M40 38 L38 31 M31 30 L45 30", Y, "", 4.6)
	_shape("M49 66 L55 74 M51 75 L59 74", Y, "", 3.0)
	_shape("M62 40 L78 40 L76 51 L64 51 Z", O, O, 2.6)
	_oval(66, 34, 3.4, 3.4, W, Y, 2.0)
	_oval(73, 34, 3.4, 3.4, W, P, 2.0)


func _sunflower() -> void:
	_shape("M50 45 Q47 70 51 94", G, "", 4.6)
	_shape("M50 84 Q30 84 22 66 Q43 64 50 84 Z", G, G)
	_shape("M50 78 Q69 78 78 60 Q58 58 50 78 Z", G, G)
	_petals(50, 33, 13, 20.0, 8.0, 4.6, Y, Y)
	_oval(50, 33, 12.5, 12.5, O, O)
	_shape("M43 29 L57 37 M43 37 L57 29 M50 25 L50 41", W, "", 1.9)


func _rainbow() -> void:
	var colors: Array[String] = [P, O, Y, G, B, V]
	for i in colors.size():
		var r := 40.0 - 5.2 * i
		_shape("M%.1f 70 A%.1f %.1f 0 0 1 %.1f 70" % [50 - r, r, r * 1.2, 50 + r], colors[i], "", 4.7)
	for x: float in [21.0, 79.0]:
		_shape("M%.1f 83 C%.1f 84 %.1f 71 %.1f 72 C%.1f 61 %.1f 61 %.1f 70 C%.1f 70 %.1f 83 %.1f 83 Z" % [x - 10, x - 20, x - 17, x - 9, x - 6, x + 5, x + 7, x + 18, x + 18, x + 10], W, W)


func _cat() -> void:
	_shape("M68 86 C88 88 92 70 82 62", O, "", 5.0)
	_shape("M36 52 C26 68 26 92 34 92 L66 92 C74 92 74 68 64 52 Z", W, O)
	_shape("M29 28 L29 8 L42 16 Q50 14 58 16 L71 8 L71 28 C75 46 63 56 50 56 C37 56 25 46 29 28 Z", W, O)
	_dot(41, 32, 2.8, G)
	_dot(59, 32, 2.8, G)
	_shape("M47 39 L53 39 L50 42 Z M50 42 Q46 49 42 45 M50 42 Q54 49 58 45", P, P, 2.4)
	_shape("M33 40 L15 37 M33 44 L16 47 M67 40 L85 37 M67 44 L84 47", W, "", 1.9)
	_shape("M43 92 L43 80 M57 92 L57 80", W, "", 2.4)


func _ice_cream() -> void:
	_shape("M32 48 L50 95 L68 48 Z", O, O)
	_shape("M38 63 L60 50 M43 77 L66 55 M62 63 L40 50 M57 77 L34 55", W, "", 1.8)
	_shape("M27 48 C22 36 30 29 38 30 L62 30 C70 29 78 36 73 48 Q66 55 61 48 Q55 56 50 49 Q44 56 39 49 Q33 55 27 48 Z", W, P)
	_shape("M33 30 C30 16 40 10 50 10 C60 10 70 16 67 30 Q61 35 56 30 Q50 36 44 30 Q38 35 33 30 Z", W, G)
	_dot(50, 7, 4.2, Y)


func _butterfly() -> void:
	for side: float in [-1.0, 1.0]:
		var x := func(from_middle: float) -> float: return 50.0 + side * from_middle
		_shape("M%.1f 48 C%.1f 10 %.1f 8 %.1f 24 C%.1f 42 %.1f 50 %.1f 50 Z" % [x.call(3), x.call(16), x.call(42), x.call(42), x.call(42), x.call(24), x.call(3)], W, V)
		_shape("M%.1f 52 C%.1f 50 %.1f 60 %.1f 72 C%.1f 88 %.1f 88 %.1f 60 Z" % [x.call(3), x.call(26), x.call(38), x.call(33), x.call(26), x.call(10), x.call(3)], W, P)
		_oval(x.call(27), 29, 6, 6, Y, Y, 2.4)
		_oval(x.call(21), 68, 4.5, 4.5, B, B, 2.4)
		_shape("M%.1f 34 Q%.1f 20 %.1f 14" % [x.call(1), x.call(3), x.call(11)], W, "", 2.0)
	_shape("M50 36 L50 72", O, "", 6.0)


func _house() -> void:
	_shape("M66 26 L66 12 L75 12 L75 36", W, O)
	_shape("M70 8 Q66 4 72 3 Q79 3 76 -1", W, "", 2.0)
	_shape("M23 46 L77 46 L77 90 L23 90 Z", W, Y)
	_shape("M14 47 L50 15 L86 47 Z", W, P)
	_shape("M43 90 L43 67 Q50 58 57 67 L57 90 Z", W, B)
	_dot(54, 78, 1.7, Y)
	for x: float in [27.0, 62.0]:
		_shape("M%.1f 55 h11 v11 h-11 Z m5.5 0 v11 m-5.5 -5.5 h11" % x, B, "", 2.4)
	_grass(6, 22, 91)
	_grass(78, 93, 91)


func _sun() -> void:
	_rays(50, 50, 14, 29, 44, O)
	_oval(50, 50, 23, 23, Y, Y)
	_face(50, 49, 18)
	_dot(35.5, 55, 2.8, P)
	_dot(64.5, 55, 2.8, P)


func _snail() -> void:
	_shape("M8 84 C30 88 60 86 76 84 C90 82 92 62 85 52 C78 46 70 52 71 62 C70 74 60 72 50 72 L22 76 Z", G, G)
	_oval(41, 51, 27, 26, W, P)
	_shape("M41 52 C45 47 51 53 46 59 C38 66 27 58 30 47 C34 34 53 34 58 48 C61 60 54 69 45 71", W, "", 3.0)
	_shape("M80 50 L76 34 M86 52 L92 37", G, "", 2.6)
	_dot(76, 33, 2.8, Y)
	_dot(92, 36, 2.8, Y)
	_dot(82, 59, 1.7, W)
	_shape("M79 67 Q84 70 87 65", W, "", 2.0)


func _strawberry() -> void:
	_shape("M50 28 C30 14 12 28 17 48 C22 70 40 88 50 93 C60 88 78 70 83 48 C88 28 70 14 50 28 Z", W, P)
	_shape("M50 28 L30 32 L36 22 L22 15 L42 15 L50 6 L58 15 L78 15 L64 22 L70 32 Z", G, G)
	for at: Vector2 in [Vector2(32, 44), Vector2(50, 42), Vector2(68, 44), Vector2(40, 57), Vector2(60, 57), Vector2(50, 71)]:
		_shape("M%.1f %.1f l0 4" % [at.x, at.y], Y, "", 3.2)


func _kite() -> void:
	_shape("M56 6 L82 34 L48 66 L28 28 Z", W, "")
	_shape("M56 6 L82 34 L53 32 Z", "", B)
	_shape("M82 34 L48 66 L53 32 Z", "", Y)
	_shape("M48 66 L28 28 L53 32 Z", "", P)
	_shape("M28 28 L56 6 L53 32 Z", "", G)
	_shape("M56 6 L48 66 M28 28 L82 34", W, "", 2.6)
	_shape("M48 66 C40 74 58 80 46 86 C36 91 30 86 22 94", W, "", 2.4)
	for at: Vector2 in [Vector2(49, 75), Vector2(42, 88)]:
		_shape("M%.1f %.1f l-8 -4 l0 8 l16 -8 l0 8 Z" % [at.x, at.y], O, O, 2.4)


func _whale() -> void:
	_shape("M10 58 C12 34 40 30 58 44 C66 52 74 54 80 44 C70 40 68 30 72 24 C78 24 82 28 84 34 C86 28 92 26 96 28 C96 38 92 42 88 45 C90 72 66 84 44 84 C22 84 8 76 10 58 Z", W, B)
	_shape("M13 66 C28 74 46 70 54 62", W, "", 2.6)
	_dot(25, 54, 2.6, W)
	_shape("M34 32 L34 22 M34 22 C34 10 22 10 20 18 M34 22 C34 10 46 10 48 18", V, "", 3.4)
	_shape("M6 94 q7 -7 14 0 t14 0 t14 0 t14 0 t14 0 t14 0", G, "", 3.0)


func _tulips() -> void:
	var colors: Array[String] = [P, Y, V]
	for i in 3:
		var x := 22.0 + 28.0 * i
		var y := 30.0 - 9.0 * (i % 2)
		_shape("M%.1f %.1f L%.1f 92" % [x, y + 14, 0.7 * x + 15], G, "", 3.8)
		_shape("M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f L%.1f %.1f L%.1f %.1f L%.1f %.1f Z" % [x - 10, y - 14,
				x - 14, y + 4, x - 8, y + 15, x, y + 15, x + 8, y + 15, x + 14, y + 4, x + 10, y - 14, x + 5, y - 5, x, y - 15, x - 5, y - 5], W, colors[i], 3.0)
		_shape("M%.1f 90 Q%.1f 78 %.1f 60 Q%.1f 74 %.1f 90 Z" % [0.7 * x + 15, x - 12, x - 10, x + 2, 0.7 * x + 15], G, G, 2.6)


func _smile() -> void:
	_oval(50, 50, 38, 38, Y, Y, 4.4)
	_oval(37, 40, 3.6, 6.0, W, W)
	_oval(63, 40, 3.6, 6.0, W, W)
	_shape("M29 57 Q50 84 71 57", W, "", 4.6)
	_oval(24, 54, 4.5, 3.5, P, P, 2.0)
	_oval(76, 54, 4.5, 3.5, P, P, 2.0)


func _ladybug() -> void:
	_shape("M22 44 L10 36 M19 58 L6 58 M23 72 L11 80 M78 44 L90 36 M81 58 L94 58 M77 72 L89 80", W, "", 2.8)
	_shape("M34 28 C34 12 66 12 66 28 Z", W, V)
	_shape("M42 16 Q38 8 32 7 M58 16 Q62 8 68 7", W, "", 2.4)
	_oval(50, 58, 31, 32, W, P)
	_shape("M50 27 L50 90", W, "", 2.8)
	for at: Vector2 in [Vector2(35, 45), Vector2(65, 45), Vector2(32, 64), Vector2(68, 64), Vector2(41, 78), Vector2(59, 78)]:
		_dot(at.x, at.y, 4.6, W)
	_dot(43, 22, 1.9, W)
	_dot(57, 22, 1.9, W)


func _boat() -> void:
	_shape("M14 66 L86 66 L74 84 L26 84 Z", W, O)
	_shape("M48 66 L48 10", W, "", 3.4)
	_shape("M44 16 L44 58 L16 58 Z", W, P)
	_shape("M52 10 L52 58 L84 58 Z", W, Y)
	_shape("M6 92 q7 -7 14 0 t14 0 t14 0 t14 0 t14 0 t14 0", B, "", 3.4)
	_shape("M70 16 q4 -5 7 0 q4 -5 7 0", W, "", 2.2)


func _heart() -> void:
	_shape("M50 88 C36 74 10 58 10 35 C10 12 40 8 50 32 C60 8 90 12 90 35 C90 58 64 74 50 88 Z", W, P, 4.2)
	_shape("M50 71 C42 63 27 54 27 41 C27 28 44 28 50 42 C56 28 73 28 73 41 C73 54 58 63 50 71 Z", Y, "", 3.2)


func _tree() -> void:
	_shape("M44 92 Q47 76 44 60 L57 60 Q54 76 58 92 Z", O, O)
	_shape("M30 64 C14 66 8 48 20 41 C14 26 30 16 39 22 C44 6 66 8 67 22 C82 20 88 36 79 43 C92 52 82 68 69 63 C60 72 40 72 30 64 Z", W, G)
	for at: Vector2 in [Vector2(32, 34), Vector2(52, 28), Vector2(68, 38), Vector2(28, 53), Vector2(49, 50), Vector2(68, 54)]:
		_oval(at.x, at.y, 3.4, 3.4, P, P, 2.4)
	_grass(16, 40, 93)
	_grass(62, 84, 93)


func _duck() -> void:
	_shape("M8 52 C20 60 34 58 44 52 C50 48 50 42 48 36 C44 18 74 14 76 32 C77 42 70 46 72 54 C76 78 58 84 40 82 C18 80 10 68 8 52 Z", W, Y)
	_shape("M76 28 L93 33 L76 39 Z", O, O)
	_shape("M28 64 C36 58 50 58 56 62 C52 74 34 74 28 64 Z", W, O, 2.8)
	_dot(65, 29, 2.5, V)
	_shape("M6 91 q7 -7 14 0 t14 0 t14 0 t14 0 t14 0 t14 0", B, "", 3.4)


func _mushroom() -> void:
	_shape("M39 52 C41 68 34 90 40 91 L62 91 C67 90 59 68 61 52 Z", W, Y)
	_shape("M10 52 C10 0 90 0 90 52 C70 60 30 60 10 52 Z", W, P)
	for at: Vector3 in [Vector3(31, 38, 6.5), Vector3(53, 26, 7.5), Vector3(72, 41, 6), Vector3(50, 47, 4)]:
		_oval(at.x, at.y, at.z, at.z, W, W, 2.0)
	_grass(14, 36, 92)
	_grass(66, 86, 92)


func _star() -> void:
	var d := ""
	for i in 10:
		var at := Vector2(50, 50) + Vector2.from_angle(TAU * i / 10.0 - PI / 2.0) * (41.0 if i % 2 == 0 else 19.0)
		d += "%s%.1f %.1f " % ["M" if i == 0 else "L", at.x, at.y]
	_shape(d + "Z", W, Y, 4.0)
	_face(50, 50, 15, O)
	for at: Vector3 in [Vector3(15, 17, 0), Vector3(85, 18, 1), Vector3(12, 73, 2), Vector3(88, 72, 3)]:
		_shape("M%.1f %.1f l0 10 m-5 -5 l10 0" % [at.x, at.y - 5], [P, B, G, V][int(at.z)], "", 3.0)


func _umbrella() -> void:
	_shape("M10 50 C12 4 88 4 90 50 Q82 42 74 50 Q66 42 58 50 Q50 42 42 50 Q34 42 26 50 Q18 42 10 50 Z", W, V)
	_shape("M42 50 C42 30 46 20 50 15 C54 20 58 30 58 50 Q50 42 42 50 Z", W, P, 2.8)
	_shape("M50 15 L50 9 M50 48 L50 84 C50 95 36 95 36 85", O, "", 4.0)
	for at: Vector2 in [Vector2(20, 62), Vector2(30, 76), Vector2(70, 64), Vector2(82, 74), Vector2(66, 82)]:
		_shape("M%.1f %.1f l-2 7" % [at.x, at.y], B, "", 3.4)


func _bee() -> void:
	_oval(42, 27, 10, 17, W, B)
	_oval(60, 27, 10, 17, W, B)
	_oval(50, 54, 29, 18, W, Y)
	_shape("M44 37 Q39 54 44 71 M57 37 Q52 54 57 71 M69 42 Q65 54 69 66", O, "", 5.0)
	_dot(31, 50, 2.4, W)
	_shape("M27 58 Q31 63 36 59", W, "", 2.2)
	_shape("M28 40 Q22 32 16 33 M33 37 Q30 27 24 25", W, "", 2.2)
	_shape("M82 58 q5 2 6 7 M87 72 q-3 6 -9 7 M71 81 q-7 1 -11 6 M52 92 q-7 2 -13 -1", V, "", 2.6)


func _apple() -> void:
	_shape("M50 30 C38 18 12 22 14 50 C16 76 36 94 50 88 C64 94 84 76 86 50 C88 22 62 18 50 30 Z", W, G)
	_shape("M50 30 Q49 18 55 9", O, "", 4.4)
	_shape("M55 20 Q64 4 82 10 Q76 25 55 20 Z", G, G)
	_face(50, 57, 22)


func _fish() -> void:
	_shape("M10 52 C24 26 54 26 70 50 L92 32 C88 46 88 60 92 74 L70 54 C54 80 24 78 10 52 Z", W, O)
	_shape("M34 36 Q46 52 34 69", W, "", 2.8)
	_shape("M46 42 q5 5 0 10 q5 5 0 10 M57 44 q4 4 0 8 q4 4 0 8", Y, "", 2.6)
	_oval(24, 47, 3.0, 3.0, W, W, 2.0)
	_shape("M40 32 Q50 18 60 38", P, P)
	_oval(12, 32, 3.4, 3.4, B, "", 2.4)
	_oval(18, 20, 4.6, 4.6, B, "", 2.4)
	_oval(9, 12, 2.6, 2.6, B, "", 2.4)


func _hopscotch() -> void:
	var boxes: Array[Array] = [[39, 77, P, "M50 82 l0 9"], [28, 59, Y, "M36 65 q6 -4 5 1 l-5 6 l6 0"], [50, 59, B, "M58 64 l6 0 l-3 3 q5 1 1 5 l-4 0"],
			[39, 41, G, "M51 54 l0 -9 l-5 6 l7 0"], [28, 23, V, "M42 28 l-5 0 l0 4 q6 -1 5 3 l-5 2"], [50, 23, O, "M63 27 q-6 2 -5 7 q3 5 5 0 q-1 -4 -5 -1"]]
	for box in boxes:
		_shape("M%d %d h22 v18 h-22 Z" % [box[0], box[1]], W, box[2], 2.8)
		_shape(box[3], W, "", 2.4)
	_shape("M35 23 C35 2 65 2 65 23 Z", W, P, 2.8)
	_shape("M50 19 C46 15 43 13 44 11 C46 8 49 10 50 12 C51 10 54 8 56 11 C57 13 54 15 50 19 Z", W, W, 1.6)


func _cloud() -> void:
	_shape("M26 58 C8 58 8 36 24 37 C24 18 48 14 54 27 C66 18 80 28 76 40 C94 40 92 58 76 58 Z", W, B)
	_face(50, 43, 14)
	var colors: Array[String] = [P, Y, G, V, O]
	for i in 5:
		_shape("M%.1f %.1f l-3 10" % [26.0 + 12.5 * i, 68.0 + 9.0 * (i % 2)], colors[i], "", 4.0)


func _starfish() -> void:
	# Five round arms: a smooth line through the tips and the corners between them.
	var d := ""
	for i in 5:
		var tip := Vector2(50, 51) + Vector2.from_angle(TAU * i / 5.0 - PI / 2.0) * 45.0
		var side := Vector2.from_angle(TAU * i / 5.0) * 8.5
		var from := Vector2(50, 51) + Vector2.from_angle(TAU * (i - 0.5) / 5.0 - PI / 2.0) * 19.0
		var to := Vector2(50, 51) + Vector2.from_angle(TAU * (i + 0.5) / 5.0 - PI / 2.0) * 19.0
		if i == 0:
			d = "M%.2f %.2f" % [from.x, from.y]
		d += " Q%.2f %.2f %.2f %.2f Q%.2f %.2f %.2f %.2f Q%.2f %.2f %.2f %.2f" % [
				tip.x - side.x - (tip.x - 50) * 0.32, tip.y - side.y - (tip.y - 51) * 0.32, tip.x - side.x * 0.75, tip.y - side.y * 0.75,
				tip.x + (tip.x - 50) * 0.12, tip.y + (tip.y - 51) * 0.12, tip.x + side.x * 0.75, tip.y + side.y * 0.75,
				tip.x + side.x - (tip.x - 50) * 0.32, tip.y + side.y - (tip.y - 51) * 0.32, to.x, to.y]
	_shape(d + " Z", W, O)
	for i in 5:
		var out := Vector2.from_angle(TAU * i / 5.0 - PI / 2.0)
		for far: float in [25.0, 34.0]:
			_dot(50 + out.x * far, 51 + out.y * far, 2.2 if far < 30.0 else 1.7, Y)
	_face(50, 50, 15)


func _octopus() -> void:
	# Four arms to each side that roll up at their ends, and a large head.
	for side: float in [-1.0, 1.0]:
		for arm: Array in [[13.0, 52.0, 40.0, 50.0, 43.0, 36.0, 34.0, 34.0], [13.0, 58.0, 36.0, 68.0, 46.0, 66.0, 44.0, 56.0],
				[10.0, 62.0, 24.0, 84.0, 37.0, 88.0, 38.0, 77.0], [4.0, 64.0, 8.0, 88.0, 14.0, 98.0, 22.0, 91.0]]:
			_shape("M%.1f %.1f C%.1f %.1f %.1f %.1f %.1f %.1f" % [50 + side * arm[0], arm[1], 50 + side * arm[2], arm[3],
					50 + side * arm[4], arm[5], 50 + side * arm[6], arm[7]], V, "", 7.5)
			_dot(50 + side * (0.35 * arm[0] + 0.6 * arm[2]), 0.45 * arm[1] + 0.52 * arm[3], 1.5, W)
	_shape("M50 5 C24 5 22 30 31 44 C35 52 33 60 36 66 L64 66 C67 60 65 52 69 44 C78 30 76 5 50 5 Z", W, V)
	for eye: float in [41.0, 59.0]:
		_dot(eye, 38, 6.0, W)
		_dot(eye + 0.8, 39, 2.6, "#5d6f9c")
	_shape("M42 50 Q50 58 58 50", W, "", 2.8)
	_dot(33, 48, 2.6, P)
	_dot(67, 48, 2.6, P)


func _crab() -> void:
	for side: float in [-1.0, 1.0]:
		for leg: Array in [[62.0, 40.0, 60.0, 44.0, 72.0], [69.0, 36.0, 71.0, 39.0, 84.0], [74.0, 29.0, 80.0, 29.0, 93.0]]:
			_shape("M%.1f %.1f Q%.1f %.1f %.1f %.1f" % [50 + side * 24, leg[0], 50 + side * leg[1], leg[2], 50 + side * leg[3], leg[4]], O)
		_shape("M%.1f 54 Q%.1f 48 %.1f 35" % [50 + side * 24, 50 + side * 38, 50 + side * 36], O, "", 4.4)
		_shape("M%.1f 35 C%.1f 34 %.1f 14 %.1f 10 L%.1f 22 L%.1f 11 C%.1f 20 %.1f 32 %.1f 35 Z" % [50 + side * 36, 50 + side * 20, 50 + side * 22,
				50 + side * 32, 50 + side * 36, 50 + side * 42, 50 + side * 52, 50 + side * 47, 50 + side * 36], W, P)
		_shape("M%.1f 50 L%.1f 36" % [50 + side * 8, 50 + side * 9], O)
		_dot(50 + side * 9, 32, 5.4, W)
		_dot(50 + side * 8.4, 32.5, 2.3, "#5d6f9c")
	_oval(50, 64, 28, 17, W, P)
	_shape("M40 65 Q50 75 60 65", W, "", 2.8)


func _turtle() -> void:
	for side: float in [-1.0, 1.0]:
		_shape("M%.1f 38 C%.1f 20 %.1f 24 %.1f 44 C%.1f 44 %.1f 46 %.1f 50 Z" % [50 + side * 18, 50 + side * 34, 50 + side * 48, 50 + side * 46,
				50 + side * 38, 50 + side * 30, 50 + side * 24], W, G)
		_shape("M%.1f 73 C%.1f 78 %.1f 90 %.1f 92 C%.1f 92 %.1f 84 %.1f 80 Z" % [50 + side * 18, 50 + side * 30, 50 + side * 34, 50 + side * 28,
				50 + side * 20, 50 + side * 14, 50 + side * 11], W, G)
	_shape("M50 30 C36 24 38 4 50 4 C62 4 64 24 50 30 Z", W, G)
	_dot(45, 14, 2.2, "#5d6f9c")
	_dot(55, 14, 2.2, "#5d6f9c")
	_shape("M46 21 Q50 24 54 21", W, "", 2.2)
	_oval(50, 57, 25, 30, W, O)
	_shape("M50 43 L62 50 L62 64 L50 71 L38 64 L38 50 Z", Y, Y)
	_shape("M50 43 L50 28 M62 50 L72 42 M62 64 L72 73 M50 71 L50 86 M38 64 L28 73 M38 50 L28 42", W, "", 2.8)


func _jellyfish() -> void:
	for x: float in [24.0, 37.0, 50.0, 63.0, 76.0]:
		var low := 96.0 - 0.28 * absf(x - 50.0)
		_shape("M%.1f 47 Q%.1f 60 %.1f 68 T%.1f %.1f" % [x, x - 9, x, x, low], B if int(x) % 2 == 0 else P, "", 3.4)
	_shape("M12 48 C10 2 90 2 88 48 Q81 41 75 48 Q69 41 62 48 Q56 41 50 48 Q44 41 38 48 Q31 41 25 48 Q19 41 12 48 Z", W, B)
	_shape("M26 26 Q32 14 44 12", W, "", 3.0)
	_face(50, 31, 17)


func _palm_island() -> void:
	_shape("M4 82 Q14 75 24 82 T44 82 T64 82 T84 82 T97 82 M12 92 Q22 85 32 92 T52 92 T72 92 T90 92", B)
	_shape("M14 76 C26 56 74 56 86 76 Z", W, Y)
	_shape("M47 62 Q43 42 56 26", O, "", 6.5)
	for leaf: Array in [[20, 22, 36, 8], [26, 42, 34, 22], [46, 2, 54, 6], [92, 20, 78, 6], [88, 42, 82, 22]]:
		_shape("M56 26 Q%d %d %d %d" % [leaf[2], leaf[3], leaf[0], leaf[1]], G, "", 6.0)
	_dot(52, 30, 3.0, O)
	_dot(60, 30, 3.0, O)
	_shape("M68 62 L76 62 M72 62 L72 52 M64 53 Q72 42 80 53 Z", P, P, 2.8)
