class_name TrackZone
extends Resource
## A stretch of the lap with its own look, so riders know where they are. Also the way to
## spread the work of the graphics card evenly: fewer trees where a frame takes long, more
## of the cheap things where there is time left.

## In the order of textures/flowers/flowers.png.
const FLOWERS: Array[String] = ["poppy", "daisy", "cornflower", "buttercup", "cosmos", "lavender", "sunflower"]
## The first ones in the order of textures/shrubs/twigs.png; golden and rust are autumn colors. The
## others are real flowers, each with a picture of its own (see Shrubs.FLOWERING).
const SHRUBS: Array[String] = ["green", "white", "pink", "purple", "golden", "rust", "hydrangea_blue", "hydrangea_pink",
		"rhododendron_purple", "rhododendron_pink", "camellia_red", "camellia_white"]

# Write an empty list as PackedStringArray(), never as ": PackedStringArray = []": Godot 4.8 loses
# such a list in an exported game.
@export var title := ""      # only a note for whoever edits the track
@export_range(0.0, 1.0) var from := 0.0  # share of the lap
@export_range(0.0, 1.0) var to := 0.0
## Share of the trees along the road that stays; more than 1 also fills the
## gaps between them, 2 = all gaps.
@export_range(0.0, 2.0) var trees := 1.0
@export var tree_kind := ""  # species along the road, see Trees.SPECIES; empty = as the track
@export var tree_colors := PackedStringArray()  # of their flowers, see Trees.BLOSSOMS; for species with "leaves" there
@export var grass := 1.0     # amount of grass tufts, 1 = as elsewhere
@export var flowers := PackedStringArray()  # kinds; empty = the wild flowers of the track
@export var flower_count := 0
@export var flower_reach := 13.0  # m from the centre line; more than 14 is a field
@export var flower_rows := false  # planted in rows along the road
@export var shrubs := PackedStringArray()  # kinds
@export var shrub_count := 0
@export var shrub_rows := false  # a vineyard: rows that point away from the road
@export var pumpkin_count := 0  # a field of them
@export var flag_spacing := 0.0  # m between flags on both sides, 0 = none
@export_range(-1.0, 1.0) var falling_leaves := -1.0  # negative = as the rest of the track
@export_range(0.0, 1.0) var fireflies := 0.0


func has(share: float) -> bool:
	return share >= from and share < to


## True if nothing else may stand `offset` m from the centre line.
func is_field(offset: float) -> bool:
	var reach := 0.0
	if flower_count > 0 and flower_reach > 14.0:
		reach = flower_reach + 3.0
	if shrub_rows:
		reach = maxf(reach, Shrubs.VINES_TO + 3.0)
	if pumpkin_count > 0:
		reach = maxf(reach, Pumpkins.FURTHEST + 2.0)
	return absf(offset) < reach
