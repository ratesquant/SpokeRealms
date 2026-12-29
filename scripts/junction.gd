class_name Junction
extends RefCounted
## A place where two parts of the road join, part or cross. It is drawn as one piece of asphalt
## whose corners are splines, in place of two strips that lie across each other.
## Purely visual: the rail, and so the ride, does not change.

const CELL := 0.5            # m, smallest squares of the mesh
const BLOCK := 8             # squares along the side of a block that is worked on at a time
const CORNER := 7.0          # m along both edges that a corner is rounded
const LEAST_ISLAND := 30.0   # m2, a smaller piece of grass between the roads becomes asphalt
const LEAST_TURN := 3.0      # degrees, a smaller corner stays
const APART := 14.0          # m between the centre lines where the junction ends
const SHARED := 14.0         # m of it on the road that both parts share
const MORE := 10.0           # m of road beyond the junction that its outline is made from
const GRASS := 5.8           # m, as `across`: the piece ends in the grass
const LIFT := 0.015          # m of that grass above the ground
const AROUND: Array[Vector2i] = [Vector2i.ZERO, Vector2i(1, 0), Vector2i.ONE, Vector2i(0, 1)]
const HALF := TrackView.ROAD_HALF_WIDTH
const EDGE := TrackView.ROAD_HALF_WIDTH + TrackView.ROAD_EDGE

## Samples of the two parts. The first is the one that is ridden first.
var from := [0, 0]
var to := [0, 0]
var outline: Array[PackedVector2Array] = []  # edge of the asphalt, closed
var corners := 0             # rounded ones
var box := Rect2()

var _road: RoadLine
var _first := [0, 0]         # sample of the first point of `_lines`
var _lines: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
var _blocks: Dictionary[Vector2i, Around] = {}  # of BLOCK squares, only near the road
var _parts: Array[Piece] = []
var _gaps: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]  # m to the other part


## a and b: samples of both parts where they are nearest to each other.
func _init(road: RoadLine, a: int, b: int) -> void:
	_road = road
	var middles := [a, b]
	var reach := int(minf(60.0, 0.4 * _apart(a, b) * road.spacing) / road.spacing)
	for part in 2:
		var other := PackedVector2Array()
		for i in range(middles[1 - part] - reach, middles[1 - part] + reach + 1):
			if _exists(i):
				other.append(_point(i))
		from[part] = _end(middles[part], -1, reach, other)
		to[part] = _end(middles[part], 1, reach, other)
	var more := int(MORE / road.spacing)
	for part in 2:
		_first[part] = from[part] - more
		while not _exists(_first[part]):
			_first[part] += 1
		for i in range(_first[part], to[part] + more + 1):
			if _exists(i):
				_lines[part].append(_point(i))
	for part in 2:
		for point in _lines[part]:
			_gaps[part].append(_project(_lines[1 - part], point).y)
	_make_outline()
	box = Rect2(_point(from[0]), Vector2.ZERO)
	for part in 2:
		for i in range(from[part], to[part] + 1):
			box = box.expand(_point(i))
	box = box.grow(GRASS + HALF)
	_look_around()


## True if a part of the road from one sample to another is in it.
func is_on(first: int, last: int) -> bool:
	return range(2).any(func(part: int) -> bool: return from[part] < last and to[part] > first)


## Like the distance to the centre line, but from the rounded edge: HALF at the edge of the
## asphalt. INF if the place is not in this junction.
func across(at: Vector2) -> float:
	var around: Around = _blocks.get(_block(at))
	if around == null:
		return INF
	var places := _places(at, around)
	var near := minf(places[0].y, places[1].y)
	if not _is_inside(places):
		return INF
	return _across(at, near, around.edges)


## Height of the road, or NAN outside the junction. Exactly that of the rail on both centre
## lines, and smooth between them.
func height(at: Vector2) -> float:
	var around: Around = _blocks.get(_block(at))
	if around == null:
		return NAN
	var places := _places(at, around)
	if maxf(places[0].y, places[1].y) > APART or not _is_inside(places):
		return NAN
	return _height(places)


