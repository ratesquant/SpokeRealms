extends SceneTree
## Headless test of the undersea tracks: exact length (Starfish), tube wherever the road is under water, nothing
## inside the tube, everything in the right depth, corals in clusters, plants, huts, torches and crabs on
## the beaches, decorations on bare sand, boats in deep water and above the tube, and the sounds above and
## below the water.
## godot --headless --path <project> --script res://tests/test_sea.gd [-- octopus]

const SPEED := 12.0          # m/s
const DT := 1.0 / 60.0
## What differs between the tracks. "reefs": the sections where the corals are counted.
const EXPECTED: Dictionary[String, Dictionary] = {
	"starfish": {"reefs": [1, 8], "leaning_palms": 0, "over_tube": 2, "regattas": 1, "ends": 6, "kinds": 5, "flamingos": 9},
	"octopus": {"reefs": [2, 5, 7, 9], "leaning_palms": 40, "over_tube": 1, "regattas": 0, "ends": 16, "kinds": 7, "sign_crabs": 1, "swimmers": 2},
}

var _failures := 0
var _expected: Dictionary


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var name: String = "starfish" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	var track: TrackData = load("res://tracks/%s.tres" % name)
	_expected = EXPECTED[name]
	if name == "starfish":
		_test_shape(track)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track, Daylight.DAY_FOG, true)
	var again := TrackView.new()
	again.build(track, Daylight.DAY_FOG, true)
	if name == "starfish":
		_test_tube(view)
	for i in view.sections().size():
		var section := view.sections()[i]
		_test_life(track, view, section, again.sections()[i])
	again.free()
	_test_clusters(view)
	_test_beaches(track, view)
	_test_leaning_palms(view)
	_test_crabs(view)
	_test_decorations(track, view)
	_test_sign(track, view)
	_test_octopuses(track)
	_test_flamingos(view)
	_test_animals(track, view)
	_test_boats(track, view)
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
		if kind in ["coral", "rock", "den", "palm", "leaning_palm", "shaft", "plant", "flame", "poles", "crab", "crab_sign", "shell", "pearl"] or kind in SeaLife.PLANTS or kind in SeaProps.KINDS:
			continue
		for place: Transform3D in placed[kind]:
			amount += 1
			on_land += int(place.origin.y > 0.0)
			if kind in SeaLife.CORALS or kind == "kelp":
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


## Counted in squares of 8 m within 20 m of the tube. Spread evenly, the numbers would vary about as
## much as their average; in clusters far more. What they vary on top of that, as a share of the average
## (squared), is the same for many and for few corals: 0 if they are spread evenly.
func _test_clusters(view: TrackView) -> void:
	print("Clusters")
	for number: int in _expected["reefs"]:
		var counts: Dictionary[Vector2i, int] = {}
		var section := view.sections()[number]
		for i in range(section.from_sample, section.to_sample):
			for offset: float in [-20, -16, -12, -8, 8, 12, 16, 20]:
				var ground := view.ground_at(i, offset)
				if ground.y < -2.5:
					counts[Vector2i((Vector2(ground.x, ground.z) / 8.0).floor())] = 0
		for coral: Transform3D in section.sea_life.placed.get("coral", []):
			var square := Vector2i((Vector2(coral.origin.x, coral.origin.z) / 8.0).floor())
			if square in counts:
				counts[square] += 1
		var average := 0.0
		for square in counts:
			average += float(counts[square]) / counts.size()
		var spread := 0.0
		var empty := 0
		for square in counts:
			spread += (counts[square] - average) ** 2 / counts.size()
			empty += int(counts[square] == 0)
		var clustered := (spread - average) / average ** 2
		_check(clustered > 0.5, "section %d: corals in clusters (%.2f), %.1f per square" % [number, clustered, average])
		_check(empty > 0.15 * counts.size() and empty < 0.75 * counts.size(), "bare sand on %d%% of the seabed" % (100.0 * empty / counts.size()))


