class_name SineTrack
extends TrackData
## One sine-shaped hill and dip per lap. Flat if max_sin_slope is 0.

@export var max_sin_slope := 0.05


func sin_slope(s: float) -> float:
	return max_sin_slope * cos(TAU * fmod(s, length) / length)


func height(s: float) -> float:
	return max_sin_slope * length / TAU * sin(TAU * fmod(s, length) / length)