## The asphalt and the grass right beside it, with one surface for each material: the asphalt of
## one road, that of both where they fade into each other (see the shaders), and grass.
## This takes a while. It only reads shared data, so many can be made at the same time.
func prepare(dash_spacing: float) -> void:
	var places: Dictionary[Vector2i, Vertex] = {}  # null outside the junction
	var squares: Array[Vector3i] = []              # corner and size, in cells
	for block in _blocks:
		var around := _blocks[block]
		var get_place := func(key: Vector2i) -> Vertex:
			if key not in places:
				places[key] = _vertex(Vector2(key) * CELL, around, dash_spacing)
			return places[key]
		_divide(Vector3i(block.x * BLOCK, block.y * BLOCK, BLOCK), get_place, squares)
	var used: Dictionary[Vector2i, bool] = {}
	for square in squares:
		for step: Vector2i in AROUND:
			used[Vector2i(square.x, square.y) + step * square.z] = true
	_parts = [Piece.new(), Piece.new(), Piece.new()]
	for square in squares:
		# All around, with the corners of smaller squares beside it, so there are no gaps.
		var ring: Array[Vertex] = []
		for side in 4:
			for k in square.z:
				var key := Vector2i(square.x, square.y) + AROUND[side] * square.z + (AROUND[(side + 1) % 4] - AROUND[side]) * k
				if key in used:
					ring.append(places[key])
		if ring.size() == 4:
			_add_triangle([ring[0], ring[1], ring[3]])
			_add_triangle([ring[1], ring[2], ring[3]])
			continue
		@warning_ignore("integer_division")
		var middle := places[Vector2i(square.x, square.y) + Vector2i.ONE * (square.z / 2)]  # looked at in _divide
		for k in ring.size():
			_add_triangle([middle, ring[k], ring[(k + 1) % ring.size()]])


## Call prepare first.
func mesh(one_road: Material, both: Material, grass: Material) -> ArrayMesh:
	var made := ArrayMesh.new()
	var materials := [one_road, both, grass]
	for i in 3:
		if _parts[i].indices.is_empty():
			continue
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _parts[i].arrays(), [], {},
				Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
				| Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
				| Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		made.surface_set_material(made.get_surface_count() - 1, materials[i])
	_parts.clear()
	return made


## Large squares where everything changes evenly, small ones at curved edges. Triangles that are
## thinner than a pixel in the distance cost a lot of time.
func _divide(square: Vector3i, get_place: Callable, squares: Array[Vector3i]) -> void:
	var corner := Vector2i(square.x, square.y)
	var ends: Array[Vertex] = []
	for step in AROUND:
		ends.append(get_place.call(corner + step * square.z))
	if square.z == 1:
		if not ends.has(null) and not ends.all(func(v: Vertex) -> bool: return v.across >= GRASS):
			squares.append(square)
		return
	var is_even := not ends.has(null)
	# Drawing both roads costs a lot, so not in a large square.
	if is_even and square.z > 2:
		is_even = ends.all(func(v: Vertex) -> bool: return v.share == ends[0].share or v.across > EDGE + 0.5)
	if is_even:
		is_even = _is_even(square, ends, get_place)
	if is_even:
		if not ends.all(func(v: Vertex) -> bool: return v.across >= GRASS):
			squares.append(square)
		return
	@warning_ignore("integer_division")
	var half := square.z / 2
	for step in AROUND:
		_divide(Vector3i(square.x + step.x * half, square.y + step.y * half, half), get_place, squares)


func _is_even(square: Vector3i, ends: Array[Vertex], get_place: Callable) -> bool:
	var corner := Vector2i(square.x, square.y)
	@warning_ignore("integer_division")
	var half := square.z / 2
	@warning_ignore("integer_division")
	var step := maxi(1, square.z / 4) if square.z == BLOCK else half
	# The middle first, because most squares that are not even show it there.
	for first: bool in [true, false]:
		for x in range(half if first else 0, half + 1 if first else square.z + 1, step):
			for y in range(half if first else 0, half + 1 if first else square.z + 1, step):
				if (x == 0 or x == square.z) and (y == 0 or y == square.z):
					continue
				var place: Vertex = get_place.call(corner + Vector2i(x, y))
				if place == null or not place.is_between(ends, float(x) / square.z, float(y) / square.z):
					return false
	return true


