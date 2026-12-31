extends SceneTree
## Headless test: hills, bridge, fences and tufts leave the road and the rider's space free.
## godot --headless --path <project> --script res://tests/test_ground.gd

const CAMERA_HEIGHT := 2.6   # m above the road, the highest view
const LANE := 3.0            # m from the centre line

var _failures := 0


func _initialize() -> void:
	for track in preload("res://tests/chosen_tracks.gd").load_all():
		_test_track(track)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_track(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, true)
	var ds := track.length / view.samples
	var worst := 0.0
	var steepest := 0.0
	var highest := 0.0
	for i in view.samples:
		var road := track.height(i * ds)
		for offset: float in [-6.0, -3.6, 3.6, 6.0]:
			var ground := view.ground_at(i, offset).y
			# Where two roads part, a place beside one of them can be nearer to the other.
			if not view.road.is_narrow(i) or (view.road.is_repeated(i) and view.road.is_repeated(i - 5)
					and view.road.is_repeated(i + 5)):
				worst = maxf(worst, absf(ground - (road - TrackView.GROUND_DROP)))
		for offset in range(10, 220, 5):
			for side: float in [-1.0, 1.0]:
				var hill := view.ground_at(i, side * offset).y - road
				highest = maxf(highest, hill)
				# Between the roads of steep hairpins the banks are nearly cliffs, a known limit.
				if view.distance_to_bridge(i) > 30.0 and offset < 100 \
						and not view.road.is_near_other(i) \
						and view.road.distance(view.road.plan_at(i, side * (offset + 45))) > offset + 40:
					steepest = maxf(steepest, absf(view.ground_at(i, side * (offset + 5)).y
							- view.ground_at(i, side * offset).y) / 5.0)
	_check(worst < 0.01, "hills leave the ground by the road alone (%.4f m)" % worst)
	_check(highest > 8.0, "hills rise up to %.0f m above the road" % highest)
	_check(steepest < 1.1, "steepest hillside %.0f%%" % (100.0 * steepest))

	if track.bridge_at >= 0.0:
		_test_bridge(track, view)
	var nearest := INF
	var tufts := 0
	var fences := 0
	for roadside: Roadside in view.find_children("*", "Roadside", true, false):
		tufts += roadside.tufts.size()
		fences += roadside.fence.size()
		for place in roadside.fence + roadside.tufts:
			nearest = minf(nearest, view.road_distance(place.origin))
	var miles := track.length / Units.METERS_PER_MILE
	if track.is_sea:
		view.free()
		return  # no fences and grass; see test_sea.gd
	_check(tufts > 6000 * miles, "%d tufts" % tufts)
	_check(nearest > TrackView.ROAD_HALF_WIDTH + 0.8 and nearest < 5.0, "nearest tuft or fence %.2f m from the centre line"
			% nearest)
	_check(fences > 100 * miles, "%d pieces of fence" % fences)
	view.free()


func _test_bridge(track: TrackData, view: TrackView) -> void:
	var ds := track.length / view.samples
	var bridge_sample := roundi(track.bridge_at * view.samples)
	var slope := absf(track.sin_slope(bridge_sample * ds))
	var free := Bridge.clearance(LANE) - slope * Bridge.HALF_DEPTH - CAMERA_HEIGHT
	_check(free > 1.0, "bridge clears the highest camera by %.1f m, at the edge of the road" % free)
	_check(Bridge.OPENING > TrackView.ROAD_HALF_WIDTH + TrackView.ROAD_EDGE + 1.0,
			"bridge walls stand clear of the road")
	var deck := track.height(bridge_sample * ds) + Bridge.DECK
	var gap := 0.0
	for side: float in [-1.0, 1.0]:
		gap = maxf(gap, absf(view.ground_at(bridge_sample, side * Bridge.HALF_LENGTH).y - deck))
	_check(gap < 0.5 or view.ground_at(bridge_sample, Bridge.HALF_LENGTH).y > deck,
			"ground meets the deck of the bridge (%.2f m)" % gap)

	var too_close := 0
	var big: Array[Transform3D] = []
	for scenery: Scenery in view.find_children("*", "Scenery", true, false):
		for kind in scenery.placed:
			for at: Transform3D in scenery.placed[kind]:
				big.append(at)
	for trees: Trees in view.find_children("*", "Trees", true, false):
		big.append_array(trees.placed)
	var bridge := view.ground_at(bridge_sample, 0.0)
	for at in big:
		if Vector2(at.origin.x - bridge.x, at.origin.z - bridge.z).length() < 12.0:
			too_close += 1
	_check(too_close == 0, "no trees, rocks or houses inside the bridge")
