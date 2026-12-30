extends "res://tools/crape_myrtle_grower.gd"
## Grows a Japanese magnolia: several stems like a crape myrtle, but wider, and in spring only
## blossoms on bare branches. Both halves of its picture are a branch with blossoms.

const BLOSSOMS := 0.85       # m, size of a branch with blossoms
const SPARE := 0.25          # share of the branches without; the empty parts of a picture cost time too


func _init() -> void:
	super()
	step = 0.26
	reached = 0.5
	point_count = 560
	details = {
		"near": [1.0, 1.0, 0.0, 6],
		"mid": [0.45, 1.4, 0.03, 4],
		"far": [0.11, 2.5, 0.036, 3],
	}


func _set_crown() -> void:
	crown_radius = Vector3(_random.randf_range(2.3, 2.8), _random.randf_range(1.9, 2.3), _random.randf_range(2.3, 2.8))
	crown_center = Vector3(_random.randf_range(-0.2, 0.2), 1.7 + 0.9 * crown_radius.y, _random.randf_range(-0.2, 0.2))


func _place_twigs() -> void:
	for i in _nodes.size():
		var inside := (_nodes[i] - crown_center) / crown_radius
		if _radii[i] > 1.6 * TIP_RADIUS or inside.length() < 0.6 or _random.randf() < SPARE:
			continue
		var outward := inside.normalized()
		# Blossoms stand upright, also on branches that grow sideways.
		var way := (Vector3.UP + 0.7 * outward + 0.3 * _random_direction()).normalized()
		var side := way.cross((outward + 0.5 * _random_direction()).normalized()).normalized()
		var size := BLOSSOMS * _random.randf_range(0.8, 1.2)
		var tint := _random.randf()
		for across: Vector3 in [side, way.cross(side).normalized()]:
			_twigs.append({"at": _nodes[i], "way": way, "side": across, "size": size, "tint": tint, "half": _twigs.size() % 2})
	for i in range(_twigs.size() - 1, 0, -1):
		var j := _random.randi_range(0, i)
		var swapped := _twigs[i]
		_twigs[i] = _twigs[j]
		_twigs[j] = swapped


func _picture_of(twig: Dictionary) -> Rect2:
	return Rect2(0.5 * twig["half"], 0.0, 0.5, 1.0)
