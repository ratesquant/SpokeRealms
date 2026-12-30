extends "res://tools/scan_photographer.gd"
## Makes textures/trees/ginkgo_twigs.png, two branches full of golden leaves, from a 3D scan of
## real ginkgo leaves, and textures/leaves/ginkgo.png, 16 single leaves for the ground; see textures/trees/SOURCE.txt and scan_photographer.gd:
## godot --path <project> --script res://tools/make_ginkgo_twigs.gd -- <folder with scene.gltf>

const LEAF := 0.215          # share of the picture, with its stem
const FRAME := 1.1           # photographed area, compared with the longest side of the scan
const BASE := Vector3(0.131, 0.395, 0.091)  # end of the stem, in the same unit
const BUNCH := 6             # leaves that hang from one place


func _run() -> void:
	_make(["QS1326"], [_branch.bind(1.0), _branch.bind(-1.0)], "res://textures/trees/ginkgo_twigs.png")



## The scan also has fruits and a green leaf, close to the yellow one.
func _load_scan(folder: String, parts: Array[String]) -> void:
	super(folder, parts)
	for other in ["fruit*", "leafGreen*"]:
		for node: Node3D in _viewport.find_children(other, "", true, false):
			node.visible = false


func _branch(first_side: float) -> Image:
	var branch := _empty()
	var places: Array[Vector2] = []
	var from := Vector2(0.5, 1.0)
	var to := Vector2(0.5 + 0.03 * first_side, 0.15)
	_draw_line(branch, from, to, 9.0)
	for i in 7:
		var start := from.lerp(to, 0.08 + 0.125 * i)
		var angle := first_side * (1.0 if i % 2 == 0 else -1.0) * _random.randf_range(0.8, 1.15)
		var end := start + Vector2.UP.rotated(angle) * (0.40 - 0.025 * i)
		_draw_line(branch, start, end, 5.0)
		for share: float in [0.35, 0.68, 1.0]:
			places.append(start.lerp(end, share))
	for share: float in [0.3, 0.55, 0.8, 1.0]:
		places.append(from.lerp(to, share))
	# The highest first, so bunches hang over those above them.
	places.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for place in places:
		for i in BUNCH:
			# Spread like a fan, most of them hanging.
			var lean := lerpf(-1.7, 1.7, (i + _random.randf()) / BUNCH)
			var way := Basis(Vector3.UP, _random.randf_range(-0.8, 0.8) + (PI if _random.randf() < 0.3 else 0.0)) \
					* Basis(Vector3.RIGHT, _random.randf_range(-0.7, 0.2))
			var size := LEAF * _random.randf_range(0.8, 1.15)
			var turned := way * Basis(Vector3.BACK, lean)
			var base := Vector2(BASE.dot(turned.x), -BASE.dot(turned.y)) / FRAME * size * 1.15
			var shade := _random.randf_range(0.82, 1.12)
			var tint := Color(1.06, _random.randf_range(1.08, 1.24), 0.62) * shade
			await _add(branch, 0, way, Vector3(place.x - base.x, place.y - base.y, lean), size, FRAME * _lengths[0], tint)
	return branch


## Sixteen leaves in rows of four, seen from above, on either side.
func _make_more() -> void:
	var leaves := _empty()
	for i in 16:
		var way := Basis(Vector3.UP, PI * (i % 2) + _random.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, _random.randf_range(-0.4, 0.2))
		var middle := Vector3((i % 4 + 0.5) / 4.0, (floorf(i / 4.0) + 0.5) / 4.0, _random.randf() * TAU)
		var tint := Color(1.06, _random.randf_range(1.05, 1.22), 0.62) * _random.randf_range(0.85, 1.1)
		await _add(leaves, 0, way, middle, 0.25 / 1.15, 1.05 * _lengths[0], tint)
	_finish(leaves).save_png("res://textures/leaves/ginkgo.png")
