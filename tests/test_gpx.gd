extends SceneTree
## Headless test: tracks made from GPS files. All GPS data here is made up.
## godot --headless --path <project> --script res://tests/test_gpx.gd

const FILE := "user://test_gpx.gpx"
const NORTH := 111132.0      # m per degree at 45 degrees north
const EAST := 78847.0

var _failures := 0
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_random.seed = 7
	_test_loop()
	_test_open()
	_test_laps()
	_test_out_and_back()
	_test_turning_circle()
	_test_hairpins()
	_test_refused()
	_test_fade()
	_test_grade()
	DirAccess.remove_absolute(FILE)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


## Places are x = east, y = height, z = south, in m.
func _read(places: PackedVector3Array, noise: float, with_heights := true) -> Array[PackedFloat64Array]:
	var text := "<?xml version=\"1.0\"?>\n<gpx><metadata><name>Secret Valley</name></metadata><trk><name>Secret Valley</name><trkseg>\n"
	for at in places:
		text += "<trkpt lat=\"%.8f\" lon=\"%.8f\">" % [
				45.0 - (at.z + _random.randfn(0.0, noise)) / NORTH,
				7.0 + (at.x + _random.randfn(0.0, noise)) / EAST]
		if with_heights:
			text += "<ele>%.2f</ele>" % (at.y + 800.0 + _random.randfn(0.0, 0.5 * noise))
		text += "<time>2020-01-01T00:00:00Z</time></trkpt>\n"
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string(text + "</trkseg></trk></gpx>")
	file.close()
	return GpxConverter.read_points(FILE)


## A circle of 500 m radius with 30 m high hills, ridden from one angle to another.
func _circle(from: float, to: float) -> PackedVector3Array:
	var places := PackedVector3Array()
	var count := int(absf(to - from) * 500.0 / 10.0)
	for i in count + 1:
		var angle := lerpf(from, to, float(i) / count)
		places.append(Vector3(cos(angle) * 500.0, 30.0 * sin(2.0 * angle), sin(angle) * 500.0))
	return places


## What every track made from a GPS file must satisfy.
func _check_track(track: RouteTrack) -> void:
	_check(track.max_grade() <= TrackData.MAX_GRADE, "not steeper than 20%% (%.1f%%)" % (100.0 * track.max_grade()))
	var points := track.plan()
	var spacing := track.length / track.samples()
	var rail := 0.0
	var spacing_error := 0.0
	for i in track.samples():
		var rise := track.height((i + 1) * spacing) - track.height(i * spacing)
		var part := sqrt(points[i].distance_squared_to(points[i + 1]) + rise * rise)
		rail += part
		spacing_error = maxf(spacing_error, absf(part - spacing))
	_check(absf(rail - track.length) < 0.001 * track.length, "rail length matches (%.1f m, %.1f m)" % [rail, track.length])
	_check(spacing_error < 0.1, "points evenly spaced (within %.3f m)" % spacing_error)
	var slope_error := 0.0
	for i in 2000:
		var s := 1.0 + (track.length - 2.0) * i / 2000.0
		var measured := (track.height(s + 0.01) - track.height(s - 0.01)) / 0.02
		slope_error = maxf(slope_error, absf(measured - track.sin_slope(s)))
	_check(slope_error < 1e-3, "slope matches height (within %.5f)" % slope_error)
	var road := RoadLine.new(track)
	var most := 0.0
	for i in track.samples():
		most = maxf(most, absf(road.curvature_at(i)))
	_check(most < 1.0 / 7.0, "tightest bend has a radius of %.0f m" % (1.0 / maxf(most, 1e-6)))
	if track.is_loop:
		_check(points[0].distance_to(points[-1]) < 0.01, "ends where it starts")
		_check(absf(track.height(0.0) - track.height(track.length - 1e-6)) < 0.001
				and absf(track.sin_slope(0.0) - track.sin_slope(track.length - 1e-6)) < 0.001,
				"height and slope join up at the start line")
		var turn := absf((points[1] - points[0]).angle_to(points[-1] - points[-2]))
		_check(turn < deg_to_rad(12.0), "no kink at the start line (%.1f degrees)" % rad_to_deg(turn))


