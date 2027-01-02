class_name SeaPlace
extends Resource
## A hut, umbrella or something else in a chosen place on a beach, on the water beside it, or on the
## seabed.

@export var kind := "umbrella"  # see SeaProps.KINDS
@export var at := 0.0        # share of the lap
@export var offset := 12.0   # m to the rider's right of the centre line, negative = left
@export var turn := 0.0      # degrees; at 0 the front is towards the road
@export var size := 1.0
@export var den := true      # an octopus sits under rocks, and not on open sand
