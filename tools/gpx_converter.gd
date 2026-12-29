class_name GpxConverter
extends RefCounted
## Turns the points of a GPS file into a smooth RouteTrack. Only the shape and the heights
## are used: names, times and the place on Earth are not kept.
## Use it with convert_gpx.bat, see convert_gpx.gd.

const EARTH_A := 6378137.0            # m, WGS 84
const EARTH_E2 := 0.00669437999014
const STEP := 2.0                     # m between the points of the track
const LEAST_APART := 2.0              # m between GPS points; nearer ones are only noise
const LOOP_GAP := 300.0               # m, a wider gap between finish and start is no loop
const LEAST_RADIUS := 9.0             # m, of bends, a tight hairpin
const LIMIT := 0.195                  # grade, a little below TrackData.MAX_GRADE
const STRONGER := 3.0                 # times smooth_m, away from bends
const NOISE := 4.0                    # m, GPS errors left after light smoothing
const SAME_WITHIN := 18.0             # m between two recordings of one road
const SAME_LEAST := 300.0             # m of road, shorter stretches can be a hairpin
const SAME_LEAST_TURN := 150.0        # m, the same with loop = "turn", where shared road is expected
const TURN_RADIUS := 12.0             # m, of the turning circle
const TOGETHER_S := 15.0              # s between points of two recordings that can be one place
const TOGETHER_WIDTH := 20.0          # m along the road over which another recording is averaged
const TRACE_STEP := 0.5               # m
const LOOK_AHEAD := 8.0               # m

## Amounts of scenery per mile, for the theme "Rural France".
const PER_MILE: Dictionary[String, float] = {
	"tree_count": 150.0, "rock_count": 25.0, "house_count": 7.0, "roadside_house_count": 4.5,
	"flower_count": 2500.0, "roadside_stone_count": 500.0, "hay_bale_count": 12.0,
	"sheep_count": 9.0, "cow_count": 8.0, "bird_groups": 6.0, "bird_flocks": 0.8, "fog_banks": 0.4,
}
const MOODS: Dictionary[String, Dictionary] = {
	"summer": {"roadside_tree": "broad", "road_texture": "asphalt_031", "cloud_amount": 0.35,
			"falling_leaves": 0.12, "power_line": true},
	"autumn": {"roadside_tree": "island", "road_texture": "asphalt_020l", "cloud_amount": 0.45,
			"falling_leaves": 0.8, "autumn": 0.85, "music": "midnight_cruiser"},
	"evening": {"roadside_tree": "broad", "road_texture": "asphalt_020l", "cloud_amount": 0.5,
			"evening": true},
}

## Settings, changed by the options of the program.
var smooth_m := 8.0                   # how far positions are smoothed
var smooth_height_m := 40.0
var loop := "auto"                    # or "yes", "no" or "turn": a turning circle where the ride
                                      # comes back to its start on the same road
var others: Array[Array] = []         # more recordings of the same ride, for the positions only
var start_at := PackedFloat64Array()  # a GPS point: where the lap starts, on a loop
var average_laps := false             # one lap from a recording of several, see GpxLaps
var turn := "as_ridden"               # or "clockwise" or "counterclockwise", with average_laps

## What was done, one line each, for the user.
var report: PackedStringArray = []
var error := ""


## Points as latitude, longitude (degrees), height (m, NAN if missing) and time (s, NAN if missing). The track is
## used if the file has one, otherwise the planned route.
static func read_points(path: String) -> Array[PackedFloat64Array]:
	var found: Dictionary[String, Array] = {"trkpt": [], "rtept": []}
	var xml := XMLParser.new()
	var points: Array[PackedFloat64Array] = []
	if xml.open(path) != OK:
		return points
	var current := PackedFloat64Array()
	var in_height := false
	var in_time := false
	while xml.read() == OK:
		var type := xml.get_node_type()
		if type == XMLParser.NODE_ELEMENT:
			var name := xml.get_node_name().get_slice(":", xml.get_node_name().get_slice_count(":") - 1)
			in_height = name == "ele"
			in_time = name == "time"
			if name in found:
				current = PackedFloat64Array([
						xml.get_named_attribute_value_safe("lat").to_float(),
						xml.get_named_attribute_value_safe("lon").to_float(), NAN, NAN])
				found[name].append(current)
		elif type == XMLParser.NODE_TEXT and in_height:
			var text := xml.get_node_data().strip_edges()
			var list: Array = found["trkpt"] if not found["trkpt"].is_empty() else found["rtept"]
			if text.is_valid_float() and not list.is_empty():
				list[-1][2] = text.to_float()
		elif type == XMLParser.NODE_TEXT and in_time:
			var text := xml.get_node_data().strip_edges().left(19)
			var list: Array = found["trkpt"] if not found["trkpt"].is_empty() else found["rtept"]
			if text.length() == 19 and not list.is_empty():
				list[-1][3] = Time.get_unix_time_from_datetime_string(text)
		elif type == XMLParser.NODE_ELEMENT_END:
			in_height = false
			in_time = false
	points.assign(found["trkpt"] if found["trkpt"].size() > 1 else found["rtept"])
	return points


