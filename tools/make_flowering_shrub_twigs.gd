extends "res://tools/scan_photographer.gd"
## Makes textures/shrubs/<kind>.png, two flowering twigs each, from 3D scans of real hydrangeas,
## rhododendrons (azaleas) and camellias, see textures/shrubs/SOURCE.txt and scan_photographer.gd:
## godot --path <project> --script res://tools/make_flowering_shrub_twigs.gd -- <folder> <kind>
## <folder> holds one folder with a scene.gltf for each scan.

const FRAME := 1.1           # photographed area, compared with the longest side of the scan
const LEAVES := 80           # photographs of leaves behind the blossoms, in each half

## Scans with whole green leaves, and the names of the parts that have them.
const LEAF_SCANS: Dictionary[String, Array] = {"hydrangea_blue": ["QS1411"], "camellia_red": ["Result_TS1", "Result_TS2"]}
## scan and part: with the blossom. count: of blossoms, and size: share of the picture. tilt: how far
## they are seen from above, rad. yaw: from which sides. bright: of the blossoms, leaf_light: of the leaves. petal: another color for the petals.
const KINDS: Dictionary[String, Dictionary] = {
	"hydrangea_blue": {"scan": "hydrangea_blue", "part": "QS1411", "count": 17, "size": 0.36, "tilt": Vector2(-1.25, -0.5), "yaw": 3.1,
			"bright": 1.12, "leaves": "hydrangea_blue", "leaf_size": 0.36, "leaf_light": Color(2.3, 1.95, 1.7)},
	"hydrangea_pink": {"scan": "hydrangea_pink", "part": "QS1411", "count": 9, "size": 0.25, "tilt": Vector2(-1.25, -0.4), "yaw": 0.9,
			"bright": 1.0, "leaves": "hydrangea_blue", "leaf_size": 0.36, "leaf_light": Color(2.0, 1.7, 1.4)},
	"rhododendron_purple": {"scan": "azalea_purple", "part": "QS1694", "count": 22, "size": 0.24, "tilt": Vector2(-1.1, -0.1), "yaw": 3.1,
			"bright": 1.45, "leaves": "camellia_red", "leaf_size": 0.17, "leaf_light": Color(1.0, 1.0, 1.0)},
	"rhododendron_pink": {"scan": "azalea_pale", "part": "Q1222", "count": 21, "size": 0.32, "tilt": Vector2(-1.2, -0.1), "yaw": 3.1,
			"bright": 1.0, "leaves": "camellia_red", "leaf_size": 0.17, "leaf_light": Color(1.1, 1.15, 1.0)},
	"camellia_red": {"scan": "camellia_red", "part": "Result_TS1", "count": 19, "size": 0.34, "petal": Color(0.98, 0.28, 0.5), "tilt": Vector2(-0.5, 0.0), "yaw": 0.7,
			"bright": 1.05, "leaves": "camellia_red", "leaf_size": 0.22, "leaf_light": Color(1.1, 1.4, 1.1)},
	"camellia_white": {"scan": "camellia_white", "part": "QS1328", "count": 13, "size": 0.23, "tilt": Vector2(-0.7, 0.0), "yaw": 0.8,
			"bright": 1.12, "leaves": "camellia_red", "leaf_size": 0.22, "leaf_light": Color(1.3, 1.35, 1.25)},
}

var _kind: Dictionary
var _only_leaves := false


func _run() -> void:
	var name := OS.get_cmdline_user_args()[1]
	_kind = KINDS[name]
	var parts: Array[String] = [_kind["part"]]
	_make(parts, [_twig, _twig], "res://textures/shrubs/%s.png" % name)


## The blossom first, then the leaves of another scan.
func _load_scan(folder: String, parts: Array[String]) -> void:
	super(folder.path_join(_kind["scan"]), parts)
	var leaves: Array[String] = []
	leaves.assign(LEAF_SCANS[_kind["leaves"]])
	super(folder.path_join(_kind["leaves"]), leaves)
	for other: Node3D in _viewport.find_children("Result*", "", true, false):
		other.visible = false  # the fruit of the camellia


## A bush seen from close by: leaves first, blossoms in front of them.
func _twig() -> Image:
	var twig := _empty()
	_draw_line(twig, Vector2(0.5, 1.0), Vector2(0.5, 0.5), 9.0)
	for way: float in [-0.75, -0.35, 0.3, 0.7]:
		_draw_line(twig, Vector2(0.5, 0.93), Vector2(0.5 + 0.45 * way, 0.45), 6.0)
	_only_leaves = true
	for i in LEAVES:
		var at := _place(0.11)
		var part := _random.randi_range(1, _parts.size() - 1)
		var way := Basis(Vector3.UP, _random.randf() * TAU) * Basis(Vector3.RIGHT, _random.randf_range(-1.5, -0.95))
		# Darker inside the bush, which is what is drawn first.
		var light := lerpf(0.55, 1.05, float(i) / LEAVES)
		await _add(twig, part, way, Vector3(at.x, at.y, _random.randf() * TAU), _kind["leaf_size"], FRAME * _lengths[part], _kind["leaf_light"] * light)
	_only_leaves = false
	var middles: Array[Vector2] = []
	var apart: float = 0.72 * sqrt(0.55 / _kind["count"])
	for attempt in 3000:
		if middles.size() == _kind["count"]:
			break
		var at := _place(0.14)
		if middles.all(func(other: Vector2) -> bool: return other.distance_to(at) > apart):
			middles.append(at)
	# The lowest first, so the upper ones are in front.
	middles.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y > b.y)
	for at in middles:
		var tilt: Vector2 = _kind["tilt"]
		var way := Basis(Vector3.UP, _random.randf_range(-1.0, 1.0) * _kind["yaw"]) * Basis(Vector3.RIGHT, _random.randf_range(tilt.x, tilt.y))
		var bright: float = _kind["bright"] * _random.randf_range(0.9, 1.04)
		await _add(twig, 0, way, Vector3(at.x, at.y, (at.x - 0.5) * 1.3 + _random.randf_range(-0.25, 0.25)),
				_kind["size"] * _random.randf_range(0.85, 1.1), FRAME * _lengths[0], Color(bright, bright, bright))
	return twig


## Inside the outline of a twig: wide and round at the top, narrow at the bottom.
func _place(edge: float) -> Vector2:
	while true:
		var at := Vector2(_random.randf_range(edge, 1.0 - edge), _random.randf_range(edge, 0.93))
		var half := 0.5 - edge
		var wide := half * (sqrt(maxf(0.0, 1.0 - ((0.42 - at.y) / (0.42 - edge)) ** 2)) if at.y < 0.42 else lerpf(1.0, 0.45, (at.y - 0.42) / 0.51))
		if absf(at.x - 0.5) < wide:
			return at
	return Vector2.ZERO


## Leaves out the color chart of the scans, and the blossoms where only leaves are wanted.
func _change(color: Color, _part: int) -> Color:
	var is_leaf := color.g > 0.97 * color.r and color.g > 1.12 * color.b
	if _only_leaves:
		return color if is_leaf else Color(0, 0, 0, 0)
	# The salmon petals of the scan would turn brown among the leaves in the distance. Not the yellow middle.
	if "petal" in _kind and color.r > 1.35 * color.g and color.g < 1.9 * color.b:
		return color * _kind["petal"]
	return color