func _add_triangle(three: Array[Vertex]) -> void:
	if three.all(func(v: Vertex) -> bool: return v.across > EDGE + 0.2):
		_parts[2].add(three, 0)
	elif three.all(func(v: Vertex) -> bool: return v.share == 0.0):
		_parts[0].add(three, 0)
	elif three.all(func(v: Vertex) -> bool: return v.share == 1.0):
		_parts[0].add(three, 1)
	else:
		_parts[1].add(three, 0)


## Null if the place is not in the junction.
func _vertex(at: Vector2, around: Around, dash_spacing: float) -> Vertex:
	var places := _places(at, around)
	if not _is_inside(places):
		return null
	var corner := Vertex.new()
	corner.across = _across(at, minf(places[0].y, places[1].y), around.edges)
	var y := _height(places)
	if corner.across > HALF:
		# Down to the ground, which has the same height here (see Terrain), and under it at the end.
		y = lerpf(y, y - Terrain.DROP + LIFT, smoothstep(HALF, EDGE, corner.across))
		y -= 0.1 * smoothstep(GRASS - 1.0, GRASS + CELL, corner.across)
	corner.at = Vector3(at.x, y, at.y)
	var share := _share(places)
	for part in 2:
		var sample := _wrapped(places[part].x)
		var right := _road.right(sample)
		var side := signf((at - _road.plan_at(sample, 0.0)).dot(right))
		corner.rights.append(right)
		corner.uvs.append(Vector2(places[part].y * side, places[part].x * _road.spacing))
		corner.normal += Vector3(right.x, 0, right.y).cross(_road.forward(int(sample))) * (share if part == 1 else 1.0 - share)
		# A dash is there as a whole or not at all, so this looks at its middle.
		var dash := roundf(places[part].x * _road.spacing / dash_spacing) * dash_spacing
		corner.markings.append(Vector2(roundf(_markings(_gap(part, dash / _road.spacing))),
				_markings(_gap(part, places[part].x))))
	# Narrower than the change of the height, because drawing both roads costs a lot.
	corner.share = smoothstep(0.4, 0.6, share) * smoothstep(0.3, 0.8, _gap(1, places[1].x))
	corner.normal = corner.normal.normalized()
	return corner


## No markings where a rider could be on either road.
static func _markings(gap: float) -> float:
	return maxf(1.0 - smoothstep(0.1, 0.4, gap), smoothstep(6.0, 8.0, gap))


## How much a place belongs to the second part: 0 on the first centre line, 1 on the second.
static func _share(places: Array[Vector2]) -> float:
	var sum := places[0].y + places[1].y
	return smoothstep(0.35, 0.65, places[0].y / sum) if sum > 0.01 else 0.0


func _height(places: Array[Vector2]) -> float:
	return lerpf(_road.height_at(places[0].x), _road.height_at(places[1].x), _share(places))


## False beyond the ends of the junction.
func _is_inside(places: Array[Vector2]) -> bool:
	var part := 1 if places[1].y < places[0].y and _gap(1, places[1].x) > 0.5 else 0
	return places[part].x >= from[part] and places[part].x <= to[part]


## `near`: distance to the nearest centre line.
func _across(at: Vector2, near: float, edges: Array[PackedVector2Array]) -> float:
	var best := INF
	for edge in edges:
		for i in range(0, edge.size() - 1):
			best = minf(best, at.distance_squared_to(Geometry2D.get_closest_point_to_segment(at, edge[i], edge[i + 1])))
	best = sqrt(best)
	var is_asphalt := near < HALF - 0.5
	if not is_asphalt:
		for line in outline:
			is_asphalt = is_asphalt != Geometry2D.is_point_in_polygon(at, line)
	return maxf(HALF - best, 0.0) if is_asphalt else minf(HALF + best, maxf(near, HALF))


