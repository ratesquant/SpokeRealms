class_name TrackZone
extends Resource
## A stretch of the lap with its own look, so riders know where they are. Also the way to
## spread the work of the graphics card evenly: fewer trees where a frame takes long, more
## of the cheap things where there is time left.

## In the order of textures/flowers/flowers.png.
const FLOWERS: Array[String] = ["poppy", "daisy", "cornflower", "buttercup", "cosmos", "lavender", "sunflower"]
## In the order of textures/shrubs/twigs.png.
const SHRUBS: Array[String] = ["green", "white", "pink", "purple"]

@export var title := ""      # only a note for whoever edits the track
@export_range(0.0, 1.0) var from := 0.0  # share of the lap
@export_range(0.0, 1.0) var to := 0.0
@export_range(0.0, 1.0) var trees := 1.0  # share of the trees along the road that stays
@export var grass := 1.0     # amount of grass tufts, 1 = as elsewhere
@export var flowers: PackedStringArray = []  # kinds; empty = the wild flowers of the track
@export var flower_count := 0
@export var flower_reach := 13.0  # m from the centre line; more than 14 is a field
@export var flower_rows := false  # planted in rows along the road
@export var shrubs: PackedStringArray = []  # kinds
@export var shrub_count := 0
@export var flag_spacing := 0.0  # m between flags on both sides, 0 = none
@export_range(-1.0, 1.0) var falling_leaves := -1.0  # negative = as the rest of the track
@export_range(0.0, 1.0) var fireflies := 0.0


func has(share: float) -> bool:
	return share >= from and share < to


## True if nothing else may stand `offset` m from the centre line.
func is_field(offset: float) -> bool:
	return flower_count > 0 and flower_reach > 14.0 and absf(offset) < flower_reach + 3.0
