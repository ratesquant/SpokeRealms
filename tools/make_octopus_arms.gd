extends SceneTree
## Prepares the octopuses for moving. Finds their arms, and writes into UV2 of every corner how far along
## an arm it is (0 at the body, 1 at the tip) and which arm it is (0 to 1 around the body), so that the
## shaders can bend them. Also makes <kind>_swimming.res: the arms are stretched out behind the body,
## which points ahead (-z), as real ones swim. Not of the small blue one, whose arms are too short.
## Only needed after changing this script or converting the octopuses again:
## godot --headless --path <project> --script res://tools/make_octopus_arms.gd

const FOLDER := "res://models/sea/%s.res"
const LEAST_ARM := 0.35      # m, shorter bumps are not arms
const TOUCHES := 0.012       # m between two skins
const NODES := 16            # along the middle of an arm
const BENDS_WITHIN := 0.4    # share of an arm where it turns to the back
const SPREAD := 0.20         # of the arms while swimming, to the outside

var _points: PackedVector3Array
var _owner := PackedInt32Array()        # corner of the surface -> point without doubles
var _places: Array[Vector3] = []        # of the points without doubles
var _next: Array[Dictionary] = []       # neighbours and m to them
var _far := PackedFloat32Array()        # m along the skin from the top of the body


func _initialize() -> void:
	for kind in SeaProps.OCTOPUSES:
		_convert(kind)
	quit()


func _convert(kind: String) -> void:
	var mesh: ArrayMesh = load(FOLDER % kind)
	var arrays := mesh.surface_get_arrays(0)
	_points = arrays[Mesh.ARRAY_VERTEX]
	_connect(arrays[Mesh.ARRAY_INDEX])
	_measure()
	var best := _find_arms()
	var arms: Array = best[0]
	var begin: float = best[1]
	# Around the body, so that neighbours have numbers next to each other.
	arms.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return _angle(a) < _angle(b))
	var along := PackedFloat32Array()
	var number := PackedInt32Array()
	along.resize(_places.size())
	number.resize(_places.size())
	number.fill(-1)
	var lengths := PackedFloat32Array()
	for i in arms.size():
		var longest := 0.0
		for p: int in arms[i]:
			longest = maxf(longest, _far[p] - begin)
		lengths.append(snappedf(longest, 0.01))
		for p: int in arms[i]:
			along[p] = (_far[p] - begin) / longest
			number[p] = i
	var uvs := PackedVector2Array()
	for corner in _points.size():
		var p := _owner[corner]
		uvs.append(Vector2(along[p], maxf(number[p], 0.0) / arms.size()))
	arrays[Mesh.ARRAY_TEX_UV2] = uvs
	_save(arrays, kind)
	if kind + "_swimming" in SeaLife.ANIMALS:
		_stretch(arrays, arms, along, number, begin)
		_save(arrays, kind + "_swimming")
	print("%s: %d arms, %s m long" % [kind, arms.size(), str(lengths)])


func _connect(index: PackedInt32Array) -> void:
	_owner.clear()
	_places.clear()
	_next.clear()
	var known: Dictionary[Vector3i, int] = {}
	for at in _points:
		var key := Vector3i((at * 5000.0).round())
		if key not in known:
			known[key] = _places.size()
			_places.append(at)
			_next.append({})
		_owner.append(known[key])
	for i in range(0, index.size(), 3):
		for k in 3:
			var a := _owner[index[i + k]]
			var b := _owner[index[i + (k + 1) % 3]]
			if a != b:
				_next[a][b] = _places[a].distance_to(_places[b])
				_next[b][a] = _next[a][b]
	_join()


## The model has several skins, for example a row of suckers. Each one is tied to the nearest other one,
## or it would not move along.
func _join() -> void:
	var skins: Array[PackedInt32Array] = []
	var seen: Dictionary[int, bool] = {}
	for i in _places.size():
		if i not in seen:
			var skin := PackedInt32Array([i])
			seen[i] = true
			var at := 0
			while at < skin.size():
				for other: int in _next[skin[at]]:
					if other not in seen:
						seen[other] = true
						skin.append(other)
				at += 1
			skins.append(skin)
	skins.sort_custom(func(a: PackedInt32Array, b: PackedInt32Array) -> bool: return a.size() > b.size())
	var tied := skins[0].duplicate()
	var loose := skins.slice(1)
	while not loose.is_empty():
		var best := [INF, 0, 0, 0]  # the nearest loose skin first
		for k in loose.size():
			for a in loose[k]:
				for b in tied:
					var away := _places[a].distance_squared_to(_places[b])
					if away < best[0]:
						best = [away, k, a, b]
		# At every point that touches, so that it moves as one.
		for a in loose[best[1]]:
			for b in tied:
				var away := _places[a].distance_to(_places[b])
				if away <= maxf(sqrt(best[0]), TOUCHES):
					_next[a][b] = away
					_next[b][a] = away
		tied.append_array(loose[best[1]])
		loose.remove_at(best[1])
	print("  %d skins" % skins.size())


func _measure() -> void:
	var top := 0
	for i in _places.size():
		if _places[i].y > _places[top].y:
			top = i
	_far.resize(_places.size())
	_far.fill(INF)
	_far[top] = 0.0
	var open: Dictionary[int, bool] = {top: true}
	while not open.is_empty():
		var nearest := -1
		for i: int in open:
			if nearest < 0 or _far[i] < _far[nearest]:
				nearest = i
		open.erase(nearest)
		for other: int in _next[nearest]:
			var way: float = _far[nearest] + _next[nearest][other]
			if way < _far[other]:
				_far[other] = way
				open[other] = true