## Finds what is near every block once, which makes all later questions fast.
func _look_around() -> void:
	var size := BLOCK * CELL
	for x in range(floori(box.position.x / size), ceili(box.end.x / size)):
		for y in range(floori(box.position.y / size), ceili(box.end.y / size)):
			var middle := Vector2(x + 0.5, y + 0.5) * size
			var near := [_project(_lines[0], middle).y, _project(_lines[1], middle).y]
			if near.min() > GRASS + 2.0 + 0.71 * size:
				continue
			var around := Around.new()
			around.edges = _near_edges(middle, 0.71 * size + GRASS)
			for part in 2:
				around.parts.append(_part_near(_lines[part], middle, near[part] + 1.42 * size + _road.spacing))
			_blocks[Vector2i(x, y)] = around


static func _block(at: Vector2) -> Vector2i:
	return Vector2i((at / (BLOCK * CELL)).floor())


## The parts of the outline within `reach` m.
func _near_edges(at: Vector2, reach: float) -> Array[PackedVector2Array]:
	var found: Array[PackedVector2Array] = []
	for line in outline:
		for i in line.size() - 1:
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1])) < reach:
				found.append(PackedVector2Array([line[i], line[i + 1]]))
	return found


## First (x) and last (y) point of a line within `reach` m.
static func _part_near(line: PackedVector2Array, at: Vector2, reach: float) -> Vector2i:
	var found := Vector2i(line.size(), 0)
	for i in line.size():
		if at.distance_squared_to(line[i]) < reach * reach:
			found = Vector2i(mini(found.x, i), i)
	return found


## Sample (x) and distance (y) of the nearest point of both parts.
func _places(at: Vector2, around: Around) -> Array[Vector2]:
	var places: Array[Vector2] = []
	for part in 2:
		var near := around.parts[part]
		var place := _project(_lines[part], at, near.x, near.y)
		places.append(Vector2(place.x + _first[part], place.y))
	return places


## Place along a line, in points from its start (x), and distance (y).
static func _project(line: PackedVector2Array, at: Vector2, first := 0, last := 1000000) -> Vector2:
	var nearest := 0
	var best := INF
	for i in range(first, mini(last + 1, line.size())):
		var away := at.distance_squared_to(line[i])
		if away < best:
			best = away
			nearest = i
	var place := Vector2(nearest, best)
	for i: int in [nearest - 1, nearest]:
		if i < 0 or i + 1 >= line.size():
			continue
		var along := line[i + 1] - line[i]
		var t := clampf((at - line[i]).dot(along) / along.length_squared(), 0.0, 1.0)
		var away := at.distance_squared_to(line[i] + along * t)
		if away < place.y:
			place = Vector2(i + t, away)
	return Vector2(place.x, sqrt(place.y))


func _gap(part: int, sample: float) -> float:
	var at := clampf(sample - _first[part], 0.0, _gaps[part].size() - 1.001)
	return lerpf(_gaps[part][int(at)], _gaps[part][int(at) + 1], at - int(at))


## Goes along the road from the middle until the other part is far away, or until both have
## been the same road for a while.
func _end(middle: int, step: int, reach: int, other: PackedVector2Array) -> int:
	var i := middle
	var shared := 0.0
	while absi(i - middle) < reach and _exists(i + step):
		var gap := _project(other, _point(i)).y
		shared = shared + _road.spacing if gap < RoadLine.SAME else 0.0
		if gap > APART or shared > SHARED:
			break
		i += step
	return i


func _apart(a: int, b: int) -> int:
	return mini(absi(a - b), _road.samples - absi(a - b)) if _road.is_loop else absi(a - b)


func _exists(sample: int) -> bool:
	return _road.is_loop or (sample >= _road.first() and sample <= _road.last())


func _point(sample: int) -> Vector2:
	return _road.plan_at(posmod(sample, _road.samples) if _road.is_loop else sample, 0.0)


