class_name PowerCurveGraph
extends Control
## Power curve of a ride and the best of other rides. Time is on a logarithmic scale, so
## sprints and long efforts are both readable. The mouse shows exact values.

const FONT_SIZE := 13
const TICKS: Array[int] = [1, 5, 15, 60, 300, 1200, 3600, 10800]  # s
const SHORTEST := 60.0       # s, a short ride does not stretch the time scale
const RIDE_COLOR := HexTheme.ORANGE
const BEST_COLOR := Color(HexTheme.LIGHT_GRAY, 0.6)

var _curve: Dictionary[int, float]
var _best: Dictionary[int, float]
var _best_name: String
var _pointable: Array[int] = []  # s, lengths with a value
var _longest := SHORTEST     # s
var _top := 100.0            # W
var _area := Rect2()
var _pointed := 0            # s, under the mouse; 0 = none


## to_end_of_best: show all of the best, also when it is longer than the ride.
func _init(curve: Dictionary[int, float], best: Dictionary[int, float],
		best_name := "Best of earlier rides", to_end_of_best := false) -> void:
	_curve = curve
	_best = best
	_best_name = best_name
	for length in PowerCurve.LENGTHS:
		if length in curve or (to_end_of_best and length in best):
			_pointable.append(length)
			_longest = maxf(_longest, length)
	var highest := 0.0
	for values: Dictionary[int, float] in [curve, best]:
		for length in values:
			if length <= _longest:
				highest = maxf(highest, values[length])
	_top = maxf(50.0, highest * 1.08)
	mouse_exited.connect(_point_at.bind(0))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _area.has_area():
		var nearest := 0
		for length in _pointable:
			if nearest == 0 or absf(_x(length) - event.position.x) < absf(_x(nearest) - event.position.x):
				nearest = length
		_point_at(nearest)


func _point_at(length: int) -> void:
	if length != _pointed:
		_pointed = length
		queue_redraw()


## Watts between grid lines: at most five lines.
static func grid_step(top: float) -> float:
	for step: float in [10.0, 20.0, 50.0, 100.0, 200.0, 250.0, 500.0]:
		if top / step <= 5.0:
			return step
	return 1000.0


func _draw() -> void:
	_area = Rect2(Vector2.ZERO, size).grow_individual(-58.0, -26.0, -16.0, -22.0)
	var font := get_theme_default_font()
	var step := grid_step(_top)
	var watts := 0.0
	while watts <= _top:
		var y := _y(watts)
		draw_line(Vector2(_area.position.x, y), Vector2(_area.end.x, y), Color(HexTheme.LIGHT_GRAY, 0.15), 1.0)
		_write(font, Vector2(_area.position.x - 8.0, y + 5.0), "%.0f W" % watts, 1.0)
		watts += step
	for tick in TICKS:
		if tick <= _longest:
			_write(font, Vector2(_x(tick), _area.end.y + 17.0), PowerCurve.length_text(tick), 0.0 if tick == 1 else 0.5)
	_draw_curve(_best, BEST_COLOR, 2.0)
	_draw_curve(_curve, RIDE_COLOR, 3.0)
	if _pointed > 0:
		_draw_pointed(font)
	else:
		_draw_legend(font)


func _draw_curve(curve: Dictionary[int, float], color: Color, width: float) -> void:
	var line := PackedVector2Array()
	for length in PowerCurve.LENGTHS:
		if length in curve and length <= _longest:
			line.append(Vector2(_x(length), _y(curve[length])))
	if line.size() > 1:
		draw_polyline(line, color, width, true)
	if not line.is_empty():
		draw_circle(line[-1], width + 1.0, color, true, -1.0, true)


func _draw_legend(font: Font) -> void:
	var x := _area.position.x
	for entry: Array in [["This ride", RIDE_COLOR, _curve], [_best_name, BEST_COLOR, _best]]:
		if entry[2].is_empty():
			continue
		draw_line(Vector2(x, 10.0), Vector2(x + 22.0, 10.0), entry[1], 3.0)
		_write(font, Vector2(x + 30.0, 15.0), entry[0], 0.0)
		x += 60.0 + font.get_string_size(entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x


func _draw_pointed(font: Font) -> void:
	var x := _x(_pointed)
	draw_line(Vector2(x, _area.position.y), Vector2(x, _area.end.y), Color(HexTheme.LIGHT_GRAY, 0.5), 1.0)
	var parts := PackedStringArray()
	if _pointed in _curve:
		draw_circle(Vector2(x, _y(_curve[_pointed])), 5.0, RIDE_COLOR, true, -1.0, true)
		parts.append("this ride %.0f W" % _curve[_pointed])
	if _pointed in _best:
		draw_circle(Vector2(x, _y(_best[_pointed])), 4.0, BEST_COLOR, true, -1.0, true)
		parts.append("%s %.0f W" % [_best_name.to_lower(), _best[_pointed]])
	var text := "%s:  %s" % [PowerCurve.length_text(_pointed), ",  ".join(parts)]
	_write(font, Vector2(_area.position.x, 15.0), text, 0.0)


func _x(seconds: float) -> float:
	return _area.position.x + _area.size.x * log(seconds) / log(_longest)


func _y(power: float) -> float:
	return _area.end.y - _area.size.y * power / _top


## share: how much of the text is left of `at`.
func _write(font: Font, at: Vector2, text: String, share: float) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	draw_string(font, at - Vector2(width * share, 0.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, HexTheme.LIGHT_GRAY)
