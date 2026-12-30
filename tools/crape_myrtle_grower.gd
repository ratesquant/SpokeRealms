extends "res://tools/tree_grower.gd"
## Grows a crape myrtle: a small tree with several smooth stems from one root, a crown like a
## vase, and clusters of flowers at the ends of the branches. The left half of its picture is a
## twig with leaves, the right half a flower cluster.

const LEAVES := Rect2(0.0, 0.0, 0.5, 1.0)
const FLOWERS := Rect2(0.5, 0.0, 0.5, 1.0)
const FLOWER := 0.62         # m, size of a flower cluster


func _init() -> void:
	step = 0.22
	reached = 0.4
	point_count = 620
	trunk_height = 1.5
	card = 0.62
	lowest_leaf = 1.9
	lowest_near_trunk = 1.8
	foot = 0.0
	details = {
		"near": [1.0, 1.0, 0.0, 6],
		"mid": [0.42, 1.45, 0.03, 4],
		"far": [0.09, 2.8, 0.045, 3],
	}


func _set_crown() -> void:
	crown_radius = Vector3(_random.randf_range(1.9, 2.3), _random.randf_range(1.9, 2.3), _random.randf_range(1.9, 2.3))
	crown_center = Vector3(_random.randf_range(-0.2, 0.2), 1.75 + 0.9 * crown_radius.y, _random.randf_range(-0.2, 0.2))


## All stems begin below the ground at one place and lean outward.
func _add_trunk() -> void:
	var root := _add_node(Vector3(0.0, -0.4, 0.0), -1)
	var stems := _random.randi_range(3, 5)
	var turn := _random.randf() * TAU
	for i in stems:
		var angle := turn + TAU * (i + _random.randf_range(-0.2, 0.2)) / stems
		var lean := Vector3(cos(angle), 0.0, sin(angle)) * _random.randf_range(0.26, 0.42) + Vector3.UP
		var at := _nodes[root]
		var last := root
		while at.y < trunk_height:
			lean += Vector3(_random.randf_range(-0.07, 0.07), 0.0, _random.randf_range(-0.07, 0.07))
			at += lean.normalized() * step
			last = _add_node(at, last)


func _place_twigs() -> void:
	super()
	var flowers: Array[Dictionary] = []
	for i in _nodes.size():
		var inside := (_nodes[i] - crown_center) / crown_radius
		if _radii[i] > 1.6 * TIP_RADIUS or inside.length() < 0.6 or inside.y < -0.5:
			continue
		var outward := inside.normalized()
		var way := (Vector3.UP + 0.8 * outward + 0.35 * _random_direction()).normalized()
		# Faces outward, so it is seen as a whole from the road.
		var side := way.cross((outward + 0.4 * _random_direction()).normalized()).normalized()
		var size := FLOWER * _random.randf_range(0.8, 1.25)
		var tint := _random.randf()
		# Two crossed pictures, so a cluster is never seen only from its edge.
		for across: Vector3 in [side, way.cross(side).normalized()]:
			flowers.append({"at": _nodes[i], "way": way, "side": across, "is_flower": true,
					"size": size, "tint": tint})
	# Spread evenly between the leaves, because distant trees use only the first part of the list.
	var leaves := _twigs
	_twigs = []
	var used := 0
	for i in leaves.size():
		_twigs.append(leaves[i])
		while used < flowers.size() and used * leaves.size() <= i * flowers.size():
			_twigs.append(flowers[used])
			used += 1


func _picture_of(twig: Dictionary) -> Rect2:
	return FLOWERS if twig.has("is_flower") else LEAVES