## Both strips of asphalt as one shape, with every corner between them replaced by a spline.
func _make_outline() -> void:
	var strips: Array[PackedVector2Array] = []
	for part in 2:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in _lines[part].size():
			var sideways := _road.right(_wrapped(_first[part] + i)) * HALF
			left.append(_lines[part][i] - sideways)
			right.append(_lines[part][i] + sideways)
		left.reverse()
		strips.append(right + left)
	for shape in Geometry2D.merge_polygons(strips[0], strips[1]):
		if absf(_area(shape)) < LEAST_ISLAND:
			continue
		var line := _round_corners(shape, strips[0] + strips[1])
		line.append(line[0])
		outline.append(line)


func _wrapped(sample: float) -> float:
	return fposmod(sample, _road.samples) if _road.is_loop else sample


static func _area(shape: PackedVector2Array) -> float:
	var sum := 0.0
	for i in shape.size():
		sum += shape[i].cross(shape[(i + 1) % shape.size()])
	return sum / 2.0


## The corners to round are the points where the edges of the two roads cross.
func _round_corners(shape: PackedVector2Array, old_points: PackedVector2Array) -> PackedVector2Array:
	var along := PackedFloat32Array([0.0])  # m from the first point
	for i in shape.size():
		along.append(along[i] + shape[i].distance_to(shape[(i + 1) % shape.size()]))
	var length := along[-1]
	var places: Array[float] = []
	for i in shape.size():
		var is_old := false
		for point in old_points:
			if point.distance_squared_to(shape[i]) < 1e-4:
				is_old = true
				break
		if is_old:
			continue
		var turn := _direction(shape, along, along[i] - 0.6).angle_to(_direction(shape, along, along[i] + 0.6))
		if turn < -deg_to_rad(LEAST_TURN) and (places.is_empty() or along[i] - places[-1] > 0.5):  # inward only
			places.append(along[i])
	if places.is_empty():
		return shape
	corners += places.size()
	var line := PackedVector2Array()
	for k in places.size():
		var before := fposmod(places[k] - places[k - 1], length) if places.size() > 1 else length
		var after := fposmod(places[(k + 1) % places.size()] - places[k], length) if places.size() > 1 else length
		var start := places[k] - minf(CORNER, 0.45 * before)
		var end := places[k] + minf(CORNER, 0.45 * after)
		var from_point := _at(shape, along, start)
		var to_point := _at(shape, along, end)
		var from_way := _direction(shape, along, start)
		var to_way := _direction(shape, along, end)
		# Handles as long as those of a circle that turns as much.
		var turn := maxf(absf(from_way.angle_to(to_way)), 0.01)
		var handle := from_point.distance_to(to_point) * 2.0 / 3.0 * tan(turn / 4.0) / sin(turn / 2.0)
		for i in 17:
			line.append(from_point.bezier_interpolate(from_point + from_way * handle,
					to_point - to_way * handle, to_point, i / 16.0))
		# The old edge up to the next corner.
		var next := places[k] + after - minf(CORNER, 0.45 * after)
		for turn_round in 2:
			for i in shape.size():
				var place := along[i] + turn_round * length
				if place > end + 0.01 and place < next - 0.01:
					line.append(shape[i])
	return line


static func _at(shape: PackedVector2Array, along: PackedFloat32Array, place: float) -> Vector2:
	place = fposmod(place, along[-1])
	var i := clampi(along.bsearch(place, false) - 1, 0, shape.size() - 1)
	return shape[i].lerp(shape[(i + 1) % shape.size()], (place - along[i]) / maxf(along[i + 1] - along[i], 1e-6))


static func _direction(shape: PackedVector2Array, along: PackedFloat32Array, place: float) -> Vector2:
	return (_at(shape, along, place + 0.4) - _at(shape, along, place - 0.4)).normalized()


## What is near a block of the mesh.
class Around:
	var edges: Array[PackedVector2Array] = []
	var parts: Array[Vector2i] = []  # first and last point of both lines