func _test_beaches(track: TrackData, view: TrackView) -> void:
	print("Beaches")
	var plants := 0
	var torches := 0
	var props := 0
	var lowest_plant := INF
	var nearest_plant := INF
	var nearest_prop := INF
	var torch_range := Vector2(INF, 0.0)
	var in_huts := 0
	var is_lit := true
	var wrong_depth: PackedStringArray = []
	for section in view.sections():
		var placed := section.sea_life.placed
		is_lit = is_lit and placed.get("torch", []).size() == placed.get("flame", []).size()
		for torch: Transform3D in placed.get("torch", []):
			torches += 1
			var away := view.road_distance(torch.origin)
			torch_range = Vector2(minf(torch_range.x, away), maxf(torch_range.y, away))
		for kind: String in SeaLife.PLANTS:
			for place: Transform3D in placed.get(kind, []):
				plants += 1
				lowest_plant = minf(lowest_plant, place.origin.y)
				nearest_plant = minf(nearest_plant, view.road_distance(place.origin) - place.basis.get_scale().x * SeaLife._reach(kind))
				for hut in track.sea_places:
					var middle := view.road.plan_at(hut.at * view.samples, hut.offset)
					in_huts += int(middle.distance_to(Vector2(place.origin.x, place.origin.z)) < 0.9 * SeaProps.KINDS[hut.kind]["space"])
		for kind: String in SeaProps.KINDS:
			if kind in ["torch", "sign_crab"] or kind in SeaProps.DECORATIONS or kind in SeaProps.FLAMINGOS:
				continue
			for place: Transform3D in placed.get(kind, []):
				props += 1
				var box := SeaLife.mesh_of(kind).get_aabb()
				for x: float in [box.position.x, box.end.x]:
					for z: float in [box.position.z, box.end.z]:
						nearest_prop = minf(nearest_prop, view.road_distance(place * Vector3(x, 0, z)))
				var ground := view.on_ground(place.origin).y
				if (kind == "water_bungalow") != (ground < -0.5) or ground < -1.8:
					wrong_depth.append("%s on ground at %.1f m" % [kind, ground])
	_check(plants > 500 and lowest_plant > 0.6, "%d plants on dry land" % plants)
	_check(nearest_plant > 3.9 and in_huts == 0, "nearest leaf %.1f m from the centre line, %d plants in huts" % [nearest_plant, in_huts])
	var expected := track.sea_places.filter(func(place: SeaPlace) -> bool: return place.kind != "sign_crab" and place.kind not in SeaProps.DECORATIONS and place.kind not in SeaProps.FLAMINGOS).size()
	_check(props == expected and nearest_prop > 6.0, "%d huts, umbrellas and the like, nearest corner %.1f m from the centre line" % [props, nearest_prop])
	_check(wrong_depth.is_empty(), "huts on the water in shallow water, everything else on dry land %s" % ", ".join(wrong_depth))
	_check(torches > 60 and is_lit and torch_range.x > 4.0 and torch_range.y < 4.6, "%d burning torches beside the asphalt" % torches)


## At the edge of the water, the crown further down the beach than the foot and never above the road.
func _test_leaning_palms(view: TrackView) -> void:
	var count := 0
	var wrong := 0
	var nearest := INF
	for section in view.sections():
		for palm: Transform3D in section.sea_life.placed.get("leaning_palm", []):
			count += 1
			var crown := palm * Vector3(4.6, 5.4, 0)
			wrong += int(palm.origin.y < 0.0 or palm.origin.y > 1.5 or view.on_ground(crown).y > view.on_ground(palm.origin).y)
			nearest = minf(nearest, view.road_distance(crown) - 2.6 * palm.basis.get_scale().x)
	_check(count >= _expected["leaning_palms"] and wrong == 0, "%d palms bend over the water" % count)
	_check(count == 0 or nearest > SeaTube.HALF_WIDTH, "their leaves stay %.1f m from the centre line" % nearest)


