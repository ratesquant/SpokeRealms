class_name HudIcon
extends Control
## Small icon at the top of a hexagon on the ride HUD, drawn in code so it is sharp at any size.

enum Kind { POWER, HEART, STOPWATCH, CUP, GRADE, SPEED, DISTANCE, CADENCE, LAP, GHOST }

const SIZE := 15.0           # px, height
const EDGE := 0.8            # px, smooth line around the shapes

var _kind: Kind
var _color: Color
var _top: float


## top: px from the top of the hexagon.
func _init(kind: Kind, color: Color, top: float) -> void:
	_kind = kind
	_color = color
	_top = top
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	# All shapes fit in a box from -0.5 to 0.5.
	draw_set_transform(Vector2(size.x / 2.0, _top + SIZE / 2.0))
	match _kind:
		Kind.POWER:
			_shape([Vector2(0.12, -0.5), Vector2(-0.32, 0.08), Vector2(-0.04, 0.08),
					Vector2(-0.14, 0.5), Vector2(0.32, -0.12), Vector2(0.03, -0.12)])
		Kind.HEART:
			_shape(_heart())
		Kind.STOPWATCH:
			draw_arc(Vector2(0.0, 0.09) * SIZE, 0.35 * SIZE, 0.0, TAU, 32, _color, 1.8, true)
			_shape([Vector2(-0.13, -0.5), Vector2(0.13, -0.5), Vector2(0.13, -0.4), Vector2(-0.13, -0.4)])
			_line(Vector2(0.0, -0.42), Vector2(0.0, -0.26), 1.8)
			_line(Vector2(0.31, -0.31), Vector2(0.38, -0.24), 1.8)
			_line(Vector2(0.0, 0.1), Vector2(0.13, -0.07), 1.5)
		Kind.CUP:
			_shape([Vector2(-0.29, -0.48), Vector2(0.29, -0.48), Vector2(0.26, -0.15),
					Vector2(0.15, 0.05), Vector2(0.05, 0.12), Vector2(0.05, 0.32),
					Vector2(0.23, 0.36), Vector2(0.23, 0.48), Vector2(-0.23, 0.48),
					Vector2(-0.23, 0.36), Vector2(-0.05, 0.32), Vector2(-0.05, 0.12),
					Vector2(-0.15, 0.05), Vector2(-0.26, -0.15)])
			for side: float in [-1.0, 1.0]:  # handles
				draw_polyline(PackedVector2Array([Vector2(0.28 * side, -0.38) * SIZE,
						Vector2(0.47 * side, -0.38) * SIZE, Vector2(0.43 * side, -0.16) * SIZE,
						Vector2(0.22 * side, -0.04) * SIZE]), _color, 1.4, true)
		Kind.GRADE:  # a road going up
			_shape([Vector2(-0.62, 0.4), Vector2(0.62, 0.4), Vector2(0.62, -0.4)])
		Kind.SPEED:  # speedometer
			var middle := Vector2(0.0, 0.2)
			draw_arc(middle * SIZE, 0.55 * SIZE, 0.95 * PI, 2.05 * PI, 32, _color, 1.8, true)
			_line(middle, Vector2(0.24, -0.12), 1.8)
			draw_circle(middle * SIZE, 0.11 * SIZE, _color, true, -1.0, true)
		Kind.DISTANCE:  # a road to the horizon, with a dashed middle line
			for side: float in [-1.0, 1.0]:
				_shape([Vector2(0.6 * side, 0.48), Vector2(0.16 * side, -0.48), Vector2(0.05 * side, -0.48),
						Vector2(0.09 * side, 0.48)])
			_line(Vector2(0.0, -0.22), Vector2(0.0, -0.08), 2.0)
			_line(Vector2(0.0, 0.14), Vector2(0.0, 0.3), 2.4)
		Kind.CADENCE:  # turning around
			var end := 1.35 * PI
			draw_arc(Vector2.ZERO, 0.4 * SIZE, -0.2 * PI, end, 32, _color, 1.9, true)
			var tip := Vector2.from_angle(end) * 0.4
			var ahead := Vector2.from_angle(end + 0.58 * PI)
			var beside := ahead.orthogonal() * 0.21
			_shape([tip + ahead * 0.34, tip + beside, tip - beside])
		Kind.LAP:  # checkered flag
			_line(Vector2(-0.5, -0.5), Vector2(-0.5, 0.52), 1.8)
			var field := Vector2(0.27, 0.235)
			for i in 12:
				if (i % 4 + i / 4) % 2 == 0:
					draw_rect(Rect2((Vector2(-0.46, -0.47) + Vector2(i % 4, i / 4) * field) * SIZE, field * SIZE), _color)
			draw_rect(Rect2(Vector2(-0.46, -0.47) * SIZE, Vector2(4, 3) * field * SIZE), _color, false, EDGE, true)
		Kind.GHOST:  # under a sheet, with two eyes
			var sheet: Array[Vector2] = []
			for i in 13:
				sheet.append(Vector2(0.0, -0.1) + Vector2.from_angle(PI + PI * i / 12.0) * 0.4)
			for i in 7:  # the waves of its hem
				sheet.append(Vector2(0.4 - 0.8 * i / 6.0, 0.5 if i % 2 == 0 else 0.34))
			_shape(sheet)
			for side: float in [-1.0, 1.0]:
				draw_circle(Vector2(0.15 * side, -0.1) * SIZE, 0.085 * SIZE, HexTheme.DARK_GRAY, true, -1.0, true)


func _shape(points: Array[Vector2]) -> void:
	var corners := PackedVector2Array()
	for point in points:
		corners.append(point * SIZE)
	draw_colored_polygon(corners, _color)
	corners.append(corners[0])
	draw_polyline(corners, _color, EDGE, true)


func _line(from: Vector2, to: Vector2, width: float) -> void:
	draw_line(from * SIZE, to * SIZE, _color, width, true)


static func _heart() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in 32:
		var a := TAU * i / 32.0
		var y := 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)
		points.append(Vector2(16.0 * pow(sin(a), 3.0), -y - 2.5) / 30.0)
	return points
