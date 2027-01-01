class_name TrackData
extends Resource
## Base of all tracks, `length` metres along the rail. Unless a script says otherwise the
## track is a circle seen from above.
## `s` is distance along the rail in metres. All values are SI.
## Each track is a .tres file in res://tracks/, using a script that extends this.

## Steepest grade allowed in the game: rise / horizontal distance.
const MAX_GRADE := 0.20
const SAMPLES := 2000

## Names the ride history file. Do not change it once rides are saved.
@export var id := ""
@export var display_name := ""
@export var realm := "Meadowvale"  # the tab it is on, one of TrackLibrary.REALMS
@export var length := 1609.344
## If false the rider goes back to the start at the finish.
@export var is_loop := true

## Played while riding, see Music.
@export_enum("pure_raceway", "midnight_cruiser") var music := "pure_raceway"

@export_group("Scenery")
@export_enum("asphalt_020l", "asphalt_031", "asphalt_pit_lane") var road_texture := "asphalt_031"
@export var chalk_spacing := 804.0  # m of road per small chalk drawing (two per mile), 0 = none
@export var balloon_spacing := 230.0  # m of road per hot air balloon in the distance, 0 = none
@export_range(-1.0, 1.0) var rainbow_at := -1.0  # share of the lap where the rider looks at the rainbow, negative = none
@export var rainbow_distance := 600.0  # m from there to its middle
@export var rainbow_radius := 280.0    # m
@export_range(-1.0, 1.0) var fireworks_at := -1.0  # share of the lap where the fireworks begin, negative = none
@export var fireworks_distance := 480.0  # m
@export var hill_height := 14.0  # m, highest hills near the road
@export_range(-1.0, 1.0) var bridge_at := -1.0  # share of the lap, negative = no bridge
@export_range(0.0, 1.0) var cloud_amount := 0.4  # share of the sky covered
@export_enum("clouds", "tropical", "summer", "autumn", "evening") var sky := "clouds"  # drifting clouds, or a photograph (see Clouds.PHOTOS)
@export_enum("leafy", "island", "broad", "fir") var roadside_tree := "leafy"
@export var roadside_tree_spacing := 0.0  # m between realistic trees by the road, 0 = none
@export var realistic_pines := false  # firs instead of low-poly pines; needs roadside trees
@export var hollies := PackedFloat32Array()  # a holly at each share of the lap, negative = left side; needs roadside trees
@export var tree_count := 260
@export_range(0.0, 1.0) var pine_share := 0.5  # the rest are leafy trees
@export var rock_count := 60
@export var boulder_count := 40  # close to the road; rocks are further away
@export var house_count := 6
@export var roadside_house_count := 4  # how many of them stand close to the road
@export var evening := false  # low sun and lit street lamps along the whole lap
@export_range(0.0, 1.0) var autumn := 0.0  # yellow and orange trees
@export_range(0.0, 1.0) var falling_leaves := 0.0  # needs roadside trees
@export var fog_banks := 0  # stretches of light fog
@export var flower_count := 0
@export var roadside_stone_count := 500
@export var hay_bale_count := 0
@export var sheep_count := 0
@export var cow_count := 0
@export var bird_groups := 0  # beside the road, flying up as the rider comes near
@export var bird_flocks := 0  # circling over the fields
@export_range(0.0, 1.0) var fireflies := 0.0
@export var places: Array[TrackPlace] = []  # buildings and tents besides house_count
@export var zones: Array[TrackZone] = []    # stretches with their own look

@export_group("Sea")
## The sea is at height 0, and where the road is lower it runs through a tube (see SeaTube).
@export var is_sea := false
@export var sea_zones: Array[SeaZone] = []
@export var sea_animals: Array[SeaAnimal] = []
@export var sea_places: Array[SeaPlace] = []  # huts and other things on the beaches
@export var sea_fleets: Array[SeaFleet] = []  # sailing boats
@export var volcano_height := 0.0   # m above the ground around it, at the origin; 0 = none
@export var volcano_radius := 165.0 # m


## Number of points of the road, evenly spaced along the rail.
func samples() -> int:
	return 512


## East (x) and south (y) of samples() + 1 points, from the start to the end of the lap.
## The circle is ridden anticlockwise seen from above.
func plan() -> PackedVector2Array:
	var ds := length / samples()
	# Horizontal distances, so it is a true circle while the distance along the rail stays
	# exact on slopes.
	var horizontal := PackedFloat64Array([0.0])
	for i in samples():
		var sin_mid := sin_slope((i + 0.5) * ds)
		horizontal.append(horizontal[i] + ds * sqrt(1.0 - sin_mid * sin_mid))
	var radius := horizontal[-1] / TAU
	var points := PackedVector2Array()
	for i in samples() + 1:
		points.append(Vector2.from_angle(-(horizontal[i % samples()]) / radius) * radius)
	return points


## The stretch with a place on the lap (share, 0 to 1), or null.
func zone_at(share: float) -> TrackZone:
	for zone in zones:
		if zone.has(share):
			return zone
	return null


## True if leaves fall anywhere on the lap.
func has_falling_leaves() -> bool:
	return falling_leaves > 0.0 or zones.any(func(zone: TrackZone) -> bool: return zone.falling_leaves > 0.0)


## Height of the land far away from the road, m.
func level() -> float:
	return 0.0


## Changes the height of the ground at a place `away` m from the road, for example into an island.
func land(_at: Vector2, _away: float, ground: float) -> float:
	return ground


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
	var steps := maxi(SAMPLES, samples())
	for i in steps:
		steepest = maxf(steepest, absf(sin_slope(length * i / steps)))
	return grade_from_sin(steepest)


## Metres climbed in one lap.
func total_climb() -> float:
	var climb := 0.0
	var steps := maxi(SAMPLES, samples())
	for i in steps:
		climb += maxf(0.0, height(length * (i + 1) / steps) - height(length * i / steps))
	return climb


## Converts rise / rail distance to rise / horizontal distance.
static func grade_from_sin(sin_a: float) -> float:
	return sin_a / sqrt(1.0 - sin_a * sin_a)


## Converts rise / horizontal distance to rise / rail distance.
static func sin_from_grade(grade: float) -> float:
	return grade / sqrt(1.0 + grade * grade)