## Where they sit and where they run to when the rider comes.
func _test_crabs(view: TrackView) -> void:
	print("Crabs")
	var crabs := 0
	var shells := 0
	var nearest := INF
	var lowest := INF
	var gap := 0.0
	var facing := 1.0
	for section in view.sections():
		for shell: Transform3D in section.sea_life.placed.get("shell", []):
			shells += 1
			lowest = minf(lowest, shell.origin.y)
		for crab: Transform3D in section.sea_life.placed.get("crab", []):
			crabs += 1
			var along := view.along_road(crab.origin)
			var end := crab.origin + crab.basis.x.normalized() * signf(along.y) * SeaLife.CRAB_RUNS
			nearest = minf(nearest, minf(view.road_distance(crab.origin), view.road_distance(end)))
			lowest = minf(lowest, minf(crab.origin.y, end.y))
			gap = maxf(gap, absf(end.y - view.on_ground(end).y))
			facing = minf(facing, crab.basis.z.normalized().dot(view.facing(along.x).z))
	_check(crabs > 80 and shells > 80 and lowest > 0.2, "%d crabs and %d shells on dry sand" % [crabs, shells])
	_check(nearest > 4.0 and gap < 0.12, "they stay %.1f m from the centre line and on the ground (%.2f m) when they run" % [nearest, gap])
	_check(facing > 0.8, "all of them look at the rider who comes")


func _test_decorations(track: TrackData, view: TrackView) -> void:
	print("Decorations on the seabed")
	var found: Array[String] = []
	var nearest := INF
	var highest := -INF
	var crowded := 0
	for section in view.sections():
		var placed := section.sea_life.placed
		for kind in SeaProps.DECORATIONS:
			for place: Transform3D in placed.get(kind, []):
				found.append(kind)
				var box := SeaLife.mesh_of(kind).get_aabb()
				for i in 8:
					var corner := place * box.get_endpoint(i)
					nearest = minf(nearest, view.road_distance(corner))
					highest = maxf(highest, corner.y)
				var space: float = SeaProps.KINDS[kind]["space"] * place.basis.get_scale().x
				for other: String in ["coral", "kelp", "seagrass", "rock"]:
					for grown: Transform3D in placed.get(other, []):
						crowded += int(other != "rock" and grown.origin.distance_to(place.origin) < 0.9 * space)
		_check(placed.get("pearl", []).size() == placed.get("pearl_shell", []).size(), "section %d: a pearl in every shell" % section.number)
	var expected := track.sea_places.filter(func(place: SeaPlace) -> bool: return place.kind in SeaProps.DECORATIONS).size()
	_check(found.size() == expected and SeaProps.DECORATIONS.filter(func(kind: String) -> bool: return kind in found).size() == _expected["kinds"], "all %d are there" % expected)
	_check(nearest > SeaTube.HALF_WIDTH + 0.8 and highest < 0.0, "%.1f m from the centre line, below the surface" % nearest)
	_check(crowded == 0, "nothing grows through them")
	for section in view.sections():
		var rocks: Array = section.sea_life.placed.get("den", [])
		for kind in SeaProps.OCTOPUSES:
			for octopus: Transform3D in section.sea_life.placed.get(kind, []):
				var is_open := track.sea_places.any(func(place: SeaPlace) -> bool: return place.kind == kind and not place.den \
						and view.road.plan_at(place.at * view.samples, place.offset).distance_to(Vector2(octopus.origin.x, octopus.origin.z)) < 0.5)
				if is_open:
					_check(rocks.all(func(rock: Transform3D) -> bool: return rock.origin.distance_to(octopus.origin) > 8.0), "%s on open sand" % kind)
				else:
					_test_den(view, kind, octopus, rocks)


