extends RefCounted
## Grows a leafy tree with "space colonization": points are scattered through the crown,
## and branches keep growing towards the nearest points until all are reached.
## The same seed always gives the same tree. The game only loads the finished meshes.

const REACH := 4.0           # m, how far away a point still attracts a branch
const TIP_RADIUS := 0.011    # m
const THICKENING := 2.05     # how branch radii add up where they join

## Share of the twigs kept, how much larger they get, thinnest branch in m, branch sides.
var details: Dictionary[String, Array] = {
	"near": [1.0, 1.0, 0.0, 7],
	"mid": [0.36, 1.5, 0.04, 5],
	"far": [0.07, 3.0, 0.12, 4],
}

# Another kind of tree sets these first, see crape_myrtle_grower.gd.
var step := 0.32             # m, length of one piece of branch
var reached := 0.65          # m, closer than this a point is used up
var point_count := 760
var trunk_height := 3.2      # m to the first branches
var card := 0.85             # m, size of one leafy twig
var lowest_leaf := 3.45      # m, keeps the road below the branches clear
var lowest_near_trunk := 2.9
var foot := 0.45             # how much the roots widen the trunk

var crown_center := Vector3.ZERO
var crown_radius := Vector3.ZERO

var _nodes := PackedVector3Array()
var _parents := PackedInt32Array()
var _children: Array[PackedInt32Array] = []
var _radii := PackedFloat32Array()
var _twigs: Array[Dictionary] = []
var _random := RandomNumberGenerator.new()


func grow(tree_seed: int) -> void:
	_random.seed = tree_seed
	_set_crown()
	_add_trunk()
	_grow_branches(_scatter_points())
	_set_radii()
	_place_twigs()


func _set_crown() -> void:
	crown_radius = Vector3(_random.randf_range(3.2, 3.8), _random.randf_range(3.3, 4.2),
			_random.randf_range(3.2, 3.8))
	crown_center = Vector3(_random.randf_range(-0.4, 0.4), 3.9 + 0.75 * crown_radius.y,
			_random.randf_range(-0.4, 0.4))


func _add_node(at: Vector3, parent: int) -> int:
	_nodes.append(at)
	_parents.append(parent)
	_children.append(PackedInt32Array())
	if parent >= 0:
		_children[parent].append(_nodes.size() - 1)
	return _nodes.size() - 1


func _add_trunk() -> void:
	var lean := Vector3(_random.randf_range(-0.12, 0.12), 1.0, _random.randf_range(-0.12, 0.12))
	var at := Vector3(0.0, -0.5, 0.0)  # starts below the ground, for slopes
	var last := _add_node(at, -1)
	while at.y < trunk_height:
		lean += Vector3(_random.randf_range(-0.09, 0.09), 0.0, _random.randf_range(-0.09, 0.09))
		at += lean.normalized() * step
		last = _add_node(at, last)


## Lumps in the outline make every crown different.
func _scatter_points() -> PackedVector3Array:
	var lumps := PackedVector3Array()
	for i in 9:
		lumps.append(_random_direction())
	var points := PackedVector3Array()
	while points.size() < point_count:
		var way := _random_direction()
		var outline := 0.72
		for lump in lumps:
			outline = maxf(outline, 0.72 + 0.34 * smoothstep(0.55, 1.0, way.dot(lump)))
		var at := crown_center + way * crown_radius * outline * _random.randf() ** 0.45
		if at.y > lowest_leaf + 0.25:
			points.append(at)
	return points


func _random_direction() -> Vector3:
	var up := _random.randf_range(-1.0, 1.0)
	var turn := _random.randf() * TAU
	var flat := sqrt(1.0 - up * up)
	return Vector3(flat * cos(turn), up, flat * sin(turn))


