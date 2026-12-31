class_name SeaAnimal
extends Resource
## A fish school or a large animal that swims around a place beside or above the road.

@export var kind := "sardine"  # see SeaLife.ANIMALS
@export var at := 0.0        # share of the lap
@export var offset := 14.0   # m to the rider's right of the middle of its path
@export var above := 3.0     # m above the road
@export var radius := Vector2(9.0, 6.0)  # m, of its path: across and along the road
@export var count := 1
@export var spread := 0.0    # m, size of a school
@export var ring := false    # spread over the whole path, and not in one school
@export var speed := 1.5     # m/s, negative = the other way around
@export var size := 1.0
