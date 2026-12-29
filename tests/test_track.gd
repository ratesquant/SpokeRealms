extends SceneTree
## Headless test: the visible rail matches the physics, and keyboard power works.
## godot --headless --path <project> --script res://tests/test_track.gd

var _failures := 0


func _initialize() -> void:
	_check(TrackLibrary.load_all(false).size() == 6, "6 tracks load")
	var tracks: Array[TrackData] = preload("res://tests/chosen_tracks.gd").load_all()
	for track in tracks:
		_test_track(track)
		_test_rail(track)
		_test_junctions(track)
	_test_grade_limit()
	_test_keyboard_power()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_track(track: TrackData) -> void:
	print("%s: max grade %.2f %%, climb %.1f m" % [
			track.display_name, track.max_grade() * 100.0, track.total_climb()])
	_check(track.max_grade() <= TrackData.MAX_GRADE + 1e-6, "not steeper than 20%")
	_check(absf(track.height(0.0) - track.height(track.length - 1e-6)) < 0.001
			and absf(track.sin_slope(0.0) - track.sin_slope(track.length - 1e-6)) < 0.001,
			"height and slope join up at the start line")
	var maps_found := RoadSurface.TEXTURES.has(track.road_texture)
	for map: String in ["color", "normal", "roughness"]:
		maps_found = maps_found and ResourceLoader.exists(
				"%s/%s/%s.jpg" % [RoadSurface.FOLDER, track.road_texture, map])
	_check(maps_found, "road texture %s is complete" % track.road_texture)
	var slope_error := 0.0
	var steepest_s := 0.0
	for i in 2000:
		var s := track.length * i / 2000.0
		var measured := (track.height(s + 0.01) - track.height(maxf(s - 0.01, 0.0))) \
				/ (s + 0.01 - maxf(s - 0.01, 0.0))
		slope_error = maxf(slope_error, absf(measured - track.sin_slope(s)))
		if track.sin_slope(s) > track.sin_slope(steepest_s):
			steepest_s = s
	_check(slope_error < 1e-4, "slope matches height")

	for power: float in [50.0, 200.0]:
		var bike := BikePhysics.new(track)
		bike.s = steepest_s
		for tick in 120 * 5:
			bike.step(power, 0.0, 1.0 / 120.0)
		_check(bike.v > 0.0 and bike.s > steepest_s + 0.5,
				"starts from rest at the steepest point at %.0f W (%.2f m/s after 5 s)" % [
				power, bike.v])

	var bike := BikePhysics.new(track)
	var top_speed := 0.0
	var ticks := 0
	while bike.s < track.length and ticks < 120 * 7200:
		bike.step(200.0, 0.0, 1.0 / 120.0)
		top_speed = maxf(top_speed, bike.v)
		ticks += 1
	_check(bike.s >= track.length, "lap at 200 W takes %.1f s, top speed %.1f m/s" % [
			ticks / 120.0, top_speed])


## Where two parts of the road meet, one piece with rounded corners takes the place of both.
func _test_junctions(track: TrackData) -> void:
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, track.length < 5000.0)  # everything beside it, unless that takes long
	var road := view.road
	var expected := {"morning_ride": 4, "skyuka_climb": 1}
	_check(road.junctions.size() == expected.get(track.id, 0), "%d junctions" % road.junctions.size())
	var narrowest := INF
	var height_error := 0.0
	var holes := 0
	for junction in road.junctions:
		for part in 2:
			for i in range(junction.from[part] + 1, junction.to[part]):
				var sample := road.wrap_sample(i)
				var at := road.plan_at(sample, 0.0)
				narrowest = minf(narrowest, TrackView.ROAD_HALF_WIDTH - junction.across(at))
				height_error = maxf(height_error, absf(junction.height(at) - road.height_at(sample)))
				for offset: float in [-2.9, -1.5, 1.5, 2.9]:
					holes += int(junction.across(road.plan_at(sample, offset)) > TrackView.ROAD_HALF_WIDTH)
	if not road.junctions.is_empty():
		_check(narrowest > 2.8, "at least %.2f m of asphalt on both sides of the rider" % narrowest)
		_check(holes == 0, "no grass on the road")
		_check(height_error < 0.03, "the asphalt is at the height of the rail (%.3f m off)" % height_error)
		_check(road.junctions.all(func(j: Junction) -> bool: return j.corners > 0), "every one has rounded corners")
		var on_road := 0
		var fences := 0
		for section in view.sections():
			for roadside: Node in section.scenery.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Roadside):
				fences += roadside.fence.size()
				for place: Transform3D in roadside.fence:
					on_road += int(road.visible_distance(Vector2(place.origin.x, place.origin.z)) < TrackView.ROAD_HALF_WIDTH + 0.5)
		_check(on_road == 0, "no fence stands on it, of %d pieces nearby" % fences)
	view.free()