func _test_loop() -> void:
	print("Loop with a gap of 200 m and 2.5 m of noise")
	var converter := GpxConverter.new()
	var points := _read(_circle(0.0, TAU - 0.4), 2.5)
	points[60][2] += 60.0  # a wrong height
	var track := converter.convert(points, "Test Loop")
	_check(track != null and track.is_loop, "becomes a loop")
	if track == null:
		return
	_check(absf(track.length - TAU * 500.0) < 60.0, "length %.0f m, about %.0f m" % [track.length, TAU * 500.0])
	_check_track(track)
	_check(absf(track.total_climb() - 120.0) < 15.0, "climbs %.0f m, about 120 m" % track.total_climb())
	var off := 0.0
	for at in track.plan():
		off = maxf(off, absf(at.length() - 500.0))
	_check(off < 25.0, "within %.1f m of the true road" % off)
	var bends := RoadLine.new(track)
	var sharpest := 0.0
	for i in range(100, track.samples() * 9 / 10):
		sharpest = maxf(sharpest, absf(bends.curvature_at(i)))
	_check(sharpest < 1.0 / 60.0, "noise is gone: no bend under 60 m where the road is an even curve (%.0f m)" % (1.0 / sharpest))
	var saved := var_to_str(track) + track.id + track.display_name
	for key in track.get_property_list():
		saved += str(track.get(key["name"])) if key["type"] == TYPE_STRING else ""
	_check("Secret" not in saved, "the name in the file is not used")
	_check(track.id == "test_loop", "id %s" % track.id)


func _test_open() -> void:
	print("One way, half a circle")
	var track := GpxConverter.new().convert(_read(_circle(0.0, PI), 2.0), "Test Road", "evening")
	_check(track != null and not track.is_loop, "stays open")
	if track == null:
		return
	_check(track.evening, "evening mood")
	_check(track.plan()[0].distance_to(track.plan()[-1]) > 900.0, "finish is far from the start")
	_check_track(track)
	var forced := GpxConverter.new()
	forced.loop = "no"
	_check(not forced.convert(_read(_circle(0.0, TAU - 0.1), 1.0), "Test").is_loop, "--loop no is kept")


## Heights are measured 20 m late and drift, one lap has a detour, the start is off the road.
func _test_laps() -> void:
	print("Four laps clockwise and two back, from a car park")
	var places := PackedVector3Array()
	for i in 20:
		places.append(Vector3(300.0 + i * 10.0, 25.0, 40.0))
	var angles := PackedFloat64Array()
	for i in int(4.0 * TAU * 500.0 / 5.0):
		angles.append(0.08 + i * 5.0 / 500.0)
	for i in int(2.0 * TAU * 500.0 / 5.0):
		angles.append(angles[-1] - 5.0 / 500.0)
	for i in angles.size():
		var late := angles[i] + (-0.04 if i < angles.size() * 2 / 3 else 0.04)
		var radius := 498.0 if i < angles.size() * 2 / 3 else 502.0
		if i > 800 and i < 830:
			radius = 440.0
		places.append(Vector3(cos(angles[i]) * radius, 30.0 * sin(2.0 * late) + 0.01 * i, sin(angles[i]) * radius))
	var converter := GpxConverter.new()
	converter.average_laps = true
	converter.turn = "counterclockwise"
	var track := converter.convert(_read(places, 1.5), "Test Laps")
	_check(track != null and track.is_loop, "becomes a loop")
	if track == null:
		return
	_check_track(track)
	_check(absf(track.length - TAU * 500.0) < 25.0, "one lap, %.0f m of %.0f m" % [track.length, TAU * 500.0])
	var line := PackedVector3Array()
	var off := 0.0
	var wrong := 0.0
	for i in track.samples():
		var at := track.plan()[i]
		line.append(Vector3(at.x, 0.0, at.y))
	var middle := Vector3.ZERO
	for at in line:
		middle += at / line.size()
	for i in line.size():
		var at := line[i] - middle
		off = maxf(off, absf(Vector2(at.x, at.z).length() - 500.0))
		wrong = maxf(wrong, absf(track.height(i * track.length / line.size())
				- track.level() - 30.0 * sin(2.0 * atan2(at.z, at.x))))
	_check(not GpxLaps.is_clockwise(line), "turned counterclockwise")
	_check(off < 4.0, "within %.1f m of the middle of the road" % off)
	_check(wrong < 3.0, "heights within %.1f m, though measured late" % wrong)
	var single := GpxConverter.new()
	single.average_laps = true
	_check(single.convert(_read(_circle(0.0, PI), 1.0), "Test") == null and single.error != "",
			"a ride without a complete lap is refused")


