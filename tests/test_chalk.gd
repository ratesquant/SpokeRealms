extends SceneTree
## Headless test: small chalk drawings lie flat inside a lane, about two per mile, and take turns;
## the chalk message is near the end of the climb and is seen once per ride; balloons fly away
## from the road.
## godot --headless --path <project> --script res://tests/test_chalk.gd

# Its own folder, because this test can run for several tracks at the same time.
var _folder := "user://test_chalk_%d" % OS.get_process_id()
const ROAD_HALF := 3.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	_test_messages()
	for track in preload("res://tests/chosen_tracks.gd").load_all():
		if track.chalk_spacing > 0.0 or track.balloon_spacing > 0.0:  # a track without decoration is allowed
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
		_check(ResourceLoader.exists("%s/%s.png" % [RoadChalk.FOLDER, message["name"]]), "picture of " + message["name"])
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

	var drawings := ChalkDrawings.new()
	drawings.build(track, view, 0)
	var places := drawings.places
	var miles := track.length / Units.METERS_PER_MILE
	_check(places.size() >= 1 and places.size() <= 2.0 * miles + 0.01 and places.size() >= floori(1.6 * miles),
			"%d drawings on %.1f miles" % [places.size(), miles])
	var least := INF
	var from_message := INF
	var is_free := true
	for i in places.size():
		if places.size() > 1:
			least = minf(least, fposmod(places[(i + 1) % places.size()] - places[i], view.samples) * step)
		var away := absf(places[i] - view.message_at) * step
		from_message = minf(from_message, minf(away, track.length - away))
		is_free = is_free and RoadChalk.is_place(track, view, places[i], ChalkDrawings.LENGTH)
	_check(least > 450.0 and from_message > 200.0, "at least %.0f m apart and %.0f m from the message" % [least, from_message])
	_check(is_free, "none at a junction, the bridge or the start line")
	var half := ChalkDrawings.WIDTH / 2.0
	_check(absf(ChalkDrawings.OFFSET) - half > 0.1 and absf(ChalkDrawings.OFFSET) + half < ROAD_HALF - 0.3, "inside the lane, clear of the lines")
	var lift := Vector2(INF, -INF)
	for place in places:
		lift = _lift(view, RoadChalk.lay(view, place, ChalkDrawings.OFFSET, Vector2(ChalkDrawings.WIDTH, ChalkDrawings.LENGTH)), lift)
	_check(lift.x > 0.0 and lift.y < 0.012, "they lie on the asphalt (%.1f to %.1f mm above it)" % [lift.x * 1000.0, lift.y * 1000.0])
	_test_turns(track, view, drawings)
	var same := ChalkDrawings.new()
	same.build(track, again, 5)
	_check(same.places == places, "same places every time")
	same.free()
	drawings.free()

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
		var fits := RoadChalk.is_place(track, view, chalk.sample, chalk.length)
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
	_test_rainbow(track, view)
	view.free()
	again.free()


func _test_rainbow(track: TrackData, view: TrackView) -> void:
	var step := view.sample_length()
	var rainbow := view.rainbow
	_check(track.rainbow_at >= 0.0 and rainbow.mesh != null, "a rainbow %.0f m from the road at %.0f m" % [track.rainbow_distance, rainbow.at_sample * step])
	_check(rainbow.strength_at(rainbow.at_sample) > 0.99, "seen best there")
	var seen := 0.0
	var nearest := INF
	var ahead := 0.0
	var middle := Vector2(rainbow.position.x, rainbow.position.z)
	for i in view.samples:
		if rainbow.strength_at(i) <= 0.0:
			continue
		seen += step
		var to_it := middle - view.road.plan_at(i, 0.0)
		nearest = minf(nearest, to_it.length())
		var forward := view.road.forward(i)
		if absf(Vector2(forward.x, forward.z).angle_to(to_it)) < 0.7:
			ahead += step
	_check(seen > 300.0 and seen < 460.0, "on %.0f m of the lap, for %.0f m of them ahead of the rider" % [seen, ahead])
	_check(ahead > 90.0, "long enough ahead")
	_check(nearest > 0.35 * track.rainbow_distance, "never nearer than %.0f m" % nearest)
	var direction := view.road.forward(rainbow.at_sample)
	_check(direction.dot(Daylight.to_sun(track) * Vector3(1, 0, 1)) < 0.0, "away from the sun")
	_check(not Rainbow.is_hidden_by_bridge(view, rainbow.at_sample), "not behind the bridge")
	var found := Rainbow.find_place(view, Daylight.to_sun(track))
	_check(found >= 0.0 and found < 1.0, "a new track would get one at %.0f m" % (found * track.length))


## Rides 20 laps, or as many as show every drawing: each is seen in time, and they take turns.
func _test_turns(track: TrackData, view: TrackView, drawings: ChalkDrawings) -> void:
	var step := view.sample_length()
	var seen: Array[Rect2] = []
	var in_time := true
	var gone := true
	for lap in ceili(float(ChalkDrawings.NAMES.size()) / drawings.places.size()):
		for place in drawings.places:
			var at := lap * track.length + place * step
			drawings.follow(at - 60.0)
			in_time = in_time and drawings.mesh != null
			seen.append(_picture_of(drawings.mesh))
			drawings.follow(at + 2.0)
			in_time = in_time and _picture_of(drawings.mesh) == seen[-1]
			drawings.follow(at + 60.0)
			gone = gone and drawings.mesh == null
	_check(in_time and gone, "each is there before the rider comes, and gone afterwards")
	var unique := {}
	for i in ChalkDrawings.NAMES.size():
		unique[seen[i]] = true
	_check(unique.size() == ChalkDrawings.NAMES.size(), "all %d are seen before one comes back" % unique.size())
	_check(drawings.next() == seen.size() % ChalkDrawings.NAMES.size(), "the next ride goes on with the next drawing")


func _picture_of(mesh: Mesh) -> Rect2:
	var uvs: PackedVector2Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] if mesh != null else PackedVector2Array([Vector2.ZERO])
	var area := Rect2(uvs[0], Vector2.ZERO)
	for uv in uvs:
		area = area.expand(uv)
	return Rect2(area.position.snappedf(0.001), area.size.snappedf(0.001))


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
	print("In a ride")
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
	ride._saved = false
	ride.stats.distance = 100.0
	ride._save_ride()
	_check(GameSettings.new(_folder + "/settings.json").next_drawing == ride._drawings.next() and ride._drawings.next() > 0,
			"the number of the next drawing is saved with the ride")
	ride.free()