func _grow_branches(points: PackedVector3Array) -> void:
	# Remember the nearest node of each point, and compare it only with new nodes.
	var nearest := PackedInt32Array()
	var distances := PackedFloat32Array()
	nearest.resize(points.size())
	distances.resize(points.size())
	distances.fill(INF)
	var checked := 0
	for turn in 80:
		for node in range(checked, _nodes.size()):
			for p in points.size():
				var distance := points[p].distance_to(_nodes[node])
				if distance < distances[p]:
					distances[p] = distance
					nearest[p] = node
		checked = _nodes.size()
		var pull: Dictionary[int, Vector3] = {}
		for p in points.size():
			if distances[p] > reached and (distances[p] < REACH or turn < 6):
				var node := nearest[p]
				pull[node] = pull.get(node, Vector3.ZERO) \
						+ (points[p] - _nodes[node]) / distances[p]
		if pull.is_empty():
			return
		for node in pull:
			if _children[node].size() >= 3:
				continue
			var way := pull[node].normalized() + 0.22 * _random_direction()
			way.y += 0.08
			var at := _nodes[node] + way.normalized() * step
			var is_new := true
			for child in _children[node]:
				is_new = is_new and _nodes[child].distance_to(at) > 0.35 * step
			if is_new:
				_add_node(at, node)


## Leonardo's rule: a branch is about as thick as everything growing from it together.
func _set_radii() -> void:
	_radii.resize(_nodes.size())
	for i in range(_nodes.size() - 1, -1, -1):  # children always come after their parent
		var sum := 0.0
		for child in _children[i]:
			sum += _radii[child] ** THICKENING
		_radii[i] = maxf(TIP_RADIUS, sum ** (1.0 / THICKENING))
	# Roots widen the foot of the trunk.
	for i in _nodes.size():
		if _nodes[i].y < 0.8 and _parents[i] < 6:
			_radii[i] *= 1.0 + foot * (1.0 - clampf(_nodes[i].y / 0.8, 0.0, 1.0)) ** 2.0


func _place_twigs() -> void:
	for i in _nodes.size():
		if _radii[i] > 2.3 * TIP_RADIUS or _nodes[i].y < trunk_height:
			continue
		var along := (_nodes[i] - _nodes[_parents[i]]).normalized()
		var outward := ((_nodes[i] - crown_center) / crown_radius).normalized()
		for k in 3 if _children[i].is_empty() else 1:
			var way := (along + 0.7 * outward + 0.75 * _random_direction()
					+ Vector3(0.0, -0.12, 0.0)).normalized()
			# Faces the sky more than the side, as real leaves do.
			var face := (Vector3.UP + 0.6 * outward + 0.7 * _random_direction()).normalized()
			var side := way.cross(face).normalized()
			_twigs.append({"at": _nodes[i], "way": way, "side": side,
					"size": card * _random.randf_range(0.8, 1.2), "tint": _random.randf()})
	# Mixed order, so keeping only the first part thins the whole crown evenly.
	for i in range(_twigs.size() - 1, 0, -1):
		var j := _random.randi_range(0, i)
		var swapped := _twigs[i]
		_twigs[i] = _twigs[j]
		_twigs[j] = swapped


## Surface 0 is bark, surface 1 is leaves.
func mesh(detail: String) -> ArrayMesh:
	var settings: Array = details[detail]
	var result := _bark_mesh(settings[2], settings[3])
	_add_leaves(result, int(_twigs.size() * settings[0]), settings[1])
	return result


