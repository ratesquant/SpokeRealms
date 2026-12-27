class_name ProfileCell
extends PanelContainer
## HUD hexagon with the road profile of one lap: teal behind the rider, gray ahead,
## and an orange point at the rider.

const AREA := Vector2(84, 42)  # px, fits between the hexagon's slanted sides
const BAND := 9.0              # px of fill below the lowest point, so flat roads show too
const SAMPLES := 84
const DONE := HexTheme.TEAL
const AHEAD := Color("9aa1a6")
const DOT_RADIUS := 4.5

var _outline := PackedVector2Array()  # road surface, left to right
var _done_clip := Control.new()
var _dot := Dot.new()


func _init(track: TrackData) -> void:
	size = HudCell.SIZE
	add_theme_stylebox_override("panel", HexTheme.panel(HudCell.FILL, 0.0, 0.0))
	_outline = make_outline(track)
	var holder := Control.new()  # the panel stretches this to its full size
	add_child(holder)
	var area := Control.new()
	area.position = (HudCell.SIZE - AREA) / 2.0
	holder.add_child(area)

	area.add_child(Hill.new(_outline, AHEAD))
	# The same shape in teal, cut off at the rider.
	_done_clip.clip_contents = true
	_done_clip.size = Vector2(0, AREA.y)
	_done_clip.add_child(Hill.new(_outline, DONE))
	area.add_child(_done_clip)
	area.add_child(_dot)
	show_position(0.0)


## Position within the lap, from 0 to 1.
func show_position(lap_share: float) -> void:
	_done_clip.size.x = lap_share * AREA.x
	var at := lap_share * SAMPLES
	var i := mini(int(at), SAMPLES - 1)
	_dot.position = _outline[i].lerp(_outline[i + 1], at - i)


## Share of the drawing height used by a track's hills. It depends on the steepest
## grade, not on the climb, so flat roads look flat and steep tracks look steep.
## The square root keeps gentle grades visible; the 20% limit fills the height.
static func height_share(max_grade: float) -> float:
	return sqrt(clampf(max_grade / TrackData.MAX_GRADE, 0.0, 1.0))


static func make_outline(track: TrackData) -> PackedVector2Array:
	var heights := PackedFloat64Array()
	var low := INF
	var high := -INF
	for i in SAMPLES + 1:
		var h := track.height(track.length * i / SAMPLES)
		heights.append(h)
		low = minf(low, h)
		high = maxf(high, h)
	var hill := (AREA.y - BAND) * height_share(track.max_grade())
	var bottom := (AREA.y + hill + BAND) / 2.0  # centers the shape
	var points := PackedVector2Array()
	for i in heights.size():
		var share := (heights[i] - low) / (high - low) if high > low else 0.0
		points.append(Vector2(AREA.x * i / SAMPLES, bottom - BAND - hill * share))
	return points


## Area under the road, down to BAND below its lowest point.
class Hill extends Control:
	var _shape: PackedVector2Array
	var _color: Color

	func _init(outline: PackedVector2Array, color: Color) -> void:
		_color = color
		var bottom := 0.0
		for point in outline:
			bottom = maxf(bottom, point.y + BAND)
		_shape = outline.duplicate()
		_shape.append(Vector2(outline[-1].x, bottom))
		_shape.append(Vector2(outline[0].x, bottom))

	func _draw() -> void:
		draw_colored_polygon(_shape, _color)


class Dot extends Control:
	func _draw() -> void:
		draw_circle(Vector2.ZERO, DOT_RADIUS + 1.5, HexTheme.DARK_GRAY, true, -1.0, true)
		draw_circle(Vector2.ZERO, DOT_RADIUS, HexTheme.ORANGE, true, -1.0, true)
