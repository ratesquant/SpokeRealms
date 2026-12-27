class_name TrackData
extends Resource
## Base of all tracks: a closed loop, `length` metres along the rail.
## `s` is distance along the rail in metres. All values are SI.
## Each track is a .tres file in res://tracks/, using a script that extends this.

## Steepest grade allowed in the game: rise / horizontal distance.
const MAX_GRADE := 0.20
const SAMPLES := 2000

## Names the ride history file. Do not change it once rides are saved.
@export var id := ""
@export var display_name := ""
@export_enum("Flat", "Rolling", "Climbs") var category := "Rolling"
@export var length := 1609.344

@export_group("Scenery")
@export_enum("asphalt_020l", "asphalt_031", "asphalt_pit_lane") var road_texture := "asphalt_031"
@export var hill_height := 14.0  # m, highest hills near the road
@export_range(-1.0, 1.0) var bridge_at := -1.0  # share of the lap, negative = no bridge
@export_range(0.0, 1.0) var cloud_amount := 0.4  # share of the sky covered
@export_enum("leafy", "island", "broad", "fir") var roadside_tree := "leafy"
@export var roadside_tree_spacing := 0.0  # m between realistic trees by the road, 0 = none
@export var realistic_pines := false  # firs instead of low-poly pines; needs roadside trees
@export var tree_count := 260
@export_range(0.0, 1.0) var pine_share := 0.5  # the rest are leafy trees
@export var rock_count := 60
@export var house_count := 6
@export var roadside_house_count := 4  # how many of them stand close to the road


## dz/ds at rail distance s, the sine of the slope angle.
## Must accept total distance and repeat every lap.
func sin_slope(_s: float) -> float:
	return 0.0


## Elevation in metres. Must match sin_slope.
func height(_s: float) -> float:
	return 0.0


## Steepest grade of the lap, up or down, as rise / horizontal distance.
func max_grade() -> float:
	var steepest := 0.0
	for i in SAMPLES:
		steepest = maxf(steepest, absf(sin_slope(length * i / SAMPLES)))
	return grade_from_sin(steepest)


## Metres climbed in one lap.
func total_climb() -> float:
	var climb := 0.0
	for i in SAMPLES:
		climb += maxf(0.0, height(length * (i + 1) / SAMPLES) - height(length * i / SAMPLES))
	return climb


## Converts rise / rail distance to rise / horizontal distance.
static func grade_from_sin(sin_a: float) -> float:
	return sin_a / sqrt(1.0 - sin_a * sin_a)


## Converts rise / horizontal distance to rise / rail distance.
static func sin_from_grade(grade: float) -> float:
	return grade / sqrt(1.0 + grade * grade)
