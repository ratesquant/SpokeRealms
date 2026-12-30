extends "res://tools/scan_photographer.gd"
## Makes textures/trees/holly_twigs.png, two branches with dark leaves and red berries, from a
## 3D scan of a real Japanese holly; see textures/trees/SOURCE.txt and scan_photographer.gd:
## godot --path <project> --script res://tools/make_holly_twigs.gd -- <folder with scene.gltf>

const TWIG := 0.40           # share of the picture
const FRAME := 1.1           # photographed area, compared with the longest side of the scan
const BERRIES := 11          # more groups of berries in each picture, larger than life
const FROM_ABOVE := -1.2     # radians; the scanned twig lies flat

var _only_berries := false


func _run() -> void:
	_make(["QS1496"], [_branch.bind(1.0), _branch.bind(-1.0)], "res://textures/trees/holly_twigs.png")


func _branch(first_side: float) -> Image:
	var branch := _empty()
	var places: Array[Vector3] = [Vector3(0.5, 0.2, 0.0), Vector3(0.5, 0.42, 0.3 * first_side), Vector3(0.5, 0.64, -0.3 * first_side)]
	_draw_line(branch, Vector2(0.5, 1.0), Vector2(0.5, 0.2), 9.0)
	for i in 6:
		var start := Vector2(0.5, 0.92 - 0.115 * i)
		var angle := first_side * (1.0 if i % 2 == 0 else -1.0) * _random.randf_range(0.85, 1.15)
		var end := start + Vector2.UP.rotated(angle) * (0.36 - 0.02 * i)
		_draw_line(branch, start, end, 6.0)
		for share: float in [0.45, 0.9]:
			var at := start.lerp(end, share)
			places.append(Vector3(at.x, at.y, angle + _random.randf_range(-0.3, 0.3)))
	places.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	for place in places:
		var shade := _random.randf_range(0.85, 1.15)
		await _add(branch, 0, _way(), place, TWIG * _random.randf_range(0.9, 1.1), FRAME * _lengths[0], Color(1.15, 1.35, 1.1) * shade)
	# The berries of the scan are hardly visible from the road.
	var leaves: Image = branch.duplicate()
	_only_berries = true
	for i in BERRIES:
		var place := Vector3(_random.randf_range(0.32, 0.68), 0.24 + 0.05 * i, _random.randf() * TAU)
		await _add(branch, 0, _way(), place, 2.1 * TWIG, FRAME * _lengths[0], Color.WHITE)
	_only_berries = false
	# None in the air beside the leaves.
	for y in branch.get_height():
		for x in branch.get_width():
			if leaves.get_pixel(x, y).a < 0.5:
				branch.set_pixel(x, y, Color.TRANSPARENT)
	return branch


func _way() -> Basis:
	return Basis(Vector3.UP, PI + _random.randf_range(-0.35, 0.35)) * Basis(Vector3.RIGHT, FROM_ABOVE + _random.randf_range(-0.2, 0.3))


func _change(color: Color, _part: int) -> Color:
	if color.r > 1.9 * color.g and color.r > 0.25:
		return Color(color.r * 1.45, color.g, color.b).clamp()
	return Color.TRANSPARENT if _only_berries else color
