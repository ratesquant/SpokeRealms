extends SceneTree
## Headless test of the undersea track: exact length, tube wherever the road is under water, nothing
## inside the tube, everything in the right depth, and the sounds above and below the water.
## godot --headless --path <project> --script res://tests/test_sea.gd

const SPEED := 12.0          # m/s
const DT := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var track: TrackData = load("res://tracks/starfish.tres")
	_test_shape(track)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track, Daylight.DAY_FOG, true)
	var again := TrackView.new()
	again.build(track, Daylight.DAY_FOG, true)
	_test_tube(view)
	for i in view.sections().size():
		var section := view.sections()[i]
		_test_life(track, view, section, again.sections()[i])
	again.free()
	_test_animals(track, view)
	await _test_sounds(track, view)
	_test_light()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_shape(track: TrackData) -> void:
	print("Shape")
	_check(track.length == 5000.0 and track.is_loop, "a loop of exactly 5 km")
	var plan := track.plan()
	var length := 0.0
	var ds := track.length / (plan.size() - 1)
	for i in plan.size() - 1:
		var rise := track.height((i + 1) * ds) - track.height(i * ds)
		length += sqrt(plan[i].distance_squared_to(plan[i + 1]) + rise * rise)
	_check(absf(length - 5000.0) < 1.0 and plan[0].distance_to(plan[-1]) < 0.001, "measured %.2f m, and it closes" % length)
	_check(absf(track.height(0.0) - track.height(5000.0)) < 1e-6 and absf(track.sin_slope(0.0) - track.sin_slope(5000.0)) < 1e-6,
			"no step at the start line")
	_check(track.max_grade() < 0.06, "steepest grade %.1f%%" % (100.0 * track.max_grade()))
	_check(track.height(0.0) > 1.0 and track.height(2500.0) < -32.0, "starts on a beach, deepest point %.1f m" % track.height(2500.0))


func _test_tube(view: TrackView) -> void:
	print("Tube")
	var is_dry := true
	var ends := 0
	for i in view.samples:
		is_dry = is_dry and (view.road.height_at(i) > 0.2 or view.is_in_tube(i))
		ends += int(view.is_in_tube(i) != view.is_in_tube((i + 1) % view.samples))
	_check(is_dry, "wherever the road is lower than the sea")
	_check(ends == 6, "three dives, %d ends" % ends)
	var corners := SeaTube.corners()
	_check(SeaTube.half_width_at(0.0) > 3.7 and is_equal_approx(SeaTube.half_width_at(SeaTube.MIDDLE), SeaTube.HALF_WIDTH)
			and SeaTube.half_width_at(SeaTube.TOP) == 0.0 and is_equal_approx(corners[2].y, SeaTube.TOP), "a regular hexagon around the road")


func _test_life(track: TrackData, view: TrackView, section: TrackSection, other: TrackSection) -> void:
	print("Section %d" % section.number)
	var placed := section.sea_life.placed
	_check(placed == other.sea_life.placed, "same places every time")
	var nearest := INF
	var too_high := 0
	var on_land := 0
	var amount := 0
	for kind: String in placed:
		if kind in ["coral", "rock", "palm", "shaft"]:
			continue
		for place: Transform3D in placed[kind]:
			amount += 1
			on_land += int(place.origin.y > 0.0)
			if kind in SeaLife.CORALS:
				var size := place.basis.get_scale().x
				nearest = minf(nearest, view.road_distance(place.origin) - size * SeaLife._reach(kind))
				too_high += int(place.origin.y + size * SeaLife.mesh_of(kind).get_aabb().end.y > 0.0)
	_check(nearest > SeaTube.HALF_WIDTH, "corals stay outside the tube, nearest %.1f m from the centre line" % nearest)
	_check(on_land == 0 and too_high == 0, "%d corals, plants and starfish under water" % amount)
	var palms: Array = placed.get("palm", [])
	var driest := INF
	var closest := INF
	for palm: Transform3D in palms:
		driest = minf(driest, palm.origin.y)
		closest = minf(closest, view.road_distance(palm.origin))
	_check(driest > 0.7 and closest > 7.0, "%d palms on dry land beside the road" % palms.size())
	if section.number == 1:
		_check(placed["coral"].size() > 300 * track.length / 5000.0, "%d corals in the coral garden" % placed["coral"].size())


## Along the whole way around, each animal stays outside the tube, below the surface and above the ground.
func _test_animals(track: TrackData, view: TrackView) -> void:
	print("Animals")
	for animal in track.sea_animals:
		var sample := animal.at * view.samples
		var at := view.road.plan_at(sample, animal.offset)
		var place := Transform3D(view.facing(sample), Vector3(at.x, view.road.height_at(sample) + animal.above, at.y))
		var half := 0.5 * animal.size * maxf(SeaLife.ANIMALS[animal.kind]["body"], SeaLife.ANIMALS[animal.kind].get("half_span", 0.0))
		var gap := INF
		var highest := -INF
		var lowest := INF
		for i in 64:
			var turn := TAU * i / 64.0
			for out: float in [-0.5, 0.0, 0.5]:
				for up: float in [-0.35, 0.0, 0.35]:
					var spot := place * Vector3(cos(turn) * (animal.radius.x + out * animal.spread), up * animal.spread,
							sin(turn) * (animal.radius.y + out * animal.spread))
					highest = maxf(highest, spot.y)
					lowest = minf(lowest, spot.y - view.on_ground(spot).y)
					var along := view.along_road(spot)
					var over := spot.y - view.road.height_at(along.x)
					gap = minf(gap, maxf(view.road_distance(spot) - SeaTube.half_width_at(over), over - SeaTube.TOP) - half)
		_check(gap > 0.0 and highest < -0.2 and lowest > 0.1,
				"%s at %.0f m: %.1f m from the tube, %.1f m deep, %.1f m above the ground" % [animal.kind, animal.at * track.length, gap, -highest, lowest])


func _test_sounds(track: TrackData, view: TrackView) -> void:
	print("Sounds")
	for sound: String in ["waves", "deep"]:
		_check((load(NatureSound.SEA_FOLDER + sound + ".wav") as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "%s repeats" % sound)
	var nature := NatureSound.new()
	root.add_child(nature)
	nature.setup(view, false)
	var heard: Array[String] = []
	nature.played.connect(func(kind: String, _at: Vector3) -> void: heard.append(kind))
	var is_right := true
	for i in int(track.length / SPEED / DT):
		var sample := i * SPEED * DT / view.sample_length()
		var rider := Transform3D(view.facing(sample), view.surface_at(sample, 1.0))
		nature.follow(rider, sample, SPEED, DT)
		if absf(rider.origin.y + NatureSound.EARS) > NatureSound.SURFACE:
			var is_under := rider.origin.y + NatureSound.EARS < 0.0
			is_right = is_right and (nature._deep.volume_db > -20.0) == is_under and (nature._waves.volume_db > -20.0) != is_under
	_check(is_right, "waves above the water, a hum below it")
	_check(heard.count("ring") == 12 and heard.size() == 12, "a whoosh on both sides at the 6 ends of the tube, nothing else (%d)" % heard.size())
	await process_frame


func _test_light() -> void:
	print("Light")
	_check(Sea.darkness(1.0) == 0.0 and Sea.darkness(-8.0) < 0.2 and Sea.darkness(-33.0) > 0.9, "darker the deeper it is")
