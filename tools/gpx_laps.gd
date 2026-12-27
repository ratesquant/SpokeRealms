class_name GpxLaps
extends RefCounted
## Makes one accurate lap from a recording of several laps, ridden in one or both directions.
## The way to and from the loop, detours and frozen heights are left out.
## Used by GpxConverter. Points are x = east, y = height, z = south, in m.

const STEP := 4.0            # m between the points of the result
const LEAST_LAP := 300.0     # m
const MEET := 20.0           # m, nearer than this to the first place ends a lap
const FAR := 20.0            # m, farther from the average lap is a detour
const TURN_BACK := 20.0      # m back along the lap that count as a change of direction
const FROZEN := 150.0        # m without any change in height at the start: no reading yet
const MOST_LAG := 60.0       # m, how late the measured height can be

var report: PackedStringArray = []

var _line := PackedVector3Array()                # the average lap so far, closed
var _sides: Array[Array] = [[], []]              # per direction and place: distances to the right, m
var _rises: Array[PackedFloat64Array] = []       # per direction and place: sum of the grades to the next place
var _counts: Array[PackedInt32Array] = []
var _first := -1                                 # place where the recording joins the loop


## Returns the points of one lap, the last one STEP before the first, or nothing if the
## recording has no complete lap. `turn` is "clockwise", "counterclockwise" or "as_ridden".
func average(points: PackedVector3Array, turn: String) -> PackedVector3Array:
	report.clear()
	_line = _one_lap(points)
	if _line.is_empty():
		return _line
	var heights_from := _first_height(points)
	for pass_number in 3:  # each time measured from a better line
		_collect(points, heights_from)
		_move_line()
	_collect(points, heights_from)
	var heights := _heights()
	var middle := 0.0
	for i in _line.size():
		_line[i].y = heights[i]
		middle += heights[i] / heights.size()
	for i in _line.size():
		_line[i].y -= middle
	var laps := [0.0, 0.0]
	for direction in 2:
		for count in _counts[direction]:
			laps[direction] += float(count) / _line.size()
	report.append("average of %.1f laps in one direction and %.1f in the other" % laps)

	var result := _line.slice(maxi(_first, 0)) + _line.slice(0, maxi(_first, 0))
	var ridden_clockwise := is_clockwise(result)
	if turn != "as_ridden" and ridden_clockwise != (turn == "clockwise"):
		result.reverse()
		result = result.slice(-1) + result.slice(0, -1)  # keep the start in its place
	report.append("the recording starts %s, the track goes %s" % [
			"clockwise" if ridden_clockwise else "counterclockwise",
			"clockwise" if is_clockwise(result) else "counterclockwise"])
	return result


## Seen from above, with north up.
static func is_clockwise(loop: PackedVector3Array) -> bool:
	var area := 0.0
	for i in loop.size():
		var next := loop[(i + 1) % loop.size()]
		area += loop[i].x * next.z - next.x * loop[i].z
	return area > 0.0  # z points south


## The lap of middle length, of laps starting at many places in the recording.
func _one_lap(points: PackedVector3Array) -> PackedVector3Array:
	var along := PackedFloat64Array([0.0])
	for i in points.size() - 1:
		along.append(along[i] + GpxConverter._apart(points[i], points[i + 1]))
	var laps: Array[Vector3] = []  # length, first and last point
	var next_try := 0.0
	for from in points.size() - 1:
		if along[from] < next_try:
			continue
		next_try = along[from] + maxf(50.0, along[-1] / 100.0)
		var ahead := _flat(points[from + 1] - points[from]).normalized()
		var best := -1
		for i in range(from + 1, points.size() - 1):
			if along[i] - along[from] < LEAST_LAP:
				continue
			if best >= 0 and along[i] - along[best] > 2.0 * MEET:
				break
			var away := GpxConverter._apart(points[i], points[from])
			if away < MEET and _flat(points[i + 1] - points[i]).normalized().dot(ahead) > 0.5 \
					and (best < 0 or away < GpxConverter._apart(points[best], points[from])):
				best = i
		if best >= 0:
			laps.append(Vector3(along[best] - along[from], from, best))
	if laps.is_empty():
		return PackedVector3Array()
	laps.sort()
	var lap := laps[laps.size() / 2]
	return _even(points.slice(int(lap.y), int(lap.z)))


## Points about STEP apart on a closed line.
static func _even(points: PackedVector3Array) -> PackedVector3Array:
	var closed := points.duplicate()
	closed.append(points[0])
	var length := 0.0
	for i in points.size():
		length += GpxConverter._apart(closed[i], closed[i + 1])
	var count := roundi(length / STEP)
	var result := PackedVector3Array()
	var passed := 0.0
	for i in points.size():
		var part := GpxConverter._apart(closed[i], closed[i + 1])
		while result.size() < count and result.size() * length / count < passed + part:
			result.append(closed[i].lerp(closed[i + 1], (result.size() * length / count - passed) / part))
		passed += part
	return result


## The first point whose height can be trusted. Some devices repeat one height at the start.
func _first_height(points: PackedVector3Array) -> int:
	var passed := 0.0
	for i in points.size() - 1:
		if points[i + 1].y != points[0].y:
			if passed > FROZEN:
				report.append("left out the heights of the first %.0f m, which never change" % passed)
				return i + 1
			return 0
		passed += GpxConverter._apart(points[i], points[i + 1])
	return 0


