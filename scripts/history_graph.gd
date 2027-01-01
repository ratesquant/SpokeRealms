class_name HistoryGraph
extends Control
## Recent values as a thin line with the area below filled, newest on the right.
## Leaves a gap where the value was unknown or has no height.

const SIZE := GraphCell.AREA
const STEP := SIZE.x / (ValueHistory.SLOTS - 1)  # px between slots
const LINE := 1.2            # px
const FILL_ALPHA := 0.38

var _history: ValueHistory
var _to_height: Callable     # from a value to px, NAN to leave it out
var _color: Color
var _drawn_second := -1


func _init(history: ValueHistory, to_height: Callable, color: Color) -> void:
	_history = history
	_to_height = to_height
	_color = color


## Once a second is enough for a graph of minutes.
func refresh() -> void:
	var second := int(_history.elapsed)
	if second != _drawn_second:
		_drawn_second = second
		queue_redraw()


## Separate lines, each from left to right.
func lines() -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	var line := PackedVector2Array()
	var values := _history.averages()
	for i in values.size() + 1:
		var height: float = NAN if i == values.size() or is_nan(values[i]) else _to_height.call(values[i])
		if not is_nan(height):
			var at := Vector2(SIZE.x - STEP * (values.size() - 1 - i), SIZE.y - height)
			if line.is_empty():
				line.append(Vector2(maxf(0.0, at.x - STEP), at.y))  # one slot alone is visible too
			line.append(at)
		elif not line.is_empty():
			found.append(line)
			line = PackedVector2Array()
	return found


func _draw() -> void:
	draw_rect(Rect2(0, SIZE.y, SIZE.x, 1.0), ProfileCell.AHEAD)  # bottom line
	for line in lines():
		var corners := PackedVector2Array()
		var triangles := PackedInt32Array()
		for i in line.size():
			corners.append(line[i])
			corners.append(Vector2(line[i].x, SIZE.y))
			if i > 0:
				var a := 2 * i - 2
				triangles.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), triangles, corners,
				PackedColorArray([Color(_color, FILL_ALPHA)]))
		draw_polyline(line, _color, LINE, true)
