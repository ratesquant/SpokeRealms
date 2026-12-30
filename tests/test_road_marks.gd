extends SceneTree
## Headless test: marks on the asphalt lie flat inside the lanes, the chalk message is near the
## end of the climb and is seen once per ride, and balloons fly away from the road.
## godot --headless --path <project> --script res://tests/test_road_marks.gd

# Its own folder, because this test can run for several tracks at the same time.
var _folder := "user://test_road_marks_%d" % OS.get_process_id()
const ROAD_HALF := 3.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	_test_messages()
	for track in preload("res://tests/chosen_tracks.gd").load_all():
		_test_track(track)
	await _test_ride()
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_messages() -> void:
	print("Messages")
	for message in ChalkMessage.MESSAGES:
		_check(ResourceLoader.exists("%s/chalk_%s.png" % [ChalkMessage.FOLDER, message["name"]]), "picture of " + message["name"])
	var path := _folder + "/settings.json"
	var climb: TrackData = load("res://tracks/climb_mile.tres")
	var flat: TrackData = load("res://tracks/flat_mile.tres")
	var seen: Array[String] = []
	for i in ChalkMessage.MESSAGES.size():
		seen.append(ChalkMessage.next(GameSettings.new(path), climb))  # read again, like after a restart
	var unique := {}
	for name in seen:
		unique[name] = true
	_check(unique.size() == ChalkMessage.MESSAGES.size(), "every message has its turn, also after a restart")
	_check(ChalkMessage.next(GameSettings.new(path), climb) == seen[0], "then the first one again")
	var fits := true
	for i in 10:
		var name := ChalkMessage.next(GameSettings.new(path), flat)
		fits = fits and ChalkMessage.MESSAGES.any(func(message: Dictionary) -> bool:
			return message["name"] == name and not message["climb"])
	_check(fits, "no message about climbing on a flat track")


func _test_track(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, true)
	var again := TrackView.new()
	again.build(track, Daylight.DAY_FOG, true)
	var step := view.sample_length()

	var count := 0
	var in_lane := true
	var is_clear := true
	var is_same := true
	var lift := Vector2(INF, -INF)
	for section in view.sections():
		is_same = is_same and section.marks.placed == again.sections()[section.number].marks.placed
		for mark in section.marks.placed:
			count += 1
			var half: float = mark["size"].x / 2.0
			in_lane = in_lane and absf(mark["offset"]) - half > 0.05 and absf(mark["offset"]) + half < ROAD_HALF - 0.3
			for i in range(int(mark["sample"]), ceili(mark["sample"] + mark["size"].y / step) + 1):
				is_clear = is_clear and not view.road.is_joined(i) and not view.road.is_repeated(i) and view.distance_to_bridge(i) > 5.0
			is_clear = is_clear and mark["sample"] * step > 20.0 and absf(mark["sample"] - view.message_at) * step > 13.0
		if section.marks.mesh != null:
			lift = _lift(view, section.marks.mesh, lift)
	var wanted := track.length / track.road_mark_spacing
	_check(count > 0.45 * wanted and count <= wanted + view.sections().size(), "%d marks on %.1f km" % [count, track.length / 1000.0])
	_check(in_lane, "every mark is inside its lane, clear of the lines")
	_check(is_clear, "none at a junction, the bridge, the start line or the message")
	_check(is_same, "same places every time")
	_check(lift.x > 0.0 and lift.y < 0.012, "they lie on the asphalt (%.1f to %.1f mm above it)" % [lift.x * 1000.0, lift.y * 1000.0])

	var climb := ChalkMessage.climb_of(track)
	_check(view.message_at >= 0.0, "there is room for a message, at %.0f m" % (view.message_at * step))
	if climb["height"] >= ChalkMessage.LEAST_CLIMB:
		var s := view.message_at * step
		var top := -INF
		var after := 0.0
		# The top of the climb is ahead, and not far.
		for i in 1200:
			var there := s + i * 1.0
			if not track.is_loop and there > track.length:
				break
			var height := track.height(fmod(there, track.length))
			if height > top:
				top = height
				after = i
		var left := top - track.height(s)
		_check(left > 0.0 and left < ChalkMessage.NEAR_TOP + 12.0, "%.1f m of the %.0f m climb are left there, %.0f m of road" % [left, climb["height"], after])
	for message in ChalkMessage.MESSAGES:
		var chalk := ChalkMessage.new()
		chalk.build(track, view, message["name"])
		var height := _lift(view, chalk.mesh, Vector2(INF, -INF))
		var fits := RoadMarks.is_place(track, view, chalk.sample, chalk.length)
		if height.x <= 0.0 or height.y > 0.012 or not fits:
			_check(false, "%s fits there (%.1f to %.1f mm)" % [message["name"], height.x * 1000.0, height.y * 1000.0])
		chalk.free()

	var balloons := view.balloons
	var nearest := INF
	var lowest := INF
	for at in balloons.placed:
		nearest = minf(nearest, view.road_distance(at))
		lowest = minf(lowest, at.y - view.terrain.height(Vector2(at.x, at.z)))
	_check(balloons.placed.size() > 0.6 * track.length / track.balloon_spacing, "%d balloons" % balloons.placed.size())
	_check(nearest - Balloons.DRIFT > 100.0 and lowest > 25.0, "at least %.0f m from the road and %.0f m above the ground" % [nearest, lowest])
	_check(balloons.placed == again.balloons.placed, "the same balloons every time")
	view.free()
	again.free()


## Smallest (x) and largest (y) height above the triangles of the asphalt, built like TrackView does.
func _lift(view: TrackView, mesh: Mesh, lift: Vector2) -> Vector2:
	const EDGE := TrackView.ROAD_HALF_WIDTH + TrackView.ROAD_EDGE
	for point: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var from := point + Vector3.UP
		var road := NAN
		var middle := floori(view.along_road(point).x)
		for i: int in [middle, middle - 1, middle + 1]:
			for side: float in [-EDGE, 0.0]:
				var corners: Array[Vector3] = []
				for corner: Array in [[i, side], [i + 1, side], [i + 1, side + EDGE], [i, side + EDGE]]:
					var at := view.road.plan_at(corner[0], corner[1])
					corners.append(Vector3(at.x, view.road.height_at(corner[0]), at.y))
				for k: int in [1, 2]:
					var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3.DOWN, corners[0], corners[k], corners[k + 1])
					if hit != null and is_nan(road):
						road = hit.y
		if is_nan(road):
			return Vector2(-INF, INF)  # not on the road at all
		lift = Vector2(minf(lift.x, point.y - road), maxf(lift.y, point.y - road))
	return lift


## The message is there on the first lap only.
func _test_ride() -> void:
	print("One message per ride")
	var ride: Node = load("res://scenes/ride.tscn").instantiate()
	ride.track = load("res://tracks/climb_mile.tres")
	ride.storage = RideStorage.new(_folder)
	ride.settings = GameSettings.new(_folder + "/settings.json")
	ride.chalk_message = "you_can_do_it"
	root.add_child(ride)
	ride._saved = true
	ride.set_physics_process(false)
	var view: TrackView = ride._track_view
	var at := view.message_at * view.sample_length()
	var there: Array[bool] = []
	for s: float in [0.0, at - 5.0, at + 5.0, at + 60.0, ride.track.length + at - 5.0]:
		ride.physics.s = s
		ride._previous_s = s
		await process_frame
		await process_frame
		there.append(not view.find_children("*", "ChalkMessage", false, false).is_empty())
	_check(there == [true, true, true, false, false], "it is gone after the rider has passed, also on the next lap")
	ride.free()