## A place in the mesh.
class Vertex:
	var at := Vector3.ZERO
	var normal := Vector3.ZERO
	var across := 0.0
	var share := 0.0             # of the second part in the asphalt
	# For both parts:
	var uvs: Array[Vector2] = []       # metres right of the centre line and along the rail
	var rights: Array[Vector2] = []
	var markings: Array[Vector2] = []  # visible dashes and wheel tracks

	## True if this place in a square looks the same when only its corners are known.
	func is_between(ends: Array[Vertex], x: float, y: float) -> bool:
		var a := ends[0]
		var b := ends[1]
		var c := ends[2]
		var d := ends[3]
		var in_a := (1.0 - x) * (1.0 - y)
		var in_b := x * (1.0 - y)
		var in_c := x * y
		var in_d := (1.0 - x) * y
		var even := a.across * in_a + b.across * in_b + c.across * in_c + d.across * in_d
		var is_grass := across > EDGE + 0.5 and even > EDGE + 0.2
		# The edge line and the gravel begin at 2.6 m.
		if not is_grass and maxf(across, even) > HALF - 0.6 and absf(even - across) > 0.015:
			return false
		if absf(a.at.y * in_a + b.at.y * in_b + c.at.y * in_c + d.at.y * in_d - at.y) > 0.02:
			return false
		if is_grass:
			return true
		if absf(a.share * in_a + b.share * in_b + c.share * in_c + d.share * in_d - share) > 0.1:
			return false
		for part in 2:
			if absf(share - part) > 0.99:
				continue  # does not show this road
			var uv := uvs[part]
			if uv.distance_squared_to(a.uvs[part] * in_a + b.uvs[part] * in_b + c.uvs[part] * in_c + d.uvs[part] * in_d) > 0.0036:
				return false
			var off := markings[part] - (a.markings[part] * in_a + b.markings[part] * in_b
					+ c.markings[part] * in_c + d.markings[part] * in_d)
			if absf(off.y) > 0.15 or (absf(uv.x) < 0.6 and absf(off.x) > 0.05):
				return false
		return true


## The triangles with one material.
class Piece:
	var indices := PackedInt32Array()

	var _numbers: Array[Dictionary] = [{}, {}]
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _tangents := PackedFloat32Array()
	var _uvs := PackedVector2Array()
	var _uvs2 := PackedVector2Array()
	var _looks := PackedFloat32Array()
	var _looks2 := PackedFloat32Array()
	var _rights := PackedFloat32Array()

	## part: the road that comes first in the data.
	func add(three: Array[Vertex], part: int) -> void:
		for corner in three:
			if corner not in _numbers[part]:
				_numbers[part][corner] = _points.size()
				var right := corner.rights[part]
				var other := corner.rights[1 - part]
				_points.append(corner.at)
				_normals.append(corner.normal)
				_tangents.append_array([right.x, 0.0, right.y, 1.0])
				_uvs.append(corner.uvs[part])
				_uvs2.append(corner.uvs[1 - part])
				_looks.append_array([corner.across, corner.markings[part].x, corner.markings[part].y, corner.share])
				_looks2.append_array([corner.markings[1 - part].x, corner.markings[1 - part].y])
				_rights.append_array([right.x, right.y, other.x, other.y])
			indices.append(_numbers[part][corner])

	func arrays() -> Array:
		var all: Array = []
		all.resize(Mesh.ARRAY_MAX)
		all[Mesh.ARRAY_VERTEX] = _points
		all[Mesh.ARRAY_NORMAL] = _normals
		all[Mesh.ARRAY_TANGENT] = _tangents
		all[Mesh.ARRAY_TEX_UV] = _uvs
		all[Mesh.ARRAY_TEX_UV2] = _uvs2
		all[Mesh.ARRAY_CUSTOM0] = _looks
		all[Mesh.ARRAY_CUSTOM1] = _looks2
		all[Mesh.ARRAY_CUSTOM2] = _rights
		all[Mesh.ARRAY_INDEX] = indices
		return all
