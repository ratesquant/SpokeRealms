class_name ElevationProfile
extends Control
## Draws the height of a track along one lap.

const SAMPLES := 120
const FONT_SIZE := 13

var track: TrackData
var metric := false
var show_labels := true
var fill := HexTheme.TEAL
var line := HexTheme.YELLOW


func _init(p_track: TrackData, p_metric := false, p_show_labels := true) -> void:
	track = p_track
	metric = p_metric
	show_labels = p_show_labels
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var heights := PackedFloat64Array()
	var low := INF
	var high := -INF
	for i in SAMPLES + 1:
		var h := track.height(track.length * i / SAMPLES)
		heights.append(h)
		low = minf(low, h)
		high = maxf(high, h)

	var area := Rect2(Vector2.ZERO, size).grow(-2.0)
	if show_labels:
		area = area.grow_individual(-56.0, -8.0, -12.0, -22.0)
	var spread := maxf(high - low, 1.0)  # a flat track draws as a flat line
	var top := PackedVector2Array()
	for i in heights.size():
		top.append(Vector2(
				area.position.x + area.size.x * i / SAMPLES,
				area.end.y - area.size.y * (0.12 + 0.88 * (heights[i] - low) / spread)))
	var shape := top.duplicate()
	shape.append(area.end)
	shape.append(Vector2(area.position.x, area.end.y))
	draw_colored_polygon(shape, fill)
	draw_polyline(top, line, 2.5, true)

	if show_labels:
		var font := get_theme_default_font()
		var bottom := area.end.y + 17.0
		if high - low >= 1.0:  # a flat track needs only one label
			_label(font, Vector2(0, area.position.y + 5.0), Units.elevation_text(high, metric))
		_label(font, Vector2(0, area.end.y), Units.elevation_text(low, metric))
		_label(font, Vector2(area.position.x, bottom), "0")
		var end := Units.distance_text(track.length, metric)
		var width := font.get_string_size(end, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		_label(font, Vector2(area.end.x - width, bottom), end)


func _label(font: Font, at: Vector2, text: String) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, HexTheme.LIGHT_GRAY)
