class_name GaussianTrack
extends TrackData
## One bell-shaped (Gaussian) hill in the middle of the lap.
## Keep hill_width below about length / 9, so the hill is flat again at the start line.

## Steepest grade as rise / horizontal distance, reached hill_width from the top.
@export var steepest_grade := 0.20
## Standard deviation of the bell curve, metres.
@export var hill_width := 180.0


func sin_slope(s: float) -> float:
	return -_from_top(s) / (hill_width * hill_width) * height(s)


func height(s: float) -> float:
	var x := _from_top(s) / hill_width
	return peak_height() * exp(-0.5 * x * x)


func peak_height() -> float:
	return sin_from_grade(steepest_grade) * hill_width * exp(0.5)


func _from_top(s: float) -> float:
	return fmod(s, length) - 0.5 * length
