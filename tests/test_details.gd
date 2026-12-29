extends SceneTree
## Headless test: lamps, power line, hay, sheep, flowers, stones, leaves, birds and fog
## stay in their places.
## godot --headless --path <project> --script res://tests/test_details.gd

const ROAD_EDGE := 3.0       # m from the centre line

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
	var again := TrackView.new()
	again.build(track, Daylight.DAY_FOG, true)
	# Places along the road are found back.
	var worst := 0.0
	for sample: float in [0.3, 100.7, 333.25, 511.4]:
		if view.road.is_repeated(sample) or view.road.is_narrow(sample):
			continue  # another part of the road can be as near
		for offset: float in [-20.0, 2.0, 8.0]:
			var back := view.along_road(view.surface_at(sample, offset))
			worst = maxf(worst, maxf(absf(back.x - sample) * view.sample_length(), absf(back.y - offset)))
	# In a bend, 20 m to the side, the road is not exactly at a right angle.
	_check(worst < 0.3, "places along the road are right within %.3f m" % worst)

	_check(view.fog.banks.size() == track.fog_banks, "%d fog banks" % track.fog_banks)
	_check(view.fog.thickness(0.0) == 0.0 and view.fog.thickness(track.length - 1.0) == 0.0,
			"no fog at the start line")
	for bank in view.fog.banks:
		_check(is_equal_approx(view.fog.thickness(bank.x), 1.0), "fog at %d m" % bank.x)
	for i in view.sections().size():
		_test_section(track, view, view.sections()[i], again.sections()[i])
	view.free()
	again.free()


func _test_section(track: TrackData, view: TrackView, section: TrackSection, other: TrackSection) -> void:
	if section.count > 1:
		print("  section %d" % section.number)
	# Beside a road that is used twice, things stand only once.
	var is_repeated := view.road.is_repeated(section.from_sample) or view.road.is_repeated(section.to_sample - 1)
	var scenery := section.scenery
	var fields := section.countryside
	var roadside: Roadside = section.find_children("*", "Roadside", true, false)[0]
	var lamps := section.lamps
	_check(_nearest(view, lamps.placed) > ROAD_EDGE + 1.0 or lamps.placed.is_empty(),
			"%d street lamps beside the road" % lamps.placed.size())
	_check(StreetLamps.OFFSET - StreetLamps.ARM > ROAD_EDGE + 0.3, "lamps do not hang over the road")
	_check(not track.evening or lamps.placed.size() > 40 / section.count, "an evening track has lamps all along")
	_check(lamps.placed == other.lamps.placed
			and fields.placed == other.countryside.placed, "same places every time")
	for kind: String in fields.placed:
		var places: Array[Transform3D] = []
		places.assign(fields.placed[kind])
		var blocked := places.filter(func(at: Transform3D) -> bool: return scenery.is_near_house(at.origin))
		_check(blocked.is_empty() and (places.is_empty() or _nearest(view, places) > 8.0),
				"%d x %s in the fields, not at a house" % [places.size(), kind])
	_check(is_repeated or fields.placed["bale"].size() >= section.share(track.hay_bale_count)
			and fields.placed["sheep"].size() >= section.share(track.sheep_count)
			and fields.placed["cow"].size() >= section.share(track.cow_count)
			and (not track.power_line or fields.placed["pole"].size() > 25 / section.count), "the fields are full")
	for kind: String in fields.breeds:
		var is_light: bool = fields.breeds[kind].all(func(breed: String) -> bool:
			return ["standing", "grazing"].all(func(pose: String) -> bool:
				var mesh := Countryside._animal_mesh(breed, pose)
				return mesh.surface_get_array_index_len(0) <= 30000 and mesh.get_aabb().position.y > -0.05))
		_check(fields.breeds[kind].size() == fields.placed[kind].size() and is_light, "every %s has a breed" % kind)
	_check(_nearest(view, roadside.flowers + roadside.stones) > ROAD_EDGE + 0.9
			and (is_repeated or roadside.flowers.size() > 0.9 * section.share(track.flower_count)),
			"%d flowers and %d stones off the road" % [roadside.flowers.size(), roadside.stones.size()])

	if track.falling_leaves > 0.0:
		var leaves := section.leaves
		var lift := 0.0
		for patch in leaves.fallen:
			var at := view.along_road(patch.origin)
			var ground := view.surface_at(at.x, at.y).y
			if absf(at.y) > ROAD_EDGE:  # exact, also inside hairpins
				ground = view.on_ground(patch.origin).y
			lift = maxf(lift, absf(patch.origin.y - ground))
		_check((is_repeated or leaves.fallen.size() > (200 if section.count == 1 else 50) * track.falling_leaves) and lift < 0.1,
				"%d patches of leaves on the ground (within %.3f m)" % [leaves.fallen.size(), lift])
	if not is_repeated:
		_test_birds(track, section)


func _test_birds(track: TrackData, section: TrackSection) -> void:
	var birds := section.birds
	_check(birds.groups.size() >= section.share(track.bird_groups) - (2 if section.count == 1 else 1), "%d groups of birds" % birds.groups.size())
	if birds.groups.is_empty():
		return
	var group := birds.groups[0]
	birds.follow(group + Vector3(Birds.STARTLE + 5.0, 0, 0), 0.1)
	var waited := not birds.has_flown(0)
	birds.follow(group + Vector3(Birds.STARTLE - 1.0, 0, 0), 0.1)
	_check(waited and birds.has_flown(0), "birds fly up only when the rider is close")
	for i in 200:
		birds.follow(group + Vector3(Birds.BACK + 50.0, 0, 0), 0.1)
	_check(not birds.has_flown(0), "birds are back for the next lap")


func _nearest(view: TrackView, places: Array[Transform3D]) -> float:
	var nearest := INF
	for place in places:
		nearest = minf(nearest, absf(view.along_road(place.origin).y))
	return nearest
