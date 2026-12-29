class_name RoadLine
extends RefCounted
## The centre line of the road, as points ("samples") evenly spaced along the rail, and a
## quick way to find the nearest part of the road from anywhere.
## Plan coordinates are Vector2(x, z). Offsets are metres to the rider's right.
## On a track that is not a loop, the road goes on a little before the start and after the
## finish, so its ends are not in sight: samples below 0 and above `samples`.

const CELL := 32.0           # m
const NEAR_RINGS := 3        # cells searched before looking at the whole road
const COARSE := 16           # samples
const EXTENSION := 130.0     # m
const NARROW := 28.0         # m between two parts of the road that need extra care
const SAME := 0.3            # m, two parts of the road this near are one road
const MEETS := 3.0         # m between two parts of the road that are nearly at one place
const TIGHT := 1.0 / 17.0    # 1/m, the same for bends

var samples := 0
var spacing := 0.0           # m between samples along the rail
var is_loop := true
var before := 0              # extra samples before the start
var after := 0               # and after the finish
var heights := PackedFloat64Array()
var slopes := PackedFloat64Array()  # sin of the slope angle
var yaws := PackedFloat64Array()    # direction, continuous (no jumps at a full turn)
var curvatures := PackedFloat64Array()  # 1/m, positive when turning left

var junctions: Array[Junction] = []     # where two parts of the road meet

var _points := PackedVector2Array()
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}
var _narrow := PackedByteArray()
var _near_other := PackedByteArray()
var _repeated := PackedByteArray()
var _joined := PackedByteArray()


func _init(track: TrackData) -> void:
	samples = track.samples()
	spacing = track.length / samples
	is_loop = track.is_loop
	_points = track.plan()
	for i in samples + 1:
		# A loop ends exactly where it starts.
		var s := 0.0 if is_loop and i == samples else i * spacing
		heights.append(track.height(s))
		slopes.append(track.sin_slope(s))
	_measure()
	_fill_cells()
	if not is_loop:
		_extend()
		_measure()
		_fill_cells()
	_find_repeated()
	_find_narrow()
	_find_junctions()


## First and last sample, including the extra road.
func first() -> int:
	return -before


func last() -> int:
	return samples + after


## Brings a sample back to the track: around a loop, or to the nearest end.
func wrap_sample(sample: float) -> float:
	if is_loop:
		return fposmod(sample, samples)
	return clampf(sample, 0.0, samples - 0.001)


func plan_at(sample: float, offset: float) -> Vector2:
	var at := sample + before
	var i := clampi(int(at), 0, _points.size() - 2)
	var t := at - i
	return _points[i].lerp(_points[i + 1], t) + right(sample) * offset


func height_at(sample: float) -> float:
	return _between(heights, sample)


func yaw_at(sample: float) -> float:
	return _between(yaws, sample)


func right(sample: float) -> Vector2:
	var yaw := yaw_at(sample)
	return Vector2(cos(yaw), -sin(yaw))


func curvature_at(sample: float) -> float:
	return _between(curvatures, sample)


## In the riding direction, following the slope.
func forward(i: int) -> Vector3:
	var slope := slopes[i + before]
	var yaw := yaws[i + before]
	var cos_a := sqrt(1.0 - slope * slope)
	return Vector3(-sin(yaw) * cos_a, slope, -cos(yaw) * cos_a)


## True where another part of the road is near, or the bend is so tight that a place
## beside one part of the road can be on another part.
func is_narrow(sample: float) -> bool:
	return _narrow[clampi(int(sample) + before, 0, _narrow.size() - 1)] != 0


## True where the road is the same as an earlier part of the track, as on a ride out and back.
## Such a part is drawn once, and `nearest` always gives the earlier part.
func is_repeated(sample: float) -> bool:
	return _repeated[clampi(int(sample) + before, 0, _repeated.size() - 1)] != 0


## True where the road is drawn by a junction, and not as a strip.
func is_joined(sample: float) -> bool:
	return _joined[clampi(int(sample) + before, 0, _joined.size() - 1)] != 0


## Like the distance to the nearest road, but from its visible edge, which is further out where
## the corners of a junction are rounded.
func visible_distance(at: Vector2) -> float:
	var away := distance(at)
	for junction in junctions:
		away = minf(away, junction.across(at))
	return away


## Height of the road in a junction, NAN elsewhere.
func junction_height(at: Vector2) -> float:
	for junction in junctions:
		if junction.box.has_point(at):
			var height := junction.height(at)
			if not is_nan(height):
				return height
	return NAN


