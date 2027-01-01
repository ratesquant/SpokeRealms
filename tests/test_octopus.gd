extends SceneTree
## Headless test of the track Octopus: exact length, eight dives with the chosen grades and depths, room
## between the tunnels, a tube in every dive, a dry island, and a volcano that is clear of the road and
## goes into the ground all around.
## godot --headless --path <project> --script res://tests/test_octopus.gd

const GRADES: Array[float] = [3, 4, 6, 8, 8, 6, 4, 3]  # %
const DEPTHS: Array[float] = [4.1, 7.1, 14.4, 23.5, 23.5, 14.4, 7.1, 4.1]  # m, calculated outside the game

var _failures := 0


func _initialize() -> void:
	var track: OctopusTrack = load("res://tracks/octopus.tres")
	_test_shape(track)
	_test_dives(track)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track)
	_test_island(track, view)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_shape(track: OctopusTrack) -> void:
	print("Shape")
	var plan := track.plan()
	var count := plan.size() - 1
	var ds := track.length / count
	var length := 0.0
	var longest := 0.0
	for i in count:
		var step := sqrt(plan[i].distance_squared_to(plan[i + 1]) + (track.height((i + 1) * ds) - track.height(i * ds)) ** 2)
		length += step
		longest = maxf(longest, step)
	_check(track.is_loop and absf(length - 4.0 * Units.METERS_PER_MILE) < 1.0, "a loop of 4 miles, measured %.1f m" % length)
	_check(longest < 1.001 * ds, "no jump, also not at the start line")
	var nearest := INF
	var reach := roundi(120.0 / ds)
	for i in range(0, count, 3):
		for k in range(i + reach, mini(count, i + count - reach), 3):
			nearest = minf(nearest, plan[i].distance_to(plan[k]))
	_check(nearest > 25.0, "two parts of the road come as near as %.0f m" % nearest)


func _test_dives(track: OctopusTrack) -> void:
	print("Dives")
	_check(track.tentacles.size() == 8, "eight tentacles")
	for i in 8:
		var from := track._starts[i]
		var to := track._starts[i + 1]
		var steepest := 0.0
		var lowest := INF
		for k in 401:
			var s := lerpf(from, to, k / 400.0)
			steepest = maxf(steepest, absf(track.sin_slope(s)))
			lowest = minf(lowest, track.height(s))
		_check(absf(100.0 * TrackData.grade_from_sin(steepest) - GRADES[i]) < 0.01 and absf(lowest + DEPTHS[i]) < 0.1
				and is_equal_approx(track.height(from), track.beach) and absf(track.sin_slope(from)) < 1e-6,
				"%d: %.0f m long, %.1f%%, %.1f m deep, level on the beach" % [i + 1, to - from, 100.0 * TrackData.grade_from_sin(steepest), -lowest])


func _test_island(track: OctopusTrack, view: TrackView) -> void:
	print("Island")
	var ends := 0
	var is_dry := true
	for i in view.samples:
		is_dry = is_dry and (view.road.height_at(i) > 0.2 or view.is_in_tube(i))
		ends += int(view.is_in_tube(i) != view.is_in_tube((i + 1) % view.samples))
	_check(is_dry and ends == 16, "a tube in every dive, %d ends" % ends)
	_check(view.road.junctions.is_empty(), "no junctions")
	var found := view.find_children("*", "Volcano", true, false)
	_check(found.size() == 1, "one volcano")
	var volcano: Volcano = found[0]
	var from_road := INF
	var lowest := INF
	var gap := INF
	for k in 90:
		var toward := Vector2.from_angle(TAU * k / 90.0)
		from_road = minf(from_road, view.road.distance(toward * 1.1 * track.volcano_radius))
		gap = minf(gap, view.terrain.height(toward * 1.1 * track.volcano_radius) - volcano.height_at(toward * 1.1 * track.volcano_radius))
		for out: float in [0.0, 60.0, 130.0, track._radius - 10.0]:
			lowest = minf(lowest, view.terrain.height(toward * out))
	_check(from_road > 15.0, "its edge stays %.0f m away from the road" % from_road)
	_check(gap > 0.5, "its edge is at least %.1f m in the ground" % gap)
	_check(lowest > 1.0, "the island inside the road is dry, lowest place %.1f m" % lowest)
	var highest := volcano.get_aabb().end.y
	_check(highest > 75.0 and volcano.height_at(Vector2(0.1, 0)) < highest - 10.0, "%.0f m high, with a crater" % highest)
	view.sea.follow(Vector3(0, 3, 300))
	var is_seen := volcano.visible
	view.sea.follow(Vector3(0, -12, 300))
	_check(is_seen and not volcano.visible, "seen from the beach, not from the deep")