## Cuts the skin at one distance from the top: what is left beyond falls apart into the arms. Takes the
## nearest cut that gives the most arms. Returns the arms and the distance.
func _find_arms() -> Array:
	var furthest := 0.0
	for far in _far:
		if far < INF:
			furthest = maxf(furthest, far)
	var best: Array = [[], 0.0]
	for step in range(10, 95):
		var begin := furthest * step / 100.0
		var arms: Array = []
		var seen: Dictionary[int, bool] = {}
		for i in _places.size():
			if i in seen or _far[i] <= begin or _far[i] == INF:
				continue
			var part := PackedInt32Array([i])
			seen[i] = true
			var at := 0
			var longest := 0.0
			while at < part.size():
				longest = maxf(longest, _far[part[at]] - begin)
				for other: int in _next[part[at]]:
					if other not in seen and _far[other] > begin:
						seen[other] = true
						part.append(other)
				at += 1
			if longest > LEAST_ARM:
				arms.append(part)
		if arms.size() > best[0].size():
			best = [arms, begin]
	return best


func _angle(arm: PackedInt32Array) -> float:
	var sum := Vector3.ZERO
	for p in arm:
		sum += _places[p]
	return fposmod(atan2(sum.x, sum.z), TAU)


## Every arm keeps its thickness and its skin, only the line in its middle gets another shape.
func _stretch(arrays: Array, arms: Array, along: PackedFloat32Array, number: PackedInt32Array, begin: float) -> void:
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var points := _points.duplicate()
	# The body: from the middle of where the arms begin to the middle of its skin.
	var hub := Vector3.ZERO
	var body := Vector3.ZERO
	var near_hub := 0
	var on_body := 0
	for p in _places.size():
		if number[p] >= 0 and along[p] < 0.12:
			hub += _places[p]
			near_hub += 1
		elif _far[p] < 0.6 * begin:
			body += _places[p]
			on_body += 1
	hub /= near_hub
	body /= on_body
	var back := (hub - body).normalized()
	var lines: Array = []
	for i in arms.size():
		lines.append(_lines(arms[i], along, back, hub))
	var level := Basis(Quaternion(back, Vector3.BACK))
	for corner in points.size():
		var i := number[_owner[corner]]
		var turn := level
		var at := points[corner]
		if i >= 0:
			var share := along[_owner[corner]] * (NODES - 1)
			var k := mini(int(share), NODES - 2)
			var old: Transform3D = lines[i][0][k].interpolate_with(lines[i][0][k + 1], share - k)
			var new: Transform3D = lines[i][1][k].interpolate_with(lines[i][1][k + 1], share - k)
			at = new * (old.affine_inverse() * at)
			turn = level * new.basis * old.basis.inverse()
		points[corner] = level * (at - hub.lerp(body, 0.4))
		normals[corner] = (turn * normals[corner]).normalized()
		var tangent := (turn * Vector3(tangents[4 * corner], tangents[4 * corner + 1], tangents[4 * corner + 2])).normalized()
		for axis in 3:
			tangents[4 * corner + axis] = tangent[axis]
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents


## Places along the middle of an arm, as it is and as it will be, each with a direction to measure from.
func _lines(arm: PackedInt32Array, along: PackedFloat32Array, back: Vector3, hub: Vector3) -> Array:
	var middles: Array[Vector3] = []
	for k in NODES:
		var sum := Vector3.ZERO
		var weight := 0.0
		for p in arm:
			var near := exp(-pow((along[p] * (NODES - 1) - k) / 0.8, 2.0))
			sum += _places[p] * near
			weight += near
		middles.append(sum / maxf(weight, 1e-6))
	var from := (middles[1] - middles[0]).normalized()
	var outward := middles[0] - hub
	outward = (outward - outward.dot(back) * back).normalized()
	var goal := (back + SPREAD * outward).normalized()
	var old: Array[Transform3D] = []
	var new: Array[Transform3D] = []
	var old_turn := Basis.looking_at(from, Vector3.UP if absf(from.y) < 0.9 else Vector3.RIGHT)
	var new_turn := old_turn
	var at := middles[0]
	var was_old := from
	var was_new := from
	for k in NODES:
		var ahead := (middles[mini(k + 1, NODES - 1)] - middles[maxi(k - 1, 0)]).normalized() if k > 0 else from
		old_turn = Basis(Quaternion(was_old, ahead)) * old_turn
		was_old = ahead
		old.append(Transform3D(old_turn, middles[k]))
		var to := from.slerp(goal, smoothstep(0.0, BENDS_WITHIN, k / (NODES - 1.0))).normalized()
		new_turn = Basis(Quaternion(was_new, to)) * new_turn
		was_new = to
		if k > 0:
			at += to * middles[k].distance_to(middles[k - 1])
		new.append(Transform3D(new_turn, at))
	return [old, new]


## With lighter levels that Godot picks by the size on the screen.
func _save(arrays: Array, name: String) -> void:
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, -1.0, [])
	ResourceSaver.save(mesh.get_mesh(), FOLDER % name, ResourceSaver.FLAG_COMPRESS)
