extends "res://tools/scan_photographer.gd"
## Makes textures/trees/magnolia_twigs.png, two bare branches with blossoms, from a 3D scan of a
## real purple magnolia, see textures/trees/SOURCE.txt and scan_photographer.gd:
## godot --path <project> --script res://tools/make_magnolia_twigs.gd -- <folder with scene.gltf>

const BLOSSOM := 0.31        # share of the picture
const FRAME := 1.1           # photographed area, compared with the longest side of the scan
const BASE := Vector3(-0.036, -0.21, 0.077)  # where the blossom sits on its twig, in the same unit

## The end of each side twig: x, y in shares of the picture, and how far its blossom leans.
const BRANCHES: Array[Array] = [
	[Vector3(0.50, 0.24, 0.05), Vector3(0.29, 0.33, -0.35), Vector3(0.71, 0.35, 0.4), Vector3(0.45, 0.46, -0.1),
			Vector3(0.15, 0.53, -0.65), Vector3(0.86, 0.58, 0.7), Vector3(0.64, 0.60, 0.25), Vector3(0.31, 0.67, -0.4), Vector3(0.75, 0.80, 0.6)],
	[Vector3(0.43, 0.25, -0.15), Vector3(0.65, 0.29, 0.3), Vector3(0.21, 0.42, -0.5), Vector3(0.54, 0.47, 0.1),
			Vector3(0.84, 0.48, 0.6), Vector3(0.36, 0.59, -0.3), Vector3(0.14, 0.70, -0.7), Vector3(0.71, 0.68, 0.35), Vector3(0.30, 0.83, -0.5)],
]


func _run() -> void:
	_make(["QS1656"], [_branch.bind(0), _branch.bind(1)], "res://textures/trees/magnolia_twigs.png")


func _branch(number: int) -> Image:
	var branch := _empty()
	var ends := BRANCHES[number]
	_draw_line(branch, Vector2(0.5, 1.0), Vector2(ends[0].x, ends[0].y), 9.0)
	for end: Vector3 in ends.slice(1):
		# A side twig first grows sideways, then turns up towards its blossom.
		var joint := minf(0.97, end.y + 0.06 + 0.5 * absf(end.x - 0.5))
		var from := Vector2(lerpf(ends[0].x, 0.5, joint), joint)
		var bend := from.lerp(Vector2(end.x, end.y), 0.75) + Vector2(0.0, 0.025)
		_draw_line(branch, from, bend, 6.0)
		_draw_line(branch, bend, Vector2(end.x, end.y - 0.01), 4.5)
	for i in range(ends.size() - 1, -1, -1):
		# Some are seen from the side, others a little from above, into the blossom.
		var way := Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf_range(-0.75, 0.0))
		var size := BLOSSOM * _random.randf_range(0.85, 1.1)
		var turned := way * Basis(Vector3.BACK, ends[i].z)
		var base := Vector2(BASE.dot(turned.x), -BASE.dot(turned.y)) / FRAME * size * 1.15
		await _add(branch, 0, way, Vector3(ends[i].x - base.x, ends[i].y - base.y, ends[i].z), size, FRAME * _lengths[0])
	return branch


## Leaves out the twig of the scan: brown is neither pink nor green.
func _change(color: Color, _part: int) -> Color:
	var linear := color.srgb_to_linear()
	var is_deep_pink := linear.r > 0.22 and linear.r > 2.6 * linear.g
	var is_pale := linear.r > 0.38 and linear.b > 0.42 * linear.r
	return color if is_deep_pink or is_pale or linear.g > 1.02 * linear.r else Color(0, 0, 0, 0)
