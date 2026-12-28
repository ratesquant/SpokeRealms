class_name TrackPlace
extends Resource
## A building or tent in a chosen place beside the road. Its front faces the road.

@export var kind := "cottage"  # one of HouseMesh.KINDS
@export_range(0.0, 1.0) var at := 0.0  # share of the lap
@export var front := 8.0     # m from the centre line to the front wall, negative = left