## Out along a road, around a loop with a photo stop, and back on the same road.
func _test_out_and_back() -> void:
	print("Out and back on one road, with a stop and an extra bit")
	var places := PackedVector3Array()
	for i in 101:
		places.append(Vector3(2.0, i * 0.4, -i * 10.0))
	for i in range(1, 126):
		var angle := i / 125.0 * TAU * 0.98
		places.append(Vector3(202.0 - 200.0 * cos(angle), 40.0 + 15.0 * sin(angle / 2.0), -1000.0 - 200.0 * sin(angle)))
	for i in 111:
		places.append(Vector3(-4.0, 43.0 - i * 0.4, -1000.0 + i * 10.0))
	var points := _read(places, 1.0)
	# A point every 6 s, a stop of 30 minutes with a detour, then heights 7 m too low.
	var stop := 163
	for i in points.size():
		points[i][3] = i * 6.0 + (1800.0 if i > stop else 0.0)
		points[i][2] -= 7.0 if i > stop else 0.0
	for i in 20:
		var extra := points[stop].duplicate()
		extra[0] += 0.0002 * i
		extra[3] += 60.0 + i * 60.0
		points.insert(stop + 1 + i, extra)
	var part := GpxConverter.cut(points, 1.0, INF, [Vector2(stop * 0.1 + 0.05, stop * 0.1 + 30.05)])
	_check(part.size() == points.size() - 20 - 10, "stop and first minute are left out")
	_check(absf(part[stop - 10][2] - part[stop - 9][2]) < 0.01, "heights go on after the stop")
	var converter := GpxConverter.new()
	converter.loop = "no"
	var track := converter.convert(part, "Test Back")
	_check(track != null, "can be converted")
	if track == null:
		return
	_check_track(track)
	var plan := track.plan()
	_check(plan[0].distance_to(plan[-1]) < 0.01
			and absf(track.height(0.0) - track.height(track.length)) < 0.1, "ends exactly at the start")
	var road := RoadLine.new(track)
	var repeated := 0
	for i in track.samples():
		repeated += 1 if road.is_repeated(i) else 0
	_check(absf(repeated * road.spacing - 890.0) < 80.0, "%.0f m are one road" % (repeated * road.spacing))
	_check(not road.is_repeated(100) and road.is_repeated(track.samples() - 100), "drawn on the way out only")


