class_name SeaZone
extends Resource
## A stretch of the lap of an undersea track, with its own corals and plants (see SeaLife).
## Amounts are per 100 m of road, both sides together. Corals, rocks, kelp and seagrass grow in clusters
## with bare sand in between: noise says where, as with the clouds of the other realm.

# Write an empty list as PackedStringArray(), see TrackZone.
@export var title := ""      # only a note for whoever edits the track
@export_range(0.0, 1.0) var from := 0.0  # share of the lap
@export_range(0.0, 1.0) var to := 0.0
@export var corals := 0.0
@export var kinds := PackedStringArray()   # of the corals, see SeaLife.CORALS
@export var colors := PackedColorArray()   # of the corals; empty = SeaLife.COLORS
@export_range(0.05, 1.0) var cover := 0.4   # share of the seabed with clusters
@export var rocks := 0.0
@export var seagrass := 0.0
@export var kelp := 0.0
@export var starfish := 0.0
@export var palms := 0.0     # on dry land
@export var leaning_palms := 0.0  # at the edge of the water, bending over it
@export var plants := 0.0
@export var plant_kinds := PackedStringArray()  # see SeaLife.PLANTS
@export var torch_every := 0.0  # m between burning torches along both sides, 0 = none
@export var beach_rocks := 0.0
@export var crabs := 0.0     # in groups close to the road
@export var shells := 0.0    # small ones on the sand
@export var shafts := 0.0    # of sunlight in the water
@export var bubbles := 0.0   # places where they rise


func has(share: float) -> bool:
	return share >= from and share < to