## Sample (x) and distance in m, negative to the left (y), of the nearest road.
func nearest(at: Vector2) -> Vector2:
	var best := INF
	var found := 0
	var middle := Vector2i((at / CELL).floor())
	var is_found := false
	for ring in NEAR_RINGS + 1:
		for x in range(-ring, ring + 1):
			var step := 1 if absi(x) == ring else maxi(1, 2 * ring)
			for y in range(-ring, ring + 1, step):
				var inside: Variant = _cells.get(middle + Vector2i(x, y))
				if inside == null:
					continue
				for i: int in inside:
					var away := at.distance_squared_to(_points[i])
					if away < best:
						best = away
						found = i
		if best < (ring * CELL) ** 2:
			is_found = true
			break
	if not is_found:
		for i in range(0, _points.size(), COARSE):
			var away := at.distance_squared_to(_points[i])
			if away < best:
				best = away
				found = i
		for i in range(maxi(0, found - COARSE), mini(_points.size(), found + COARSE + 1)):
			var away := at.distance_squared_to(_points[i])
			if away < best:
				best = away
				found = i
	return between_points(at, found)


## Like nearest, when the nearest point is already known.
func between_points(at: Vector2, found: int) -> Vector2:
	var best := INF
	var sample := float(found)
	for i: int in [found - 1, found]:
		if i < 0 or i + 1 >= _points.size():
			continue
		var along := _points[i + 1] - _points[i]
		var t := clampf((at - _points[i]).dot(along) / along.length_squared(), 0.0, 1.0)
		var away := at.distance_squared_to(_points[i] + along * t)
		if away < best:
			best = away
			sample = i + t
	sample -= before
	var side := signf((at - plan_at(sample, 0.0)).dot(right(sample)))
	return Vector2(sample, sqrt(best) * (side if side != 0.0 else 1.0))


func cell_points(cell: Vector2i) -> PackedInt32Array:
	return _cells.get(cell, PackedInt32Array())


## True where another part of the road or the middle of a bend is within about 25 m.
func is_near_other(sample: float) -> bool:
	return _near_other[clampi(int(sample) + before, 0, _near_other.size() - 1)] != 0


func distance(at: Vector2) -> float:
	return absf(nearest(at).y)


func bounds() -> Rect2:
	var box := Rect2(_points[0], Vector2.ZERO)
	for point in _points:
		box = box.expand(point)
	return box


func points() -> PackedVector2Array:
	return _points


func _between(values: PackedFloat64Array, sample: float) -> float:
	var at := sample + before
	var i := clampi(int(at), 0, values.size() - 2)
	return lerpf(values[i], values[i + 1], at - i)


func _measure() -> void:
	var count := _points.size()
	yaws.resize(count)
	curvatures.resize(count)
	for i in count:
		var from := i - 1
		var to := i + 1
		if is_loop:
			from = posmod(i - 1, samples)
			to = posmod(i + 1, samples)
		else:
			from = maxi(from, 0)
			to = mini(to, count - 1)
		var along := _points[to] - _points[from]
		var yaw := atan2(-along.x, -along.y)
		yaws[i] = yaw if i == 0 else yaws[i - 1] + angle_difference(yaws[i - 1], yaw)
	for i in count:
		var from := maxi(i - 1, 0)
		var to := mini(i + 1, count - 1)
		curvatures[i] = (yaws[to] - yaws[from]) / ((to - from) * spacing)
	if is_loop:
		curvatures[0] = (yaws[1] - yaws[0] + yaws[samples] - yaws[samples - 1]) / (2.0 * spacing)
		curvatures[samples] = curvatures[0]


func _fill_cells() -> void:
	_cells.clear()
	for i in _points.size():
		if i < _repeated.size() and _repeated[i] != 0:
			continue
		var cell := Vector2i((_points[i] / CELL).floor())
		if cell not in _cells:
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(i)


