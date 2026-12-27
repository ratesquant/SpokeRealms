extends SceneTree
## Headless test: hills, bridge, fences and tufts leave the road and the rider's space free.
## godot --headless --path <project> --script res://tests/test_ground.gd

const CAMERA_HEIGHT := 2.6   # m above the road, the highest view
const LANE := 3.0            # m from the centre line

var _failures := 0


func _initialize() -> void:
	for track in TrackLibrary.load_all():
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
	view.build(track)
	var ds := track.length / TrackView.SAMPLES
	var worst := 0.0
	var steepest := 0.0
	var highest := 0.0
	for i in TrackView.SAMPLES:
		var road := track.height(i * ds)
		for offset: float in [-6.0, -3.6, 3.6, 6.0]:
			var ground := view.ground_point(i, offset).y
			worst = maxf(worst, absf(ground - (road - TrackView.GROUND_DROP)))
		for offset in range(10, 220, 5):
			for side: float in [-1.0, 1.0]:
				var hill := view.ground_point(i, side * offset).y - road
				highest = maxf(highest, hill)
				if view.distance_to_bridge(i) > 30.0 and offset < 100:
					steepest = maxf(steepest, absf(view.ground_point(i, side * (offset + 5)).y
							- view.ground_point(i, side * offset).y) / 5.0)
	_check(worst < 0.01, "hills leave the ground by the road alone (%.4f m)" % worst)
	_check(highest > 8.0, "hills rise up to %.0f m above the road" % highest)
	_check(steepest < 0.9, "steepest hillside %.0f%%" % (100.0 * steepest))

	var bridge_sample := roundi(track.bridge_at * TrackView.SAMPLES)
	var slope := absf(track.sin_slope(bridge_sample * ds))
	var free := Bridge.clearance(LANE) - slope * Bridge.HALF_DEPTH - CAMERA_HEIGHT
	_check(free > 1.0, "bridge clears the highest camera by %.1f m, at the edge of the road" % free)
	_check(Bridge.OPENING > TrackView.ROAD_HALF_WIDTH + TrackView.ROAD_EDGE + 1.0,
			"bridge walls stand clear of the road")
	var deck := track.height(bridge_sample * ds) + Bridge.DECK
	var gap := 0.0
	for side: float in [-1.0, 1.0]:
		gap = maxf(gap, absf(view.ground_point(bridge_sample, side * Bridge.HALF_LENGTH).y - deck))
	_check(gap < 0.5 or view.ground_point(bridge_sample, Bridge.HALF_LENGTH).y > deck,
			"ground meets the deck of the bridge (%.2f m)" % gap)

	var roadside: Roadside = view.find_children("*", "Roadside", true, false)[0]
	var nearest := INF
	for place in roadside.fence + roadside.tufts:
		nearest = minf(nearest, absf(Vector2(place.origin.x, place.origin.z).length() - view.radius))
	_check(roadside.tufts.size() > 6000, "%d tufts" % roadside.tufts.size())
	_check(nearest > TrackView.ROAD_HALF_WIDTH + 0.8 and nearest < 5.0, "nearest tuft or fence %.2f m from the centre line"
			% nearest)
	_check(roadside.fence.size() > 100, "%d pieces of fence" % roadside.fence.size())
	var too_close := 0
	var big: Array[Transform3D] = []
	for scenery: Scenery in view.find_children("*", "Scenery", true, false):
		for kind in scenery.placed:
			for at: Transform3D in scenery.placed[kind]:
				big.append(at)
	for trees: Trees in view.find_children("*", "Trees", true, false):
		big.append_array(trees.placed)
	var bridge := view.ground_point(bridge_sample, 0.0)
	for at in big:
		if Vector2(at.origin.x - bridge.x, at.origin.z - bridge.z).length() < 12.0:
			too_close += 1
	_check(too_close == 0, "no trees, rocks or houses inside the bridge")
	view.free()