## The crab that holds up "Good Job!": on dry sand beside the end of the last of the steepest climbs, and
## it looks at the rider who comes.
func _test_sign(track: TrackData, view: TrackView) -> void:
	var count := 0
	for section in view.sections():
		var signs: Array = section.sea_life.placed.get("crab_sign", [])
		for crab: Transform3D in section.sea_life.placed.get("sign_crab", []):
			count += 1
			var along := view.along_road(crab.origin)
			var s: float = along.x * view.sample_length()
			var steepest := 0.0
			for i in 800:
				steepest = maxf(steepest, track.sin_slope(track.length * i / 800.0))
			var climb := 0.0
			for i in 40:
				climb = maxf(climb, track.sin_slope(s - 5.0 * i))
			var later := 0.0
			for i in range(0, int(track.length - s), 5):
				later = maxf(later, track.sin_slope(s + i))
			var half := 0.5 * SeaProps.SIGN.z * crab.basis.get_scale().x
			_check(crab.origin.y > 0.35 and view.road_distance(crab.origin) - half > 4.0 and signs.has(crab), "a crab with its sign on dry sand, %.1f m from the centre line" % view.road_distance(crab.origin))
			_check(crab.basis.z.normalized().dot(view.facing(along.x).z) > 0.9, "it looks at the rider who comes")
			_check(climb > 0.98 * steepest and later < 0.9 * steepest and track.sin_slope(s) < 0.6 * steepest, "after the last big climb")
	_check(count == _expected.get("sign_crabs", 0), "%d crab(s) with a sign" % count)


## They wade: feet on the ground below shallow water, the body well above it, and the beak of those that
## feed close to the surface. One flock, outside the tube, and no bird inside another.
func _test_flamingos(view: TrackView) -> void:
	var birds: Array[Transform3D] = []
	var wrong: PackedStringArray = []
	var nearest := INF
	for section in view.sections():
		for kind: String in SeaProps.FLAMINGOS:
			var necks := 0
			for uv: Vector2 in SeaLife.mesh_of(kind).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]:
				necks += int(uv.x > 0.9)
			for bird: Transform3D in section.sea_life.placed.get(kind, []):
				birds.append(bird)
				nearest = minf(nearest, view.road_distance(bird.origin))
				var depth := -view.on_ground(bird.origin).y
				var beak := 0.32 * bird.basis.get_scale().y - depth  # m above the water
				if depth < 0.02 or depth > 0.5 or necks == 0 or (kind == "flamingo_feeding" and absf(beak) > 0.12):
					wrong.append("%s in %.2f m of water" % [kind, depth])
	var apart := INF
	var across := 0.0
	for a in birds:
		for b in birds:
			if a != b:
				apart = minf(apart, a.origin.distance_to(b.origin))
				across = maxf(across, a.origin.distance_to(b.origin))
	_check(birds.size() == _expected.get("flamingos", 0) and wrong.is_empty(), "%d flamingos in shallow water %s" % [birds.size(), ", ".join(wrong)])
	if not birds.is_empty():
		_check(nearest > 8.0 and apart > 1.5 and across < 16.0, "one flock, %.1f m from the centre line, %.1f m between two birds" % [nearest, apart])


## The shaders need to know the arms, and those that swim point ahead.
func _test_octopuses(track: TrackData) -> void:
	var swimmers := 0
	for animal in track.sea_animals:
		swimmers += animal.count * int(animal.kind.ends_with("_swimming"))
	_check(swimmers == _expected.get("swimmers", 0), "%d octopuses swim" % swimmers)
	for kind: String in SeaProps.OCTOPUSES + (["octopus_swimming", "giant_octopus_swimming"] as Array[String]):
		var arrays := SeaLife.mesh_of(kind).surface_get_arrays(0)
		var on_arms := 0
		var tips: Dictionary[float, bool] = {}
		for uv: Vector2 in arrays[Mesh.ARRAY_TEX_UV2]:
			on_arms += int(uv.x > 0.0)
			if uv.x > 0.98:
				tips[snappedf(uv.y, 0.01)] = true
		_check(tips.size() >= 7 and on_arms > 0.4 * arrays[Mesh.ARRAY_TEX_UV2].size(), "%s has %d arms that move" % [kind, tips.size()])


