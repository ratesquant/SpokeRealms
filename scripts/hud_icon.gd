class_name HudIcon
extends Control
## Small icon at the top of a hexagon on the ride HUD, drawn in code so it is sharp at any size.

enum Kind { POWER, HEART, STOPWATCH, CUP, GRADE }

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
