class_name HexStyleBox
extends StyleBox
## Hexagon with a flat side on top and points at the left and right.
## Regular when the rectangle is 1.155 times wider than high; stretches otherwise.

const REGULAR_INSET := 0.2887  # point depth / height of a regular hexagon

var fill := Color.WHITE
var border := Color.TRANSPARENT
var border_width := 0.0
var max_inset := 60.0          # px, keeps large panels from losing their corners


func _init(p_fill := Color.WHITE, p_border := Color.TRANSPARENT, p_border_width := 0.0) -> void:
	fill = p_fill
	border = p_border
	border_width = p_border_width


func _draw(canvas_item: RID, rect: Rect2) -> void:
	var area := rect.grow(-0.5 * border_width)
	var inset := minf(minf(area.size.y * REGULAR_INSET, area.size.x * 0.25), max_inset)
	var middle := area.get_center().y
	var points := PackedVector2Array([
		Vector2(area.position.x + inset, area.position.y),
		Vector2(area.end.x - inset, area.position.y),
		Vector2(area.end.x, middle),
		Vector2(area.end.x - inset, area.end.y),
		Vector2(area.position.x + inset, area.end.y),
		Vector2(area.position.x, middle),
	])
	if fill.a > 0.0:
		RenderingServer.canvas_item_add_polygon(canvas_item, points, PackedColorArray([fill]))
	points.append(points[0])
	points.append(points[1])  # overlap, so the first corner is joined too
	if border_width > 0.0:
		RenderingServer.canvas_item_add_polyline(
				canvas_item, points, PackedColorArray([border]), border_width, true)
	elif fill.a == 1.0:  # smooths the slanted edges
		RenderingServer.canvas_item_add_polyline(
				canvas_item, points, PackedColorArray([fill]), 1.0, true)
