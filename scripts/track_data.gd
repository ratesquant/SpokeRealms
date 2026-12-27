class_name TrackData
extends Resource
## Track definition: a closed loop with a sinusoidal elevation profile.
## `s` is distance along the rail in metres. All values are SI.
## Each track is a .tres file in res://tracks/.

## Names the ride history file. Do not change it once rides are saved.
@export var id := ""
@export var display_name := ""
@export_enum("Flat", "Rolling", "Climbs") var category := "Rolling"
@export var length := 1609.344
@export var max_sin_slope := 0.05


## dz/ds at rail distance s. Accepts total distance; wraps every lap.
func sin_slope(s: float) -> float:
	return max_sin_slope * cos(TAU * fmod(s, length) / length)


## Elevation in metres relative to the start line.
func height(s: float) -> float:
	return max_sin_slope * length / TAU * sin(TAU * fmod(s, length) / length)


## Metres climbed in one lap: from the lowest to the highest point.
func total_climb() -> float:
	return max_sin_slope * length / PI