## The points between two times, without the times in `skip`, all in minutes after the first
## point. After a skipped stretch the heights go on from where they were, because height
## sensors drift during a long stop.
static func cut(points: Array[PackedFloat64Array], from: float, to: float,
		skip: Array[Vector2] = []) -> Array[PackedFloat64Array]:
	var result: Array[PackedFloat64Array] = []
	var lift := 0.0
	var was_skipped := false
	for point in points:
		var minute := (point[3] - points[0][3]) / 60.0
		if is_nan(minute) or minute < from or minute > to:
			continue
		if skip.any(func(part: Vector2) -> bool: return minute > part.x and minute < part.y):
			was_skipped = true
			continue
		if was_skipped and not result.is_empty():
			lift = result[-1][2] - point[2]
		was_skipped = false
		var kept := point.duplicate()
		kept[2] += lift
		result.append(kept)
	return result


## Returns null and sets `error` if no track can be made.
func convert(points: Array[PackedFloat64Array], track_name: String, mood := "summer") -> RouteTrack:
	report.clear()
	error = ""
	if points.size() < 5:
		error = "The file has only %d GPS points." % points.size()
		return null
	var without_height := 0
	for point in points:
		without_height += 1 if is_nan(point[2]) else 0
	if without_height > points.size() / 2.0:
		error = "The file has no heights, so it cannot become a track."
		return null
	for other in others:
		points = _combine(points, other)
	var raw := _clean(_to_metres(points, points))
	if raw.size() < 5:
		error = "The GPS points are all in one place."
		return null
	report.append("%d GPS points, %.2f km" % [points.size(), _length(raw) / 1000.0])

	var is_loop := true
	if average_laps:
		var laps := GpxLaps.new()
		raw = laps.average(raw, turn)
		report.append_array(laps.report)
		if raw.is_empty():
			error = "The recording has no complete lap."
			return null
	else:
		if loop == "turn":
			raw = _without_turn(raw)
		is_loop = _close(raw)
	var line := _resample(raw, is_loop)
	line = _smooth_plan(line, is_loop)
	var heights := _smooth_heights(line, is_loop)
	if error != "":
		return null
	if not is_loop:
		_join_shared_road(line, heights)
	if loop == "turn":
		if line.size() < 200 or _apart(line[0], line[-1]) > 0.01:
			error = "The ride does not come back to its start on the same road, so it cannot turn there."
			return null
		_add_turn(line, heights)
		is_loop = true
	if is_loop and not start_at.is_empty():
		var place := _to_metres([start_at], points)[0]
		var first := _nearest_index(line, place, 0, line.size() - 1)
		report.append("the lap starts %.0f m from the chosen place" % _apart(line[first], place))
		line = line.slice(first) + line.slice(0, first)
		heights = heights.slice(first) + heights.slice(0, first)

	var track := RouteTrack.new()
	track.is_loop = is_loop
	_fill(track, line, heights)
	track.display_name = track_name
	track.id = track_name.to_lower().replace(" ", "_").validate_filename()
	_describe(track)
	_decorate(track, mood)
	return track


## Moves the points sideways to the middle of two recordings of one ride, which matches them
## by the clock. Only real points of the other one count, so where it has few points it
## changes little.
func _combine(points: Array[PackedFloat64Array], other: Array[PackedFloat64Array]) -> Array[PackedFloat64Array]:
	var line := _to_metres(points, points)
	var there := _to_metres(other, points)
	var along := PackedFloat64Array([0.0])
	for i in line.size() - 1:
		along.append(along[i] + _apart(line[i], line[i + 1]))
	var places := PackedFloat64Array()  # along the line
	var moves := PackedVector2Array()
	var first := 0
	for i in other.size():
		if is_nan(other[i][3]) or (i > 0 and _apart(there[i], there[i - 1]) < 0.5):
			continue
		while first < line.size() - 2 and points[first + 1][3] < other[i][3] - TOGETHER_S:
			first += 1
		var last := first
		while last < line.size() - 1 and points[last][3] <= other[i][3] + TOGETHER_S:
			last += 1
		var at := _project(line, there[i], first, last)
		var move := Vector2(there[i].x - at.x, there[i].z - at.z)
		if move.length() < SAME_WITHIN and at.y > 0.0 and at.y < line.size() - 1:
			places.append(_at(along, at.y))
			moves.append(move)
	var result: Array[PackedFloat64Array] = []
	var scale := Vector2.ZERO  # degrees of longitude and latitude per m
	var origin := _to_metres([points[0], PackedFloat64Array([points[0][0] + 0.001, points[0][1] + 0.001, 0.0, 0.0])], points)
	scale = Vector2(0.001 / (origin[1].x - origin[0].x), 0.001 / (origin[1].z - origin[0].z))
	var squares := 0.0
	for move in moves:
		squares += move.length_squared()
	for i in points.size():
		var sum := Vector2.ZERO
		var total := 0.0
		for k in places.size():
			var weight := exp(-0.5 * ((places[k] - along[i]) / TOGETHER_WIDTH) ** 2)
			sum += moves[k] * weight
			total += weight
		var move := sum / (total + 1.0) / 2.0 if total > 0.0 else Vector2.ZERO
		var point := points[i].duplicate()
		point[0] += move.y * scale.y
		point[1] += move.x * scale.x
		result.append(point)
	report.append("combined with %d points of another recording, %.1f m to the side (typical)" % [
			places.size(), sqrt(squares / maxi(places.size(), 1))])
	return result


