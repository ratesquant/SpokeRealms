class_name ProfileCell
extends GraphCell
## HUD hexagon with the road profile of one lap: teal behind the rider, gray ahead,
## with an orange line and pointer at the rider, and a light gray line at the ghost. The distance left in the lap is below.

const BAND := 8.0              # px of fill below the lowest point, so flat roads show too
const SAMPLES := 78
const DONE := HexTheme.TEAL
const AHEAD := Color("9aa1a6")
const POINTER := Vector2(8.0, 6.5)  # px, triangle that stands with its tip on the road
const LINE := 1.4              # px
const GHOST_TOP := 11.0        # px above the road: seen beside the pointer, which is often very near

var _outline := PackedVector2Array()  # road surface, left to right
var _done_clip := Control.new()
var _marker: Marker
var _ghost: GhostLine


func _init(track: TrackData, distance_unit: String) -> void:
	super("%s to go" % distance_unit)
	_outline = make_outline(track)
	_area.add_child(Hill.new(_outline, AHEAD))
	# The same shape in teal, cut off at the rider.
	_done_clip.clip_contents = true
	_done_clip.size = Vector2(0, AREA.y)
	_done_clip.add_child(Hill.new(_outline, DONE))
	_area.add_child(_done_clip)
	_ghost = GhostLine.new(_bottom(_outline))
	_ghost.hide()
	_area.add_child(_ghost)
	_marker = Marker.new(_bottom(_outline))
	_area.add_child(_marker)
	show_position(0.0)


## Position within the lap, from 0 to 1.
func show_position(lap_share: float) -> void:
	_done_clip.size.x = lap_share * AREA.x
	_marker.position = _on_road(lap_share)
	_marker.queue_redraw()  # its line gets longer uphill


## From 0 to 1, NAN without a ghost.
func show_ghost(lap_share: float) -> void:
	_ghost.visible = not is_nan(lap_share)
	if _ghost.visible:
		_ghost.position = _on_road(lap_share)
		_ghost.queue_redraw()


func _on_road(lap_share: float) -> Vector2:
	var at := lap_share * SAMPLES
	var i := mini(int(at), SAMPLES - 1)
	return _outline[i].lerp(_outline[i + 1], at - i)


## The height of the hills depends on the steepest grade, not on the climb, so flat
## roads look flat and steep tracks look steep. The 20% limit fills the height.
static func make_outline(track: TrackData) -> PackedVector2Array:
	var heights := PackedFloat64Array()
	var low := INF
	var high := -INF
	for i in SAMPLES + 1:
		var h := track.height(track.length * i / SAMPLES)
		heights.append(h)
		low = minf(low, h)
		high = maxf(high, h)
	var hill := (AREA.y - BAND) * height_share(track.max_grade(), TrackData.MAX_GRADE)
	var bottom := (AREA.y + hill + BAND) / 2.0  # centers the shape
	var points := PackedVector2Array()
	for i in heights.size():
		var share := (heights[i] - low) / (high - low) if high > low else 0.0
		points.append(Vector2(AREA.x * i / SAMPLES, bottom - BAND - hill * share))
	return points


static func _bottom(outline: PackedVector2Array) -> float:
	var lowest := 0.0
	for point in outline:
		lowest = maxf(lowest, point.y)
	return lowest + BAND


## Area under the road, down to BAND below its lowest point.
class Hill extends Control:
	var _shape: PackedVector2Array
	var _color: Color

	func _init(outline: PackedVector2Array, color: Color) -> void:
		_color = color
		var bottom := ProfileCell._bottom(outline)
		_shape = outline.duplicate()
		_shape.append(Vector2(outline[-1].x, bottom))
		_shape.append(Vector2(outline[0].x, bottom))

	func _draw() -> void:
		draw_colored_polygon(_shape, _color)


## From above the road to the bottom.
class GhostLine extends Control:
	var _bottom: float

	func _init(bottom: float) -> void:
		_bottom = bottom

	func _draw() -> void:
		draw_line(Vector2(0.0, -GHOST_TOP), Vector2(0.0, _bottom - position.y), HexTheme.LIGHT_GRAY, LINE, true)


## Narrow, so the road just ahead stays visible.
class Marker extends Control:
	var _bottom: float

	func _init(bottom: float) -> void:
		_bottom = bottom

	func _draw() -> void:
		draw_line(Vector2.ZERO, Vector2(0.0, _bottom - position.y), HexTheme.ORANGE, LINE, true)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,
				Vector2(-POINTER.x / 2.0, -POINTER.y), Vector2(POINTER.x / 2.0, -POINTER.y)]),
				HexTheme.ORANGE)
