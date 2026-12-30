extends "res://tools/ginkgo_grower.gd"
## Grows a holly: a dense evergreen cone with leaves nearly down to the ground. Both halves of
## its picture are a branch with leaves and red berries.


func _init() -> void:
	super()
	step = 0.24
	reached = 0.45
	point_count = 700
	trunk_height = 0.5
	card = 0.85
	lowest_leaf = 0.3
	lowest_near_trunk = 0.3
	spare = 0.0
	trunk_share = 0.75
	widest = 1.2
	narrowest = 0.3
	details = {
		"near": [1.0, 1.0, 0.0, 6],
		"mid": [0.45, 1.4, 0.035, 4],
		"far": [0.12, 2.4, 0.05, 3],
	}


func _set_crown() -> void:
	crown_radius = Vector3(_random.randf_range(1.3, 1.6), _random.randf_range(2.2, 2.8), _random.randf_range(1.3, 1.6))
	crown_center = Vector3(0.0, 0.35 + 0.97 * crown_radius.y, 0.0)