func _bark_mesh(thinnest: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	var starts: Array[Vector2i] = [Vector2i(-1, 0)]  # parent, first node
	while not starts.is_empty():
		var start: Vector2i = starts.pop_back()
		var chain := PackedInt32Array()
		if start.x >= 0:
			chain.append(start.x)
		var node := start.y
		while node >= 0:
			chain.append(node)
			var next := -1
			for child in _children[node]:
				if _radii[child] >= thinnest and (next < 0 or _radii[child] > _radii[next]):
					next = child
			for child in _children[node]:
				if child != next and _radii[child] >= thinnest:
					starts.append(Vector2i(node, child))
			node = next
		count = _add_tube(st, chain, start.x >= 0, sides, count)
	st.generate_tangents()
	return st.commit()


func _add_tube(st: SurfaceTool, chain: PackedInt32Array, is_side_branch: bool, most_sides: int,
		first: int) -> int:
	if chain.size() < 2:
		return first
	var thickest := _radii[chain[1 if is_side_branch else 0]]
	var sides := clampi(3 + int(thickest / 0.02), 3, most_sides)
	var repeats := maxi(1, roundi(TAU * thickest / 0.55))
	var side := Vector3.RIGHT
	var length := 0.0
	var rings := 0
	for k in chain.size():
		# Thin twigs need fewer rings.
		if k % 2 == 1 and k < chain.size() - 1 and thickest < 0.05:
			continue
		var at := _nodes[chain[k]]
		var from := _nodes[chain[maxi(0, k - 1)]]
		var to := _nodes[chain[mini(chain.size() - 1, k + 1)]]
		var along := (to - from).normalized()
		length += at.distance_to(from)
		side = (side - along * side.dot(along)).normalized()
		if side.length() < 0.5:
			side = along.cross(Vector3.UP).normalized()
		var other := along.cross(side)
		var radius := minf(_radii[chain[k]], thickest) if is_side_branch else _radii[chain[k]]
		for j in sides + 1:
			var turn := TAU * j / sides
			var normal := side * cos(turn) + other * sin(turn)
			st.set_color(Color(_light_at(at), _sway_at(at), 0.5))
			st.set_normal(normal)
			st.set_uv(Vector2(float(j) / sides * repeats, -length / 1.1))
			st.add_vertex(at + normal * radius)
		if rings > 0:
			for j in sides:
				var a := first + (rings - 1) * (sides + 1) + j
				var b := a + sides + 1
				for index: int in [a, a + 1, b + 1, a, b + 1, b]:
					st.add_index(index)
		rings += 1
	return first + rings * (sides + 1)


func _add_leaves(to: ArrayMesh, count: int, growth: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var twig := _twigs[i]
		var size: float = twig["size"] * growth
		var base: Vector3 = twig["at"] - twig["way"] * 0.1 * size
		var tip: Vector3 = base + twig["way"] * size
		var side: Vector3 = twig["side"] * size / 2.0
		var corners: Array[Vector3] = [base - side, base + side, tip + side, tip - side]
		var lowest := minf(minf(corners[0].y, corners[1].y), minf(corners[2].y, corners[3].y))
		var from_trunk := Vector2(tip.x, tip.z).length()
		var limit := lerpf(lowest_near_trunk, lowest_leaf, smoothstep(0.8, 1.6, from_trunk))
		var lift := Vector3.UP * maxf(0.0, limit - lowest)
		var area := _picture_of(twig)
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in 4:
			var at := corners[k] + lift
			# Rounded normals light the crown as one soft shape instead of loose cards.
			var normal := ((at - crown_center) / crown_radius + Vector3(0, 0.35, 0)).normalized()
			st.set_color(Color(_light_at(at), _sway_at(at), twig["tint"]))
			st.set_normal(normal)
			st.set_uv(area.position + uvs[k] * area.size)
			st.add_vertex(at)
		for index: int in [0, 1, 2, 0, 2, 3]:
			st.add_index(i * 4 + index)
	st.commit(to)


## The part of the texture for a twig.
func _picture_of(_twig: Dictionary) -> Rect2:
	return Rect2(0, 0, 1, 1)


## Less daylight reaches the inside and the underside of the crown.
func _light_at(at: Vector3) -> float:
	var inside := (at - crown_center) / crown_radius
	if at.y < trunk_height - 0.6:
		return 0.85
	return clampf(0.42 + 0.55 * smoothstep(0.3, 1.0, inside.length()) + 0.1 * inside.y, 0.35, 1.0)


func _sway_at(at: Vector3) -> float:
	var from_trunk := Vector2(at.x, at.z).length() / crown_radius.x
	return clampf(smoothstep(2.0, 9.0, at.y) * 0.4 + 0.6 * from_trunk * smoothstep(2.0, 4.0, at.y),
			0.0, 1.0)