## A loop at the far end of two roads that are both used in both directions, with another loop
## between them, recorded by two devices.
func _test_turning_circle() -> void:
	print("Turning circle, two shared roads and a second recording")
	var corners: Array[Vector3] = [Vector3(0, 0, 3), Vector3(300, 3, 3), Vector3(340, 3, -60), Vector3(500, 5, -60),
			Vector3(540, 5, 3), Vector3(900, 9, 3), Vector3(940, 9, -100), Vector3(1200, 12, -100),
			Vector3(1200, 12, -3), Vector3(940, 9, -3), Vector3(540, 5, -3), Vector3(500, 5, 80),
			Vector3(340, 3, 80), Vector3(300, 3, -3), Vector3(0, 0, -3)]
	var places := PackedVector3Array()
	for i in corners.size() - 1:
		var count := int(corners[i].distance_to(corners[i + 1]) / 8.0)
		for k in count:
			places.append(corners[i].lerp(corners[i + 1], float(k) / count))
	places.append(corners[-1])
	var recordings: Array = []
	for aside: float in [2.0, -2.0]:  # each device is wrong by 2 m, to other sides
		var moved := places.duplicate()
		for i in moved.size():
			moved[i].z += aside
		# Heights are in the first file only.
		var points := _read(moved, 0.3, recordings.is_empty())
		for i in points.size():
			points[i][3] = i
		recordings.append(points)
	var converter := GpxConverter.new()
	converter.loop = "turn"
	converter.smooth_m = 5.0
	converter.others.append(recordings[1])
	var start := 50
	converter.start_at = recordings[0][start]
	var track := converter.convert(recordings[0], "Test Turn")
	_check(track != null and track.is_loop, "can be converted, as a loop %s" % converter.error)
	if track == null:
		return
	_check_track(track)
	var road := RoadLine.new(track)
	var stretches := 0
	var repeated := 0
	var tightest := 0.0
	for i in track.samples():
		repeated += 1 if road.is_repeated(i) else 0
		stretches += 1 if road.is_repeated(i) and not road.is_repeated(i + 1) else 0
		tightest = maxf(tightest, absf(road.curvature_at(i)))
	_check(stretches == 2 and repeated * road.spacing > 500.0, "%d roads, %.0f m, are used in both directions" % [
			stretches, repeated * road.spacing])
	_check(tightest < 1.0 / 8.0, "no kink where they part, tightest bend %.1f m" % (1.0 / tightest))
	# The middle of the first road is at z = 0, whatever the two devices say.
	var low := INF
	for point in track.plan():
		low = minf(low, point.x)
	var off := 0.0
	var middle := road.plan_at(road.nearest(Vector2(low + 700.0, 0.0)).x, 0.0).y
	for x: float in [100.0, 150.0, 200.0]:
		var at := Vector2(low + x, middle)
		off = maxf(off, road.distance(at))
	_check(off < 1.0, "the two shared roads are in one line within %.1f m, like the real ones" % off)
	_check(absf(track.plan()[0].x - low - places[start].x) < 5.0, "the lap starts at the chosen place")
	converter = GpxConverter.new()
	converter.loop = "turn"
	_check(converter.convert(_read(_circle(0.0, PI), 1.0), "Test") == null and "turn" in converter.error,
			"a ride that ends elsewhere is refused: %s" % converter.error)


func _test_hairpins() -> void:
	print("Hairpins at 9% and a turn back")
	var places := PackedVector3Array()
	var height := 0.0
	for row in 5:
		for i in 26:
			var x := i * 10.0 if row % 2 == 0 else 250.0 - i * 10.0
			places.append(Vector3(x, height, -row * 28.0))
			height += 0.9
		height += 1.6
	var track := GpxConverter.new().convert(_read(places, 1.0), "Test Hairpins")
	_check(track != null, "can be converted")
	if track != null:
		_check_track(track)
	places.clear()
	for i in 81:
		places.append(Vector3(i * 10.0 if i <= 40 else 800.0 - i * 10.0, 0.0, 0.0 if i <= 40 else 1.0))
	track = GpxConverter.new().convert(_read(places, 0.5), "Test Back")
	_check(track != null, "out and back can be converted")
	if track != null:
		_check_track(track)


func _test_refused() -> void:
	print("Files that cannot be used")
	var converter := GpxConverter.new()
	_check(converter.convert(_read(_circle(0.0, PI), 1.0, false), "Test") == null
			and "no heights" in converter.error, "without heights: %s" % converter.error)
	_check(converter.convert(_read(PackedVector3Array([Vector3.ZERO, Vector3.ONE]), 0.0), "Test") == null,
			"too few points: %s" % converter.error)
	var cliff := PackedVector3Array()
	for i in 200:
		cliff.append(Vector3(i * 10.0, i * 4.0, 0.0))
	_check(converter.convert(_read(cliff, 0.0), "Test") == null and "steeper" in converter.error,
			"a 40%% climb: %s" % converter.error)


func _test_fade() -> void:
	print("Fade when the rider goes back to the start")
	var ride := preload("res://scripts/ride.gd")
	_check(ride.fade_at(0.0, 0.0, 1000.0) == 0.0, "clear at the first start")
	_check(ride.fade_at(500.0, 10.0, 1000.0) == 0.0, "clear on the way")
	_check(ride.fade_at(999.99, 10.0, 1000.0) > 0.95 and ride.fade_at(1000.01, 10.0, 1000.0) > 0.95,
			"black at the jump")
	_check(ride.fade_at(1010.0, 10.0, 1000.0) == 0.0, "clear again after a second")


func _test_grade() -> void:
	print("Grade")
	_check(absf(rad_to_deg(asin(TrackData.sin_from_grade(0.07))) - 4.004) < 0.001, "7% is 4.0 degrees")
