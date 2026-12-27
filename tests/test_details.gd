extends SceneTree
## Headless test: lamps, power line, hay, sheep, flowers, stones, leaves, birds and fog
## stay in their places.
## godot --headless --path <project> --script res://tests/test_details.gd

const ROAD_EDGE := 3.0       # m from the centre line

var _failures := 0


func _initialize() -> void:
	for track in TrackLibrary.load_all(false):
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
	var again := TrackView.new()
	again.build(track)
	var scenery: Scenery = _find(view, "Scenery")
	var fields: Countryside = _find(view, "Countryside")
	var roadside: Roadside = _find(view, "Roadside")
	var lamps: StreetLamps = _find(view, "StreetLamps")

	# Places along the road are found back.
	var worst := 0.0
	for sample: float in [0.3, 100.7, 333.25, 511.4]:
		for offset: float in [-20.0, 2.0, 8.0]:
			var back := view.along_road(view.surface_at(sample, offset))
			worst = maxf(worst, maxf(absf(back.x - sample) * view.sample_length(), absf(back.y - offset)))
	_check(worst < 0.1, "places along the road are right within %.3f m" % worst)

	_check(_nearest(view, lamps.placed) > ROAD_EDGE + 1.0 or lamps.placed.is_empty(),
			"%d street lamps beside the road" % lamps.placed.size())
	_check(StreetLamps.OFFSET - StreetLamps.ARM > ROAD_EDGE + 0.3, "lamps do not hang over the road")
	_check(not track.evening or lamps.placed.size() > 40, "an evening track has lamps all along")
	_check(lamps.placed == _find(again, "StreetLamps").placed
			and fields.placed == _find(again, "Countryside").placed, "same places every time")
	for kind: String in fields.placed:
		var places: Array[Transform3D] = []
		places.assign(fields.placed[kind])
		var blocked := places.filter(func(at: Transform3D) -> bool: return scenery.is_near_house(at.origin))
		_check(blocked.is_empty() and (places.is_empty() or _nearest(view, places) > 8.0),
				"%d x %s in the fields, not at a house" % [places.size(), kind])
	_check(fields.placed["bale"].size() >= track.hay_bale_count
			and fields.placed["sheep"].size() >= track.sheep_count
			and fields.placed["cow"].size() >= track.cow_count
			and (not track.power_line or fields.placed["pole"].size() > 25), "the fields are full")
	_check(_nearest(view, roadside.flowers + roadside.stones) > ROAD_EDGE + 0.9
			and roadside.flowers.size() > 0.9 * track.flower_count,
			"%d flowers and %d stones off the road" % [roadside.flowers.size(), roadside.stones.size()])

	if track.falling_leaves > 0.0:
		var leaves: AutumnLeaves = _find(view, "AutumnLeaves")
		var lift := 0.0
		for patch in leaves.fallen:
			var at := view.along_road(patch.origin)
			lift = maxf(lift, absf(patch.origin.y - view.surface_at(at.x, at.y).y))
		_check(leaves.fallen.size() > 200 and lift < 0.08,
				"%d patches of leaves on the ground (within %.3f m)" % [leaves.fallen.size(), lift])

	_check(view.fog.banks.size() == track.fog_banks, "%d fog banks" % track.fog_banks)
	_check(view.fog.thickness(0.0) == 0.0 and view.fog.thickness(track.length - 1.0) == 0.0,
			"no fog at the start line")
	for bank in view.fog.banks:
		_check(is_equal_approx(view.fog.thickness(bank.x), 1.0), "fog at %d m" % bank.x)
	_test_birds(track, view)
	view.free()
	again.free()


func _test_birds(track: TrackData, view: TrackView) -> void:
	var birds: Birds = _find(view, "Birds")
	_check(birds.groups.size() >= track.bird_groups - 2, "%d groups of birds" % birds.groups.size())
	var group := birds.groups[0]
	birds.follow(group + Vector3(Birds.STARTLE + 5.0, 0, 0), 0.1)
	var waited := not birds.has_flown(0)
	birds.follow(group + Vector3(Birds.STARTLE - 1.0, 0, 0), 0.1)
	_check(waited and birds.has_flown(0), "birds fly up only when the rider is close")
	for i in 200:
		birds.follow(group + Vector3(Birds.BACK + 50.0, 0, 0), 0.1)
	_check(not birds.has_flown(0), "birds are back for the next lap")


func _find(view: TrackView, kind: String) -> Node:
	return view.find_children("*", kind, true, false)[0]


func _nearest(view: TrackView, places: Array[Transform3D]) -> float:
	var nearest := INF
	for place in places:
		nearest = minf(nearest, absf(view.along_road(place.origin).y))
	return nearest
