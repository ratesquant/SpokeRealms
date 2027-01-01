class_name SeaFleet
extends Resource
## Sailing boats that go around a course on the sea: two straight legs and a half circle at each end.

@export var middle := Vector2.ZERO  # m, place of the course seen from above (x and z)
@export var leg := 80.0      # m, length of a straight leg
@export var bend := 20.0     # m, radius of the half circles
@export var turn := 0.0      # degrees; at 0 the legs lie along x
@export var count := 3
@export var speed := 3.0     # m/s
@export var size := 1.0
@export var buoys := false   # one in each half circle, for a regatta
