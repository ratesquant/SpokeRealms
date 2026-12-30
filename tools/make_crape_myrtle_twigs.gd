extends "res://tools/scan_photographer.gd"
## Makes textures/trees/crape_myrtle_twigs.png (left: a twig with leaves, right: a flower cluster)
## from a 3D scan of a real crape myrtle, see textures/trees/SOURCE.txt and scan_photographer.gd:
## godot --path <project> --script res://tools/make_crape_myrtle_twigs.gd -- <folder with scene.gltf>

const PETAL_RED := 0.32      # average red of the petals in the scan, linear
const BRIGHTEST := 1.6       # as in blossom_leaves.gdshader


func _run() -> void:
	_make(["leaf1", "QS1310"], [_leafy_twig, _flower_cluster], "res://textures/trees/crape_myrtle_twigs.png")


## A branch with side branches, each full of the scanned twig. Upper sides of the leaves are
## dark in the scan and undersides light, as on a real tree in the sun.
func _leafy_twig() -> Image:
	var twig := _empty()
	var places: Array[Vector3] = []  # x, y in shares of the picture, z = angle
	for i in 7:
		var side := 1.0 if i % 2 == 0 else -1.0
		var from := Vector2(0.5, 0.93 - 0.105 * i)
		var angle := side * _random.randf_range(0.85, 1.15)
		var length := 0.37 - 0.028 * i
		_draw_line(twig, from, from + Vector2.UP.rotated(angle) * length, 5.0)
		for k in 3:
			var at := from + Vector2.UP.rotated(angle) * length * (0.35 + 0.325 * k)
			places.append(Vector3(at.x, at.y, angle + _random.randf_range(-0.5, 0.5)))
	_draw_line(twig, Vector2(0.5, 1.0), Vector2(0.5, 0.16), 8.0)
	for i in 4:
		places.append(Vector3(0.5, 0.75 - 0.18 * i, _random.randf_range(-0.5, 0.5)))
	for i in range(places.size() - 1, 0, -1):
		var j := _random.randi_range(0, i)
		var swapped := places[i]
		places[i] = places[j]
		places[j] = swapped
	for place in places:
		var is_top := _random.randf() < 0.6
		var turn := _random.randf_range(-0.5, 0.5) + (0.0 if is_top else PI)
		var way := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, _random.randf_range(-0.5, 0.2))
		var shade := _random.randf_range(0.85, 1.1)
		var tint := Color(1.05, 1.95, 1.2) if is_top else Color(0.75, 1.0, 0.8)
		await _add(twig, 0, way, place, 0.29 * _random.randf_range(0.85, 1.1), 9.5, tint * shade)
	return twig


## A cone of many small clusters, wide below and narrow at the top.
func _flower_cluster() -> Image:
	var cluster := _empty()
	_draw_line(cluster, Vector2(0.5, 1.0), Vector2(0.5, 0.4), 7.0)
	var rows: Array[Vector2i] = [Vector2i(3, 0), Vector2i(4, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(2, 4), Vector2i(1, 5)]
	for row in rows:
		for i in row.x:
			var across := (i - (row.x - 1) / 2.0) * 0.19
			var at := Vector2(0.5 + across + _random.randf_range(-0.03, 0.03), 0.78 - 0.12 * row.y + _random.randf_range(-0.03, 0.03) + 0.12 * absf(across))
			var way := Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf_range(-1.1, -0.3))
			# Less light reaches the lower part.
			await _add(cluster, 1, way, Vector3(at.x, at.y, 2.2 * across), 0.32 * _random.randf_range(0.9, 1.1), 7.6,
					Color.WHITE * lerpf(0.82, 1.08, row.y / 5.0))
	return cluster


## In the flower half, blue is how bright a petal is, whatever its color in the game, and
## everything else has no blue. So the colors stay clean in smaller copies of the picture too.
func _change(color: Color, part: int) -> Color:
	if part == 0:
		return color
	var linear := color.srgb_to_linear()
	if linear.r > 1.5 * linear.g and linear.b > 0.10 * linear.r:
		return Color(0.0, 0.0, clampf(linear.r / PETAL_RED, 0.6, BRIGHTEST) / BRIGHTEST).linear_to_srgb()
	return Color(color.r, color.g, 0.0)