## The rocks of an octopus: outside the tube, under water, and behind it.
func _test_den(view: TrackView, kind: String, octopus: Transform3D, rocks: Array) -> void:
	var count := 0
	var nearest := INF
	var highest := -INF
	var shapes: Array[int] = [SeaProps.DEN[0]["shape"], SeaProps.DEN[1]["shape"], SeaProps.SLAB]
	for i in rocks.size():
		var rock: Transform3D = rocks[i]
		if rock.origin.distance_to(octopus.origin) > 8.0 or (octopus.affine_inverse() * rock.origin).z > -0.5:
			continue
		count += 1
		var box := BoulderMesh.create(shapes[i % 3]).get_aabb()
		for k in 8:
			nearest = minf(nearest, view.road_distance(rock * box.get_endpoint(k)))
			highest = maxf(highest, (rock * box.get_endpoint(k)).y)
	_check(count == 3 and nearest > SeaTube.HALF_WIDTH + 0.5 and highest < -0.2,
			"%s with %d rocks behind it, %.1f m from the centre line, %.1f m deep" % [kind, count, nearest, -highest])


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


## Every fleet along its whole course.
func _test_boats(track: TrackData, view: TrackView) -> void:
	print("Boats")
	var over_tube := 0
	for fleet in track.sea_fleets:
		var draught := Boats.DRAUGHT * fleet.size
		var place := Boats.place_of(fleet)
		var deep := INF
		var gap := INF
		var hut := INF
		for i in 400:
			var on_course := Boats.way(fleet, i / 400.0)
			var at := place * Vector3(on_course.x, 0, on_course.y)
			deep = minf(deep, -view.on_ground(at).y - draught)
			if view.road_distance(at) < SeaTube.HALF_WIDTH + 2.0 * fleet.size:
				gap = minf(gap, -draught - view.road.height_at(view.along_road(at).x) - SeaTube.TOP)
			for other in track.sea_places:
				hut = minf(hut, view.road.plan_at(other.at * view.samples, other.offset).distance_to(Vector2(at.x, at.z)))
		over_tube += int(gap < INF)
		_check(deep > 0.3 and gap > 0.5 and hut > 15.0, "%d boats at %s: %.1f m below the keel%s" % [fleet.count, fleet.middle.round(), deep,
				"" if gap == INF else ", %.1f m above the tube" % gap])
		var closest := INF  # of two boats
		for i in fleet.count:
			var ahead := fposmod(Boats.start_of(fleet, (i + 1) % fleet.count) - Boats.start_of(fleet, i), 1.0)
			closest = minf(closest, ahead * Boats.length_of(fleet))
		_check(closest > 20.0 * fleet.size, "they keep %.0f m apart" % closest)
	_check(over_tube == _expected["over_tube"], "%d fleets cross the tube" % over_tube)
	_check(track.sea_fleets.filter(func(fleet: SeaFleet) -> bool: return fleet.buoys).size() == _expected["regattas"], "%d regattas around buoys" % _expected["regattas"])
	var fleet := track.sea_fleets[0]
	_check(Boats.way(fleet, 0.0).distance_to(Boats.way(fleet, 0.99999)) < 0.1 and Boats.way(fleet, 0.49999).distance_to(Boats.way(fleet, 0.50001)) < 0.1,
			"the course closes")
	var boats := view.sea.boats
	boats.follow(Vector3(0, -30, 236))
	var seen := boats.get_children().filter(func(group: Node3D) -> bool: return group.visible).size()
	boats.follow(Vector3(0, 5, 236))
	_check(seen < boats.fleets.size() and boats.get_children().all(func(group: Node3D) -> bool: return group.visible),
			"all seen from the islands, only those nearby from the deep (%d)" % seen)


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
	_check(heard.count("ring") == 2 * _expected["ends"] and heard.size() == heard.count("ring"), "a whoosh on both sides at every end of the tube, nothing else (%d)" % heard.size())
	await process_frame


func _test_light() -> void:
	print("Light")
	_check(Sea.darkness(1.0) == 0.0 and Sea.darkness(-8.0) < 0.2 and Sea.darkness(-33.0) > 0.9, "darker the deeper it is")
