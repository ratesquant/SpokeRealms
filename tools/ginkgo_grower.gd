extends "res://tools/tree_grower.gd"
## Grows a ginkgo in autumn: one straight trunk, a tall and rather narrow crown, and branches
## that rise at a steep angle. Both halves of its picture are a branch full of golden leaves.

var spare := 0.2             # share of the branches without leaves
var trunk_share := 0.45      # how far the trunk goes up in the upper half of the crown
var widest := 1.12           # shape of the crown
var narrowest := 0.62


func _init() -> void:
	step = 0.3
	reached = 0.55
	point_count = 720
	trunk_height = 2.3
	card = 0.95
	lowest_leaf = 2.5
	lowest_near_trunk = 2.2
	foot = 0.25
	details = {
		"near": [1.0, 1.0, 0.0, 7],
		"mid": [0.42, 1.42, 0.035, 5],
		"far": [0.10, 2.6, 0.06, 3],
	}


func _set_crown() -> void:
	crown_radius = Vector3(_random.randf_range(1.9, 2.4), _random.randf_range(3.0, 3.7), _random.randf_range(1.9, 2.4))
	crown_center = Vector3(_random.randf_range(-0.15, 0.15), 2.2 + 0.93 * crown_radius.y, _random.randf_range(-0.15, 0.15))


## Up through most of the crown, so the branches leave it one above another.
func _add_trunk() -> void:
	var at := Vector3(0.0, -0.5, 0.0)
	var last := _add_node(at, -1)
	var lean := Vector3(_random.randf_range(-0.05, 0.05), 1.0, _random.randf_range(-0.05, 0.05))
	while at.y < crown_center.y + trunk_share * crown_radius.y:
		lean += Vector3(_random.randf_range(-0.05, 0.05), 0.0, _random.randf_range(-0.05, 0.05))
		at += lean.normalized() * step
		last = _add_node(at, last)


## Wide below and pointed at the top.
func _scatter_points() -> PackedVector3Array:
	var points := super()
	for i in points.size():
		var height := (points[i].y - crown_center.y) / crown_radius.y
		var width := lerpf(widest, narrowest, smoothstep(-0.5, 1.0, height))
		points[i].x = crown_center.x + (points[i].x - crown_center.x) * width
		points[i].z = crown_center.z + (points[i].z - crown_center.z) * width
	return points


func _place_twigs() -> void:
	super()
	_twigs = _twigs.slice(int(spare * _twigs.size()))
	for i in _twigs.size():
		var twig := _twigs[i]
		twig["half"] = i % 2
		# Faces outward more than up, or many are seen from their edge and look like spikes.
		var outward: Vector3 = ((twig["at"] - crown_center) * Vector3(1.0, 0.3, 1.0)).normalized()
		var way: Vector3 = (twig["way"] + Vector3(0.0, 0.35, 0.0)).normalized()
		var face: Vector3 = (outward + 0.35 * Vector3.UP + 0.45 * _random_direction()).normalized()
		twig["way"] = way
		twig["side"] = way.cross(face).normalized()


func _picture_of(twig: Dictionary) -> Rect2:
	return Rect2(0.5 * twig["half"], 0.0, 0.5, 1.0)