## Straight on at both ends, level after a while, stopping before any other road.
func _extend() -> void:
	var steps := int(EXTENSION / spacing)
	var ends: Array = []
	for direction: int in [-1, 1]:
		var end := 0 if direction < 0 else samples
		var along := Vector2(-sin(yaws[end]), -cos(yaws[end])) * direction
		var at := _points[end]
		var height := heights[end]
		var added := {"points": PackedVector2Array(), "heights": PackedFloat64Array(),
				"slopes": PackedFloat64Array()}
		for i in range(1, steps + 1):
			var slope := slopes[end] * maxf(0.0, 1.0 - i * spacing / 60.0)
			at += along * spacing * sqrt(1.0 - slope * slope)
			height += slope * spacing * direction
			var other := nearest(at)
			if i * spacing > 20.0 and absf(other.y) < i * spacing - 1.0 and absf(other.y) < 16.0:
				break
			added["points"].append(at)
			added["heights"].append(height)
			added["slopes"].append(slope)
		ends.append(added)
	before = ends[0]["points"].size()
	after = ends[1]["points"].size()
	for key: String in ["points", "heights", "slopes"]:
		ends[0][key].reverse()
	_points = ends[0]["points"] + _points + ends[1]["points"]
	heights = ends[0]["heights"] + heights + ends[1]["heights"]
	slopes = ends[0]["slopes"] + slopes + ends[1]["slopes"]


func _find_repeated() -> void:
	var repeated := PackedByteArray()
	repeated.resize(_points.size())
	var apart_least := int(60.0 / spacing)  # less than a turning circle is long
	var is_any := false
	for i in _points.size():
		var middle := Vector2i((_points[i] / CELL).floor())
		for x in range(-1, 2):
			for y in range(-1, 2):
				for other in cell_points(middle + Vector2i(x, y)):
					# The very ends of the extra road have nothing before or after them.
					if i - other >= apart_least and _points[i].distance_to(_points[other]) < 2.0 * spacing \
							and repeated[i] == 0 and absf(between_points(_points[i], other).y) < SAME \
							and absf(heights[i] - heights[other]) < 1.0:
						repeated[i] = 1
						is_any = true
	if is_any:
		_repeated = repeated
		_fill_cells()
	else:
		_repeated.resize(_points.size())


## Two parts of the road that come close at the same height. Of a road that is used twice, only
## the end of the shared part counts.
func _find_junctions() -> void:
	_joined.resize(_points.size())
	_joined.fill(0)
	var least := int(35.0 / spacing)
	var best := INF
	var pair := Vector2i.ZERO
	var last := -1
	for i in _points.size() + 1:
		var away := INF
		var found := 0
		if i < _points.size() and _repeated[i] == 0 and _narrow[i] != 0:
			var middle := Vector2i((_points[i] / CELL).floor())
			for x in range(-1, 2):
				for y in range(-1, 2):
					for other in cell_points(middle + Vector2i(x, y)):
						if i - other < least or (is_loop and samples - (i - other) < least):
							continue
						var distance_there := _points[i].distance_to(_points[other])
						if distance_there < away:
							away = distance_there
							found = other
		if away < MEETS and absf(heights[i] - heights[found]) < 0.5:
			if away < best:
				best = away
				pair = Vector2i(found, i)
			last = i
		elif best < INF and (i - last > least or i == _points.size()):
			junctions.append(Junction.new(self, pair.x - before, pair.y - before))
			best = INF
	for junction in junctions:
		for part in 2:
			# The strips go on for one sample, so there is no gap.
			for sample in range(junction.from[part] + 1, junction.to[part] - 1):
				_joined[(posmod(sample, samples) if is_loop else sample) + before] = 1


func _find_narrow() -> void:
	_narrow.resize(_points.size())
	_narrow.fill(0)
	_near_other.resize(_points.size())
	_near_other.fill(0)
	var apart_least := int(1.6 * NARROW / spacing)
	for i in _points.size():
		if absf(curvatures[i]) > 1.0 / 26.0:
			for k in range(maxi(0, i - 6), mini(_points.size(), i + 7)):
				_near_other[k] = 1
		if absf(curvatures[i]) > TIGHT:
			for k in range(maxi(0, i - 3), mini(_points.size(), i + 4)):
				_narrow[k] = 1
		if i % 2 == 1:
			_narrow[i] = maxi(_narrow[i], _narrow[i - 1])  # every second one is enough
			_near_other[i] = maxi(_near_other[i], _near_other[i - 1])
			continue
		var middle := Vector2i((_points[i] / CELL).floor())
		for x in range(-2, 3):
			for y in range(-2, 3):
				for other in cell_points(middle + Vector2i(x, y)):
					var apart := absi(other - i)
					if is_loop:
						apart = mini(apart, samples - apart)
					if other % 4 != 0 or apart < apart_least:
						continue
					var distance_there := _points[i].distance_to(_points[other])
					if distance_there < NARROW:
						_narrow[i] = 1
						_near_other[i] = 1
						break
					if distance_there < 50.0 and apart * spacing > 80.0:
						_near_other[i] = 1