## x = east, y = height, z = south, in m from the middle of `area`.
func _to_metres(points: Array[PackedFloat64Array], area: Array[PackedFloat64Array]) -> PackedVector3Array:
	var low := Vector2(INF, INF)
	var high := -low
	for point in area:
		low = low.min(Vector2(point[0], point[1]))
		high = high.max(Vector2(point[0], point[1]))
	var latitude := (low.x + high.x) / 2.0
	var longitude := (low.y + high.y) / 2.0
	var curve := 1.0 - EARTH_E2 * sin(deg_to_rad(latitude)) ** 2
	var north_south := EARTH_A * (1.0 - EARTH_E2) / curve ** 1.5
	var east_west := EARTH_A / sqrt(curve) * cos(deg_to_rad(latitude))
	var result := PackedVector3Array()
	var height := NAN
	for point in points:  # the first known height
		if not is_nan(point[2]):
			height = point[2]
			break
	var base := height
	for point in points:
		height = height if is_nan(point[2]) else point[2]
		result.append(Vector3(deg_to_rad(point[1] - longitude) * east_west, height - base,
				-deg_to_rad(point[0] - latitude) * north_south))
	return result


## Leaves out points that are almost in the same place, and single points far off the line.
func _clean(points: PackedVector3Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for point in points:
		if result.is_empty() or _apart(point, result[-1]) >= LEAST_APART:
			result.append(point)
	var jumps := 0
	var i := 1
	while i < result.size() - 1:
		var there := _apart(result[i - 1], result[i])
		var back := _apart(result[i], result[i + 1])
		if minf(there, back) > 25.0 and _apart(result[i - 1], result[i + 1]) < 0.3 * minf(there, back):
			result.remove_at(i)
			jumps += 1
		else:
			i += 1
	if jumps > 0:
		report.append("left out %d GPS jumps" % jumps)
	return result


## Leaves out the turn itself at both ends of a ride out and back: what comes before the
## farthest place at the start, and what comes after it at the finish.
func _without_turn(points: PackedVector3Array) -> PackedVector3Array:
	var result := points
	for end in 2:
		result.reverse()  # first the finish, then the start
		var passed := 0.0
		var later := 0
		while later < result.size() - 1 and passed < 150.0:
			passed += _apart(result[later], result[later + 1])
			later += 1
		var farthest := 0
		for i in later:
			if _apart(result[i], result[later]) > _apart(result[farthest], result[later]):
				farthest = i
		result = result.slice(farthest)
	return result


## Joins the finish to the start if they are near each other. Returns true for a loop.
func _close(points: PackedVector3Array) -> bool:
	var gap := _apart(points[0], points[-1])
	var is_loop := loop == "yes" or (loop == "auto" and gap <= LOOP_GAP
			and _length(points) > 6.0 * maxf(gap, 50.0))
	if not is_loop:
		if loop != "turn":
			report.append("one way: finish and start are %.0f m apart" % gap)
		return false
	# A recording that goes on past the start would have to turn back.
	var ahead := _direction(points, 0)
	var removed := 0.0
	while points.size() > 10 and removed < 400.0 \
			and Vector2(points[-1].x - points[0].x, points[-1].z - points[0].z).dot(ahead) > LEAST_APART \
			and _direction(points, points.size() - 1).dot(ahead) > 0.0:
		removed += _apart(points[-1], points[-2])
		points.remove_at(points.size() - 1)
	if removed > 0.0:
		report.append("left out the last %.0f m, which go past the start" % removed)
	gap = _apart(points[0], points[-1])
	if gap > 3.0 * LEAST_APART:
		# A cubic spline that leaves and arrives in the riding direction.
		var from := points[-1]
		var to := points[0]
		var leave := _direction(points, points.size() - 1) * gap
		var arrive := ahead * gap
		var steps := ceili(gap / 5.0)
		for i in range(1, steps):
			var t := float(i) / steps
			var h1 := 2.0 * t ** 3 - 3.0 * t * t + 1.0
			var h2 := t ** 3 - 2.0 * t * t + t
			var h3 := t ** 3 - t * t
			points.append(Vector3(h1 * from.x + h2 * leave.x + (1.0 - h1) * to.x + h3 * arrive.x,
					lerpf(from.y, to.y, 1.0 - h1),
					h1 * from.z + h2 * leave.y + (1.0 - h1) * to.z + h3 * arrive.y))
	report.append("loop: closed a gap of %.0f m" % gap)
	return true


## Mean riding direction over about 30 m from a point near an end.
func _direction(points: PackedVector3Array, at: int) -> Vector2:
	var step := 1 if at < points.size() / 2.0 else -1
	var other := at + step
	while other > 0 and other < points.size() - 1 and _apart(points[at], points[other]) < 30.0:
		other += step
	return Vector2(points[other].x - points[at].x, points[other].z - points[at].z).normalized() * step


## Points STEP m apart along straight lines between the GPS points. On a loop the last
## point is one step before the first.
func _resample(points: PackedVector3Array, is_loop: bool) -> PackedVector3Array:
	var closed := points.duplicate()
	if is_loop:
		closed.append(points[0])
	var count := maxi(16, roundi(_length(closed) / STEP))
	var step := _length(closed) / count
	var result := PackedVector3Array([closed[0]])
	var passed := 0.0
	for i in closed.size() - 1:
		var part := _apart(closed[i], closed[i + 1])
		while result.size() * step <= passed + part and result.size() < count + 1:
			result.append(closed[i].lerp(closed[i + 1], (result.size() * step - passed) / part))
		passed += part
	if is_loop:
		if result.size() > count:
			result.resize(count)
	elif result.size() < count + 1:
		result.append(closed[-1])
	return result


## Smooths noise away without cutting corners, then rides along the result with a bike that
## cannot turn tighter than LEAST_RADIUS. This also makes a proper turn where the route goes
## back the way it came.
func _smooth_plan(line: PackedVector3Array, is_loop: bool) -> PackedVector3Array:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	for point in line:
		xs.append(point.x)
		zs.append(point.z)
	# Strong smoothing where the road runs evenly, light smoothing where strong smoothing
	# would move the road by more than GPS noise does, which means a real bend.
	var strong_xs := _keep_shape(xs, STRONGER * smooth_m, is_loop)
	var strong_zs := _keep_shape(zs, STRONGER * smooth_m, is_loop)
	xs = _keep_shape(xs, smooth_m, is_loop)
	zs = _keep_shape(zs, smooth_m, is_loop)
	var light := PackedFloat64Array()
	for i in line.size():
		light.append(smoothstep(NOISE, 2.0 * NOISE,
				Vector2(xs[i] - strong_xs[i], zs[i] - strong_zs[i]).length()))
	light = _smooth(_widest(light, roundi(1.5 * smooth_m / STEP), is_loop), smooth_m, is_loop)
	var smooth := PackedVector3Array()
	for i in line.size():
		smooth.append(Vector3(lerpf(strong_xs[i], xs[i], light[i]), line[i].y,
				lerpf(strong_zs[i], zs[i], light[i])))
	var traced := _resample(_trace(smooth, is_loop), is_loop)
	xs.clear()
	zs.clear()
	for point in traced:
		xs.append(point.x)
		zs.append(point.z)
	xs = _keep_shape(xs, 3.0, is_loop)
	zs = _keep_shape(zs, 3.0, is_loop)
	var moved := PackedFloat32Array()
	var at := 0
	for i in traced.size():
		traced[i].x = xs[i]
		traced[i].z = zs[i]
		# The nearest part of the original line, a little further on than last time.
		var nearest := INF
		for k in range(at, at + 25):
			var other := posmod(k, line.size()) if is_loop else clampi(k, 0, line.size() - 1)
			if _apart(traced[i], line[other]) < nearest:
				nearest = _apart(traced[i], line[other])
				at = k
		moved.append(nearest)
	moved.sort()
	report.append("tightest bend: radius %.0f m" % _tightest(xs, zs, is_loop))
	report.append("the road is within %.1f m of the GPS line for 95%% of the way, %.0f m at most" % [
			moved[int(0.95 * (moved.size() - 1))], moved[-1]])
	return traced


## Follows a line by steering toward a point a little ahead.
func _trace(line: PackedVector3Array, is_loop: bool) -> PackedVector3Array:
	var count := line.size()
	var ahead := roundi(LOOK_AHEAD / STEP)
	var start := count - mini(count / 2, 150) if is_loop else 0  # get on the line before the start
	var end := 2 * count if is_loop else count - 1
	var at := Vector2(line[start].x, line[start].z)
	var next := line[start + 1]
	var heading := (Vector2(next.x, next.z) - at).angle()
	var result := PackedVector3Array()
	var i := start
	var distance := 0.0
	while i < end and distance < 4.0 * count * STEP:
		# Move on to the nearest point of the line, but never back.
		var best := i
		var nearest := INF
		for k in range(i, mini(i + ahead + 2, end) + 1):
			var place := line[k % count]
			var away := at.distance_squared_to(Vector2(place.x, place.z))
			if away < nearest:
				nearest = away
				best = k
		i = best
		if i >= count or not is_loop:
			result.append(Vector3(at.x, line[i % count].y, at.y))
		var goal := line[(i + ahead) % count] if is_loop else line[mini(i + ahead, count - 1)]
		var to := Vector2(goal.x, goal.z) - at
		var turn := angle_difference(heading, to.angle())
		var curvature := signf(turn) / LEAST_RADIUS
		if absf(turn) < PI / 2.0:
			curvature = clampf(2.0 * sin(turn) / maxf(to.length(), 1.0), -1.0 / LEAST_RADIUS, 1.0 / LEAST_RADIUS)
		heading += curvature * TRACE_STEP
		at += Vector2.from_angle(heading) * TRACE_STEP
		distance += TRACE_STEP
	if is_loop and result.size() > 200:
		# Both ends follow the same line, so they differ very little. Spread that out.
		var gap := result[0] - result[-1]
		for k in 100:
			result[result.size() - 100 + k] += gap * smoothstep(0.0, 99.0, k)
		result.remove_at(result.size() - 1)
	return result


## Takes out single wrong heights, then smooths until no part is steeper than the limit.
func _smooth_heights(line: PackedVector3Array, is_loop: bool) -> PackedFloat64Array:
	var raw := PackedFloat64Array()
	var climb := 0.0
	for point in line:
		climb += maxf(0.0, point.y - raw[-1]) if not raw.is_empty() else 0.0
		raw.append(point.y)
	raw = _median(raw, roundi(0.75 * smooth_height_m / STEP), is_loop)
	var width := smooth_height_m
	while width < 400.0:
		var heights := _smooth(raw, width, is_loop)
		var steepest := 0.0
		for i in heights.size() - (0 if is_loop else 1):
			var next := (i + 1) % heights.size()
			steepest = maxf(steepest, absf(heights[next] - heights[i]) / _apart(line[i], line[next]))
		if steepest <= LIMIT:
			report.append("heights smoothed over %.0f m; the raw data climbs %.0f m" % [width, climb])
			return heights
		width *= 1.25
	error = "Parts of the route are steeper than %.0f%%, even after smoothing." % (100.0 * TrackData.MAX_GRADE)
	return raw


## A ride out and back uses the same road twice, but GPS puts it in two places. Gives both
## the same line and heights. If the ride ends on the road where it began, it ends exactly
## at the start. Changes both arrays.
func _join_shared_road(line: PackedVector3Array, heights: PackedFloat64Array) -> void:
	var least := SAME_LEAST_TURN if loop == "turn" else SAME_LEAST
	var cells: Dictionary[Vector2i, PackedInt32Array] = {}
	for i in line.size():
		var cell := Vector2i((Vector2(line[i].x, line[i].z) / 32.0).floor())
		if cell not in cells:
			cells[cell] = PackedInt32Array()
		cells[cell].append(i)
	var partners := PackedInt32Array()
	for i in line.size():
		partners.append(_partner(line, heights, cells, i, least))
	# Long stretches, as first and last point.
	var first := -1
	var missing := 0
	var runs: Array[Vector2i] = []
	for i in line.size() + 1:
		if i < line.size() and partners[i] >= 0:
			first = i if first < 0 else first
			missing = 0
		elif first >= 0:
			missing += 1
			if missing > 10 or i == line.size():
				var last := i - missing
				if (last - first) * STEP > least:
					runs.append(Vector2i(first, last))
				first = -1
	var original := line.duplicate()
	var original_heights := heights.duplicate()
	var stretches: Array[Vector4i] = []  # first and last point on the way out and on the way back
	for run in runs:
		var from := run.x
		var to := run.y
		if stretches.any(func(known: Vector4i) -> bool: return from < known.w and to > known.z):
			continue  # the way back of a stretch that is known already
		# Where the roads part, they are one road only as long as they are as close as usual.
		var gaps := PackedFloat64Array()
		for i in range(from, to + 1):
			if partners[i] >= 0:
				gaps.append(_apart(line[i], line[partners[i]]))
		gaps.sort()
		@warning_ignore("integer_division")
		var usual := maxf(4.0, 1.25 * gaps[gaps.size() / 2])
		while from < to and from > 0 and (partners[from] < 0 or _apart(line[from], line[partners[from]]) > usual):
			from += 1
		while to > from and (partners[to] < 0 or _apart(line[to], line[partners[to]]) > usual):
			to -= 1
		if loop == "turn":  # and a little less, because one of them already turns away there
			to -= 6
			from += 0 if from <= 30 else 6
			while partners[to] < 0:
				to -= 1
			while partners[from] < 0:
				from += 1
		if (to - from) * STEP < least:
			continue
		var back_from := partners[to]
		var back_to := partners[from]
		if from <= (30 if loop == "turn" else 10):  # the ride ends where it began, so leave out what goes on past it
			from = 0
			back_to = _nearest_index(original, original[0], back_from, original.size() - 1)
			line.resize(back_to + 1)
			heights.resize(back_to + 1)
		stretches.append(Vector4i(from, to, back_from, back_to))
		if loop != "turn":
			break  # one shared road is enough on other tracks
	for stretch in stretches:
		var from := stretch.x
		var to := stretch.y
		var back_from := stretch.z
		var back_to := stretch.w
		# The middle of both.
		var moves := PackedVector2Array()
		var lifts := PackedFloat64Array()
		for i in range(from, to + 1):
			var at := _project(original, original[i], back_from, back_to)
			moves.append(Vector2(at.x - original[i].x, at.z - original[i].z) / 2.0)
			lifts.append((_at(original_heights, at.y) - original_heights[i]) / 2.0)
		_move_part(line, heights, from, to, moves, lifts, stretches)
		# The way back follows that line exactly.
		moves.clear()
		lifts.clear()
		for i in range(back_from, back_to + 1):
			var at := _project(line, original[i], from, to)
			moves.append(Vector2(at.x - original[i].x, at.z - original[i].z))
			lifts.append(_at(heights, at.y) - original_heights[i])
		_move_part(line, heights, back_from, back_to, moves, lifts, stretches)
		if from == 0:
			line[-1] = line[0]
			heights[-1] = heights[0]
		report.append("%.2f km of road are used in both directions, and are now one road%s" % [
				(to - from) * STEP / 1000.0, "; start and finish are in one place" if from == 0 else ""])
	if loop == "turn":
		_round_junctions(line, stretches)


## Takes out the kinks where one road becomes two. The shared road itself stays as it is.
func _round_junctions(line: PackedVector3Array, stretches: Array[Vector4i]) -> void:
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	for point in line:
		xs.append(point.x)
		zs.append(point.z)
	xs = _keep_shape(xs, 4.0, false)
	zs = _keep_shape(zs, 4.0, false)
	for i in line.size():
		var away := 1000000
		for stretch in stretches:
			away = mini(away, maxi(maxi(stretch.x - i, i - stretch.y), 0))
			away = mini(away, maxi(maxi(stretch.z - i, i - stretch.w), 0))
		var share := smoothstep(0.0, 6.0, away * STEP) * (1.0 - smoothstep(30.0, 60.0, away * STEP))
		line[i].x = lerpf(line[i].x, xs[i], share)
		line[i].z = lerpf(line[i].z, zs[i], share)


## The ride ends where it began, on the same road. Replaces the end of that road by a turning
## circle of the same length, ridden counterclockwise. Changes both arrays.
func _add_turn(line: PackedVector3Array, heights: PackedFloat64Array) -> void:
	# To the right for 60 degrees, to the left for 300, to the right for 60.
	var turns := PackedVector2Array()
	var heading := 0.0
	var at := Vector2.ZERO
	var step := 0.05
	var sixth := TURN_RADIUS * PI / 3.0
	for i in roundi(7.0 * sixth / step):
		heading += (1.0 if i * step < sixth or i * step >= 6.0 * sixth else -1.0) * step / TURN_RADIUS
		at += Vector2.from_angle(heading) * step
		if (i + 1) % roundi(STEP / step) == 0:
			turns.append(at)
	var cut := roundi(TURN_RADIUS * (1.0 + sqrt(3.0)) / STEP)  # so its far side is where the ride turned
	var last := line.size() - 1 - cut
	var from := line[last]
	var ahead := Vector2(from.x - line[last - 8].x, from.z - line[last - 8].z).normalized()
	var slope := (heights[last] - heights[last - 8]) / (8.0 * STEP)
	var drop := PackedVector3Array()
	var levels := PackedFloat64Array()
	var height := heights[last]
	var half := turns.size() / 2.0
	for i in turns.size():
		var place := turns[i].rotated(ahead.angle())
		drop.append(Vector3(from.x + place.x, 0.0, from.z + place.y))
		# The slope goes to zero halfway around and comes back the other way.
		var share := 1.0 - (i + 0.5) / half
		height += slope * STEP * signf(share) * smoothstep(0.0, 1.0, absf(share))
		levels.append(height)
	# The same place on the way out. The points of the two ways do not lie side by side.
	var first := int(_project(line, from, 0, 2 * cut).y) + 1
	var road := line.slice(first, last + 1)
	var road_heights := heights.slice(first, last + 1)
	# Rounds the places where the road begins to bend. The road itself stays exactly as it is.
	var around := 20
	var near := road.slice(-around) + drop + road.slice(0, around)
	var xs := PackedFloat64Array()
	var zs := PackedFloat64Array()
	for point in near:
		xs.append(point.x)
		zs.append(point.z)
	xs = _keep_shape(xs, 3.0, false)
	zs = _keep_shape(zs, 3.0, false)
	for i in drop.size():
		drop[i] = Vector3(xs[around + i], 0.0, zs[around + i])
	line.clear()
	line.append_array(road + drop)
	heights.clear()
	heights.append_array(road_heights + levels)
	report.append("turning circle of %.0f m radius where the ride comes back to its start" % TURN_RADIUS)


## The nearest point of another part of the ride in the opposite direction, or -1.
func _partner(line: PackedVector3Array, heights: PackedFloat64Array,
		cells: Dictionary[Vector2i, PackedInt32Array], i: int, least: float) -> int:
	var best := SAME_WITHIN
	var found := -1
	var middle := Vector2i((Vector2(line[i].x, line[i].z) / 32.0).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			for other in cells.get(middle + Vector2i(x, y), PackedInt32Array()):
				if absi(other - i) * STEP < least or absf(heights[i] - heights[other]) > 12.0:
					continue
				var away := _apart(line[i], line[other])
				if away < best and _along(line, i).dot(_along(line, other)) < -0.7:
					best = away
					found = other
	return found


func _along(line: PackedVector3Array, i: int) -> Vector2:
	var part := line[mini(i + 2, line.size() - 1)] - line[maxi(i - 2, 0)]
	return Vector2(part.x, part.z).normalized()


func _nearest_index(line: PackedVector3Array, at: Vector3, from: int, to: int) -> int:
	var best := from
	for i in range(from, to + 1):
		if _apart(line[i], at) < _apart(line[best], at):
			best = i
	return best


## The nearest place on a part of the line. y is its index, with a fraction.
func _project(line: PackedVector3Array, at: Vector3, from: int, to: int) -> Vector3:
	var near := _nearest_index(line, at, from, to)
	var best := INF
	var result := Vector3(line[near].x, near, line[near].z)
	for i: int in [near - 1, near]:
		if i < from or i + 1 > to:
			continue
		var part := Vector2(line[i + 1].x - line[i].x, line[i + 1].z - line[i].z)
		var t := clampf(Vector2(at.x - line[i].x, at.z - line[i].z).dot(part) / part.length_squared(), 0.0, 1.0)
		var place := line[i].lerp(line[i + 1], t)
		if _apart(place, at) < best:
			best = _apart(place, at)
			result = Vector3(place.x, i + t, place.z)
	return result


func _at(values: PackedFloat64Array, index: float) -> float:
	var i := mini(int(index), values.size() - 2)
	return lerpf(values[i], values[i + 1], index - i)


## Moves a part of the line. Beyond its ends the move fades out, slowly for heights, but
## before the next road that is used in both directions.
func _move_part(line: PackedVector3Array, heights: PackedFloat64Array, from: int, to: int,
		moves: PackedVector2Array, lifts: PackedFloat64Array, stretches: Array[Vector4i]) -> void:
	var fade_before := 300.0
	var fade_after := 300.0
	for stretch in stretches:
		for part: Vector2i in [Vector2i(stretch.x, stretch.y), Vector2i(stretch.z, stretch.w)]:
			if part.y < from:
				fade_before = minf(fade_before, (from - part.y) * STEP)
			if part.x > to:
				fade_after = minf(fade_after, (part.x - to) * STEP)
	for i in line.size():
		var beyond := maxi(maxi(from - i, i - to), 0) * STEP
		var fade := fade_before if i < from else fade_after
		if beyond > fade:
			continue
		var k := clampi(i - from, 0, moves.size() - 1)
		var share := 1.0 - smoothstep(0.0, minf(60.0, fade), beyond)
		line[i].x += moves[k].x * share
		line[i].z += moves[k].y * share
		heights[i] += lifts[k] * (1.0 - smoothstep(0.0, fade, beyond))


## Stores the line as points at equal distances along the rail.
func _fill(track: RouteTrack, line: PackedVector3Array, heights: PackedFloat64Array) -> void:
	var points := line.duplicate()
	for i in points.size():
		points[i].y = heights[i]
	if track.is_loop:
		points.append(points[0])
		heights = heights.duplicate()
		heights.append(heights[0])
	# Distances along the rail, with the small extra length of bends.
	var along := PackedFloat64Array([0.0])
	for i in points.size() - 1:
		var flat := Vector2(points[i + 1].x - points[i].x, points[i + 1].z - points[i].z).length()
		var before := _heading(points, i, track.is_loop)
		var turn := absf(angle_difference(before, _heading(points, i + 1, track.is_loop)))
		flat *= 1.0 + turn * turn / 24.0
		var rise := heights[i + 1] - heights[i]
		along.append(along[i] + sqrt(flat * flat + rise * rise))
	track.length = along[-1]
	var count := roundi(track.length / STEP)
	var plan := PackedVector2Array()
	var values := PackedFloat64Array()
	var k := 0
	for i in count + 1:
		var s := minf(track.length * i / count, track.length)
		while k < along.size() - 2 and along[k + 1] < s:
			k += 1
		var t := (s - along[k]) / (along[k + 1] - along[k])
		var at := _curve_point(points, heights, k, t, track.is_loop)
		plan.append(Vector2(snappedf(at.x, 0.0005), snappedf(at.z, 0.0005)))
		values.append(snappedf(at.y, 0.00001))
	if track.is_loop:
		plan[count] = plan[0]
		values[count] = values[0]
	track.plan_points = plan
	track.height_points = values


## Catmull-Rom spline through the points.
func _curve_point(points: PackedVector3Array, heights: PackedFloat64Array, i: int, t: float,
		is_loop: bool) -> Vector3:
	var last := points.size() - 1
	var a := posmod(i - 1, last) if is_loop else maxi(i - 1, 0)
	var d := (i + 2) % last if is_loop else mini(i + 2, last)
	return Vector3(
			cubic_interpolate(points[i].x, points[i + 1].x, points[a].x, points[d].x, t),
			cubic_interpolate(heights[i], heights[i + 1], heights[a], heights[d], t),
			cubic_interpolate(points[i].z, points[i + 1].z, points[a].z, points[d].z, t))


func _heading(points: PackedVector3Array, i: int, is_loop: bool) -> float:
	var last := points.size() - 1
	var from := posmod(i - 1, last) if is_loop else maxi(i - 1, 0)
	var to := (i + 1) % last if is_loop else mini(i + 1, last)
	return atan2(points[to].z - points[from].z, points[to].x - points[from].x)


func _describe(track: RouteTrack) -> void:
	var grade := track.max_grade()
	var climb := track.total_climb()
	var per_km := 1000.0 * climb / track.length
	track.category = "Flat" if per_km < 4.0 else ("Rolling" if per_km < 18.0 else "Climbs")
	if grade > TrackData.MAX_GRADE:
		report.append("warning: too steep")
	report.append("track: %.2f km, climb %.0f m, steepest %.1f%%, tab %s" % [
			track.length / 1000.0, climb, 100.0 * grade, track.category])
	var road := RoadLine.new(track)
	var near := 0
	var worst := 0.0
	var points := road.points()
	for i in points.size():
		if road.is_narrow(i - road.before) and absf(road.curvatures[i]) < RoadLine.TIGHT:
			near += 1
			for other in range(i + 40, mini(points.size(), i + 4000), 3):
				if points[i].distance_to(points[other]) < 8.0:
					worst = maxf(worst, absf(road.heights[i] - road.heights[other]))
	if near > 0:
		report.append("note: %.0f m of road runs close to another part of the road" % (near * road.spacing))
	if worst > 1.0:
		report.append("warning: two parts of the road are in one place, up to %.0f m apart in height" % worst)
	track.bridge_at = _bridge_place(track, road)


## A level, straight place with no other road near, as close to 40% of the lap as possible.
func _bridge_place(track: RouteTrack, road: RoadLine) -> float:
	var best := -1.0
	var reach := int(45.0 / road.spacing)
	# Not on road that is used in both directions: the bridge would be there for one of them only.
	var shared: Dictionary[int, bool] = {}
	for i in road.samples:
		if road.is_repeated(i):
			shared[i] = true
			shared[int(road.nearest(road.plan_at(i, 0.0)).x)] = true
	for i in range(int(200.0 / road.spacing), road.samples - int(200.0 / road.spacing), 10):
		var share := float(i) / road.samples
		if best >= 0.0 and absf(share - 0.4) >= absf(best - 0.4):
			continue
		var is_good := true
		for k in range(-reach, reach + 1, 3):
			is_good = is_good and i + k not in shared and absf(road.curvatures[i + k + road.before]) < 1.0 / 180.0 \
					and absf(road.slopes[i + k + road.before]) < 0.025
		if not is_good:
			continue
		for side: float in [-1.0, 1.0]:
			for offset: float in [30.0, 60.0, 90.0]:
				is_good = is_good and road.distance(road.plan_at(i, side * offset)) > 0.85 * offset
		if is_good:
			best = share
	return best


func _decorate(track: RouteTrack, mood: String) -> void:
	for key in PER_MILE:
		track.set(key, roundi(PER_MILE[key] * track.length / Units.METERS_PER_MILE))
	track.roadside_tree_spacing = 17.0
	track.realistic_pines = true
	track.pine_share = 0.2
	track.hill_height = 16.0
	for key: String in MOODS[mood]:
		track.set(key, MOODS[mood][key])


## Smoothing shrinks bends. Adding back what a second smoothing takes away prevents most of it.
func _keep_shape(values: PackedFloat64Array, width: float, is_loop: bool) -> PackedFloat64Array:
	var once := _smooth(values, width, is_loop)
	var twice := _smooth(once, width, is_loop)
	for i in once.size():
		once[i] = 2.0 * once[i] - twice[i]
	return once


## Gaussian smoothing with a standard deviation of `width` m.
func _smooth(values: PackedFloat64Array, width: float, is_loop: bool) -> PackedFloat64Array:
	var deviation := width / STEP
	if deviation < 0.3:
		return values.duplicate()
	var reach := ceili(3.5 * deviation)
	var weights := PackedFloat64Array()
	var total := 0.0
	for k in range(-reach, reach + 1):
		weights.append(exp(-0.5 * (k / deviation) ** 2))
		total += weights[-1]
	var padded := _pad(values, reach, is_loop)
	var result := PackedFloat64Array()
	for i in values.size():
		var sum := 0.0
		for k in weights.size():
			sum += weights[k] * padded[i + k]
		result.append(sum / total)
	return result


## The largest value within `reach` points.
func _widest(values: PackedFloat64Array, reach: int, is_loop: bool) -> PackedFloat64Array:
	var result := PackedFloat64Array()
	for i in values.size():
		var most := 0.0
		for k in range(i - reach, i + reach + 1):
			if is_loop or (k >= 0 and k < values.size()):
				most = maxf(most, values[posmod(k, values.size())])
		result.append(most)
	return result


func _median(values: PackedFloat64Array, reach: int, is_loop: bool) -> PackedFloat64Array:
	var padded := _pad(values, reach, is_loop)
	var window := padded.slice(0, 2 * reach + 1)
	window.sort()
	var result := PackedFloat64Array()
	for i in values.size():
		result.append(window[reach])
		if i + 2 * reach + 1 < padded.size():
			window.remove_at(window.bsearch(padded[i]))
			window.insert(window.bsearch(padded[i + 2 * reach + 1]), padded[i + 2 * reach + 1])
	return result


## More values at both ends: from the other end of a loop, or turned around the end point,
## which keeps the end in its place and the slope the same.
func _pad(values: PackedFloat64Array, reach: int, is_loop: bool) -> PackedFloat64Array:
	var count := values.size()
	var result := PackedFloat64Array()
	for i in range(-reach, count + reach):
		if i >= 0 and i < count:
			result.append(values[i])
		elif is_loop:
			result.append(values[posmod(i, count)])
		elif i < 0:
			result.append(2.0 * values[0] - values[mini(-i, count - 1)])
		else:
			result.append(2.0 * values[count - 1] - values[maxi(2 * (count - 1) - i, 0)])
	return result


## Curvature in 1/m.
func _bend(xs: PackedFloat64Array, zs: PackedFloat64Array, i: int, is_loop: bool) -> float:
	var count := xs.size()
	if not is_loop and (i == 0 or i == count - 1):
		return 0.0
	var from := posmod(i - 1, count)
	var to := (i + 1) % count
	var ax := xs[i] - xs[from]
	var az := zs[i] - zs[from]
	var bx := xs[to] - xs[i]
	var bz := zs[to] - zs[i]
	return absf(atan2(ax * bz - az * bx, ax * bx + az * bz)) / maxf(0.01, 0.5 * (
			sqrt(ax * ax + az * az) + sqrt(bx * bx + bz * bz)))


func _tightest(xs: PackedFloat64Array, zs: PackedFloat64Array, is_loop: bool) -> float:
	var most := 1e-6
	for i in xs.size():
		most = maxf(most, _bend(xs, zs, i, is_loop))
	return 1.0 / most


func _length(points: PackedVector3Array) -> float:
	var sum := 0.0
	for i in points.size() - 1:
		sum += _apart(points[i], points[i + 1])
	return sum


## Horizontal distance.
static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
