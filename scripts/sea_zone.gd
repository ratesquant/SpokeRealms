class_name SeaZone
extends Resource
## A stretch of the lap of an undersea track, with its own corals and plants (see SeaLife).
## Amounts are per 100 m of road, both sides together.

# Write an empty list as PackedStringArray(), see TrackZone.
@export var title := ""      # only a note for whoever edits the track
@export_range(0.0, 1.0) var from := 0.0  # share of the lap
@export_range(0.0, 1.0) var to := 0.0
@export var corals := 0.0
@export var kinds := PackedStringArray()   # of the corals, see SeaLife.CORALS
@export var colors := PackedColorArray()   # of the corals; empty = SeaLife.COLORS
@export var rocks := 0.0
@export var seagrass := 0.0
@export var starfish := 0.0
@export var palms := 0.0     # on dry land
@export var beach_rocks := 0.0
@export var shafts := 0.0    # of sunlight in the water
@export var bubbles := 0.0   # places where they rise


func has(share: float) -> bool:
	return share >= from and share < to