func _test_grade_limit() -> void:
	print("Grades")
	_check(is_equal_approx(TrackData.sin_from_grade(0.2), 0.2 / sqrt(1.04)), "20% is rise / horizontal")
	_check(Units.grade_text(TrackData.sin_from_grade(-0.2)) == "-20.0", "shown as -20.0")
	_check(Units.grade_text(-0.0001) == "+0.0", "never shown as -0.0")
	# Steepest climb the 300 N drive limit can start on, for reference.
	var weight := BikePhysics.MASS * BikePhysics.G
	var grade := 0.0
	while weight * (TrackData.sin_from_grade(grade)
			+ BikePhysics.C_ROLL * sqrt(1.0 - TrackData.sin_from_grade(grade) ** 2)) < BikePhysics.MAX_DRIVE:
		grade += 0.0001
	print("        300 N can start on grades up to %.1f %%" % (grade * 100.0))
	_check(grade > TrackData.MAX_GRADE, "the 20% limit leaves room to start")


func _test_rail(track: TrackData) -> void:
	var view := TrackView.new()
	view.build(track)
	var rail := view.curve
	var baked := rail.get_baked_length()
	_check(absf(baked - track.length) < 0.2, "length %.3f m (expected %.3f)" % [baked, track.length])
	_check(not track.is_loop or rail.get_point_position(0).distance_to(
			rail.get_point_position(rail.point_count - 1)) < 0.001, "loop is closed")
	var height_error := 0.0
	var slope_error := 0.0
	for i in 1000:
		var s := (i + 0.5) / 1000.0 * track.length
		var at := rail.sample_baked(s / track.length * baked, true)
		var ahead := rail.sample_baked((s + 0.5) / track.length * baked, true)
		var behind := rail.sample_baked((s - 0.5) / track.length * baked, true)
		height_error = maxf(height_error, absf(at.y - track.height(s)))
		slope_error = maxf(slope_error,
				absf((ahead.y - behind.y) / ahead.distance_to(behind) - track.sin_slope(s)))
	# The drawn rail is up to 0.1 m short per lap, which shifts heights on slopes.
	_check(height_error < 0.005 + 0.1 * TrackData.sin_from_grade(track.max_grade()), "largest height error %.4f m" % height_error)
	_check(slope_error < 0.001, "largest rail slope error %.5f" % slope_error)
	view.free()


func _test_keyboard_power() -> void:
	print("Keyboard power")
	var source := KeyboardPowerSource.new()
	_check(source.get_power() == 0.0, "starts at 0 W")
	_press(source, KEY_DOWN, 1)
	_check(source.get_power() == 0.0, "does not go below 0 W")
	_press(source, KEY_UP, 3)
	_press(source, KEY_DOWN, 1)
	_check(source.get_power() == 20.0, "changes in 10 W steps")
	_press(source, KEY_UP, 200)
	_check(source.get_power() == 1000.0, "does not go above 1000 W")
	source.free()


func _press(source: KeyboardPowerSource, key: Key, times: int) -> void:
	for i in times:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		source._unhandled_key_input(event)
