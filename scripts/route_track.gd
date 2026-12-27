class_name RouteTrack
extends TrackData
## A track of any shape, made from a GPS file by tools/convert_gpx.gd. The values are
## evenly spaced along the rail, from s = 0 up to and including s = length.

## East (x) and south (y) of the middle of the track, m.
@export var plan_points := PackedVector2Array()
## Control values of a cubic B-spline, m. This makes height and slope exactly smooth.
@export var height_points := PackedFloat64Array()


func samples() -> int:
	return plan_points.size() - 1


func plan() -> PackedVector2Array:
	return plan_points


func height(s: float) -> float:
	var at := _within_lap(s) / length * samples()
	var i := mini(int(at), samples() - 1)
	var t := at - i
	return (_control(i - 1) * (1.0 - t) ** 3
			+ _control(i) * (3.0 * t ** 3 - 6.0 * t * t + 4.0)
			+ _control(i + 1) * (-3.0 * t ** 3 + 3.0 * t * t + 3.0 * t + 1.0)
			+ _control(i + 2) * t ** 3) / 6.0


func sin_slope(s: float) -> float:
	var at := _within_lap(s) / length * samples()
	var i := mini(int(at), samples() - 1)
	var t := at - i
	return (-_control(i - 1) * (1.0 - t) ** 2
			+ _control(i) * (3.0 * t * t - 4.0 * t)
			+ _control(i + 1) * (-3.0 * t * t + 2.0 * t + 1.0)
			+ _control(i + 2) * t * t) / 2.0 * samples() / length


func level() -> float:
	var sum := 0.0
	for value in height_points:
		sum += value
	return sum / height_points.size()


func _control(i: int) -> float:
	var last := samples()
	if is_loop:
		return height_points[posmod(i, last)]
	# Beyond both ends the slope continues.
	if i < 0:
		return height_points[0] + i * (height_points[1] - height_points[0])
	if i > last:
		return height_points[last] + (i - last) * (height_points[last] - height_points[last - 1])
	return height_points[i]


## The end of the lap itself counts as the end, not as the start of the next lap.
func _within_lap(s: float) -> float:
	return clampf(s, 0.0, length) if s <= length + 1e-6 else fmod(s, length)