## Follows the recording along the line and notes, at every place of the line that it passes,
## how far to the side it is and how steep it is.
func _collect(points: PackedVector3Array, heights_from: int) -> void:
	var count := _line.size()
	_rises.clear()
	_counts.clear()
	_first = -1
	for direction in 2:
		_sides[direction] = []
		for i in count:
			_sides[direction].append(PackedFloat64Array())
		var none := PackedFloat64Array()
		none.resize(count)
		_rises.append(none)
		var zero := PackedInt32Array()
		zero.resize(count)
		_counts.append(zero)
	var before := NAN
	var from := 0
	var forward := 1.0
	var last_place := -1000
	var last_height := 0.0
	for i in points.size():
		var at := _place_on_line(points[i], before)
		if is_nan(at) or is_nan(before):
			before = at
			from = i
			last_place = -1000
			continue
		# GPS noise can seem to go back a little. Counting that would make every grade too steep.
		var progress := (at - before) * forward
		if progress < -TURN_BACK / STEP:
			forward = -forward
		elif progress <= 0.05:
			continue
		if _first < 0:
			_first = posmod(roundi(at), count)
		var direction := 0 if at > before else 1
		var passed := range(ceili(minf(at, before)), ceili(maxf(at, before)))
		if direction == 1:
			passed.reverse()
		for k: int in passed:
			var there := points[from].lerp(points[i], (k - before) / (at - before))
			var place := posmod(k, count)
			_sides[direction][place].append(_flat(there - _line[place]).dot(_right(place)))
			if from < heights_from:
				continue
			# Differences between neighbouring places add up exactly, whatever the noise.
			if absi(k - last_place) == 1:
				var part := posmod(mini(k, last_place), count)
				_rises[direction][part] += (there.y - last_height) * (k - last_place) / STEP
				_counts[direction][part] += 1
			last_place = k
			last_height = there.y
		before = at
		from = i


## Position on the line in steps, near the last position if there is one. NAN if too far away.
func _place_on_line(point: Vector3, last: float) -> float:
	var count := _line.size()
	var from := 0 if is_nan(last) else floori(last) - 15
	var to := count if is_nan(last) else floori(last) + 16
	var best := NAN
	var nearest := FAR * FAR
	var at := _flat(point)
	for i in range(from, to):
		var a := _flat(_line[posmod(i, count)])
		var part := _flat(_line[posmod(i + 1, count)]) - a
		var t := clampf((at - a).dot(part) / part.length_squared(), 0.0, 1.0)
		var away := at.distance_squared_to(a + t * part)
		if away < nearest:
			nearest = away
			best = i + t
	return best


## Moves the line to the middle of all laps. Both directions count the same, so that the
## result is the middle of the road and not one of its lanes.
func _move_line() -> void:
	var moves := PackedFloat64Array()
	for i in _line.size():
		var sum := 0.0
		var directions := 0
		for direction in 2:
			if not _sides[direction][i].is_empty():
				sum += _median(_sides[direction][i])
				directions += 1
		moves.append(sum / maxi(directions, 1))
	moves = _smooth(moves, 8.0)
	var moved := PackedVector3Array()
	for i in _line.size():
		var right := _right(i)
		moved.append(_line[i] + Vector3(right.x, 0.0, right.y) * moves[i])
	_line = _even(moved)


## Heights from the average grade, so that a drifting height sensor does no harm. Heights that
## are measured late are shifted, which shows as a difference between the two directions.
func _heights() -> PackedFloat64Array:
	var count := _line.size()
	var both := true
	var single: Array[PackedFloat64Array] = []
	for direction in 2:
		var covered := 0
		var grades := PackedFloat64Array()
		for i in count:
			var n := _counts[direction][i]
			covered += 1 if n > 0 else 0
			grades.append(_rises[direction][i] / n if n > 0 else 0.0)
		both = both and covered > 0.9 * count
		single.append(_add_up(grades))
	var lag := 0
	if both:
		var least := INF
		for shift in range(-int(MOST_LAG / STEP), int(MOST_LAG / STEP) + 1):
			var difference := PackedFloat64Array()
			var mean := 0.0
			for i in count:
				difference.append(single[0][posmod(i + shift, count)] - single[1][posmod(i - shift, count)])
				mean += difference[i] / count
			var sum := 0.0
			for value in difference:
				sum += (value - mean) ** 2
			if sum < least:
				least = sum
				lag = shift
		report.append("heights were measured %.0f m late; the two directions then differ by %.1f m (typical)" % [
				lag * STEP, sqrt(least / count)])
	var grades := PackedFloat64Array()
	for i in count:
		var a := posmod(i + lag, count)
		var b := posmod(i - lag, count)
		var n := _counts[0][a] + _counts[1][b]
		grades.append((_rises[0][a] + _rises[1][b]) / n if n > 0 else 0.0)
	return _add_up(grades)


## Heights from grades, with the small difference between start and finish spread out.
func _add_up(grades: PackedFloat64Array) -> PackedFloat64Array:
	var total := 0.0
	for grade in grades:
		total += grade
	var heights := PackedFloat64Array([0.0])
	for i in grades.size() - 1:
		heights.append(heights[i] + (grades[i] - total / grades.size()) * STEP)
	return heights


## Gaussian smoothing around the loop.
func _smooth(values: PackedFloat64Array, width: float) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	var reach := ceili(3.0 * width / STEP)
	for i in values.size():
		var sum := 0.0
		var total := 0.0
		for k in range(-reach, reach + 1):
			var weight := exp(-0.5 * (k * STEP / width) ** 2)
			sum += weight * values[posmod(i + k, values.size())]
			total += weight
		result.append(sum / total)
	return result


func _right(i: int) -> Vector2:
	var count := _line.size()
	return _flat(_line[(i + 1) % count] - _line[posmod(i - 1, count)]).normalized().orthogonal()


static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


static func _median(values: PackedFloat64Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return (sorted[sorted.size() / 2] + sorted[(sorted.size() - 1) / 2]) / 2.0
