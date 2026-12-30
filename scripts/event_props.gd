class_name EventProps
extends RefCounted
## Support tents with a table and drinks, and flags, in the colors of the game. No names on
## them. Built in code; the front faces -Z.

const TENT_SIZE := Vector2(3.2, 3.2)  # m
const EAVES := 2.25
const TOP := 3.35
const FLAG_HEIGHT := 3.6
const WHITE := Color("eceae2")
const TENT_COLORS: Array[Color] = [Color("0f8b8d"), Color("f07d2e"), WHITE]
const FLAG_COLORS: Array[Color] = [Color("0f8b8d"), Color("f2c14e"), Color("f07d2e")]
const PENNANT_COLORS: Array[Color] = [Color("e8333f"), Color("f2c14e"), Color("0f8b8d"), Color("f07d2e"), Color("8a3fc4"),
		Color("3fa34d"), Color("2f7fd6")]
const METAL := Color("a9adb0")
const WOOD := Color("8a6a45")

static var _cloth: ShaderMaterial


static func tent(number: int) -> ArrayMesh:
	var color := TENT_COLORS[number]
	var second := WHITE if color != WHITE else TENT_COLORS[0]
	var half := TENT_SIZE.x / 2.0
	var shape := LowPoly.new()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			shape.add_box(Vector3(0.05, EAVES + 0.5, 0.05), Vector3(x * (half - 0.05), EAVES / 2.0 - 0.25, z * (half - 0.05)), METAL)
	# Table with a cloth, a cool box, a crate and bottles.
	shape.add_box(Vector3(2.2, 0.72, 0.7), Vector3(-0.1, 0.38, -0.75), second)
	shape.add_box(Vector3(2.3, 0.04, 0.8), Vector3(-0.1, 0.76, -0.75), color.lightened(0.1))
	shape.add_box(Vector3(0.6, 0.38, 0.4), Vector3(0.95, 0.19, 0.55), Color("2f6fa8"))
	shape.add_box(Vector3(0.62, 0.08, 0.42), Vector3(0.95, 0.42, 0.55), WHITE)
	shape.add_box(Vector3(0.55, 0.3, 0.4), Vector3(-0.95, 0.15, 0.5), WOOD)
	for i in 7:
		var at := Vector3(-1.0 + 0.24 * i, 0.78, -0.72 - 0.12 * (i % 2))
		shape.add_cone(0.038, 0.034, 0.19, at, FLAG_COLORS[(i + number) % 3], 7)
		shape.add_cone(0.02, 0.012, 0.05, at + Vector3(0, 0.19, 0), WHITE, 6)
	var mesh := shape.commit()

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var peak := Vector3(0, TOP, 0)
	for i in 4:
		var a := Vector3(-half, EAVES, -half).rotated(Vector3.UP, -i * PI / 2.0)
		var b := Vector3(half, EAVES, -half).rotated(Vector3.UP, -i * PI / 2.0)
		# The cloth hangs a little between the poles and the peak.
		var am := a.lerp(peak, 0.5) - Vector3(0, 0.12, 0)
		var bm := b.lerp(peak, 0.5) - Vector3(0, 0.12, 0)
		var shade := color if i % 2 == 0 else color.lerp(second, 0.0)
		_sheet(st, [a, b, bm, am], shade)
		_sheet(st, [am, bm, peak], shade)
		var drop := Vector3(0, -0.28, 0)
		_sheet(st, [a + drop, b + drop, b, a], second)
	var back := half - 0.06
	_sheet(st, [Vector3(-back, 0.1, back), Vector3(back, 0.1, back), Vector3(back, EAVES, back), Vector3(-back, EAVES, back)], color.darkened(0.12))
	st.set_material(cloth())
	st.commit(mesh)
	return mesh


## A tall flag that is stiff along its pole.
static func flag(number: int) -> ArrayMesh:
	var mesh := LowPoly.new().add_cone(0.03, 0.018, FLAG_HEIGHT + 0.3, Vector3(0, -0.3, 0), METAL, 6).commit()
	var color := FLAG_COLORS[number]
	var stripe := WHITE if number != 1 else TENT_COLORS[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS := 7
	for i in ROWS:
		var low := lerpf(0.9, FLAG_HEIGHT, float(i) / ROWS)
		var high := lerpf(0.9, FLAG_HEIGHT, float(i + 1) / ROWS)
		var row_color := stripe if i in [1, 5] else color
		_sheet(st, [Vector3(0, low, 0), Vector3(_flag_width(low), low, 0), Vector3(_flag_width(high), high, 0),
				Vector3(0, high, 0)], row_color, true)
	st.set_material(cloth())
	st.commit(mesh)
	return mesh


## A string of small pennants across the road between two poles, in many colors.
static func garland(width: float, height: float) -> ArrayMesh:
	const PENNANTS := 22
	const SAG := 0.55  # m
	var shape := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		shape.add_cone(0.045, 0.035, height + 0.5, Vector3(side * width / 2.0, -0.4, 0), WHITE, 8)
		shape.add_ball(0.08, Vector3(side * width / 2.0, height + 0.13, 0), FLAG_COLORS[1])
	var string: Array[Vector3] = []
	for i in PENNANTS + 1:
		var across := 2.0 * i / PENNANTS - 1.0
		string.append(Vector3(across * width / 2.0, height - SAG * (1.0 - across * across), 0))
	for i in PENNANTS:
		shape.add_bar(string[i], string[i + 1], 0.012, WHITE)
	var mesh := shape.commit()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PENNANTS:
		var a := string[i].lerp(string[i + 1], 0.08)
		var b := string[i].lerp(string[i + 1], 0.92)
		var points: Array[Vector3] = [a, b, (a + b) / 2.0 + Vector3(0, -0.42, 0)]
		var normal := (points[2] - points[0]).cross(points[1] - points[0]).normalized()
		for k in 3:
			st.set_color(Color(PENNANT_COLORS[i % PENNANT_COLORS.size()].srgb_to_linear(), 1.0 if k == 2 else 0.0))
			st.set_normal(normal)
			st.add_vertex(points[k])
	st.set_material(cloth())
	st.commit(mesh)
	return mesh


static func _flag_width(y: float) -> float:
	var share := (y - 0.9) / (FLAG_HEIGHT - 0.9)
	return 0.78 * sqrt(maxf(0.02, 1.0 - share ** 4)) * lerpf(0.75, 1.0, share)


static func cloth() -> ShaderMaterial:
	if _cloth == null:
		_cloth = ShaderMaterial.new()
		_cloth.shader = preload("res://shaders/cloth.gdshader")
	return _cloth


## Vertex alpha: how freely the cloth moves in the wind.
static func _sheet(st: SurfaceTool, points: Array[Vector3], color: Color, is_flag := false) -> void:
	var normal := (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	for i: int in ([0, 1, 2, 0, 2, 3] if points.size() == 4 else [0, 1, 2]):
		st.set_color(Color(color.srgb_to_linear(), points[i].x if is_flag else 0.0))
		st.set_normal(normal)
		st.add_vertex(points[i])
