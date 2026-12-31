extends SceneTree
## Headless test: realistic trees stay beside the road, with their branches above it.
## godot --headless --path <project> --script res://tests/test_trees.gd

const CLEAR_HEIGHT := 3.3    # m above the road; the highest camera is at 2.6 m
const LANE := 3.0            # m from the centre line

var _failures := 0


func _initialize() -> void:
	_test_meshes()
	for track in preload("res://tests/chosen_tracks.gd").load_on_land():
		if track.roadside_tree_spacing > 0.0:
			_test_track(track)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_meshes() -> void:
	print("Meshes")
	for species in Trees.SPECIES:
		for shape: int in Trees.SPECIES[species]["shapes"]:
			var triangles: Array[int] = []
			for detail in Trees.DETAILS:
				var mesh: ArrayMesh = Trees.tree_mesh(species, shape, detail)
				triangles.append((mesh.surface_get_array_index_len(0)
						+ mesh.surface_get_array_index_len(1)) / 3)
			_check(triangles[0] < 6500 and triangles[1] < 1500 and triangles[2] < 350,
					"%s %d: triangles near, mid, far: %s" % [species, shape, triangles])


func _test_track(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, true)
	var crowns: Dictionary[String, PackedVector3Array] = {}
	for species in Trees.SPECIES:
		for shape: int in Trees.SPECIES[species]["shapes"]:
			crowns["%s %d" % [species, shape]] = _lowest_points(Trees.solid_points(
					Trees.tree_mesh(species, shape, "near")))
	var nearest_trunk := INF
	var lowest := INF
	var overhanging := 0
	var beside := 0
	var amount := 0
	for section in view.sections():
		var trees := section.scenery.trees
		amount += trees.placed.size()
		for i in trees.placed.size():
			var at := trees.placed[i]
			var from_centre := view.road_distance(at.origin)
			nearest_trunk = minf(nearest_trunk, from_centre)
			if from_centre < 10.0:
				beside += 1
			if from_centre > 12.0:
				continue
			var reaches := false
			for vertex in crowns["%s %d" % [trees.species[i], trees.shapes[i]]]:
				var point := at * vertex
				# Most leaves cannot reach the road; measuring only the others saves minutes.
				if from_centre - Vector2(point.x - at.origin.x, point.z - at.origin.z).length() >= LANE:
					continue
				if view.road_distance(point) < LANE:
					reaches = true
					lowest = minf(lowest, point.y - _road_height(view, point))
			if reaches:
				overhanging += 1
	_check(nearest_trunk > TrackView.ROAD_HALF_WIDTH + 1.5,
			"%d trees, nearest trunk %.1f m from the centre line" % [amount, nearest_trunk])
	if Trees.SPECIES[track.roadside_tree]["overhangs"]:
		_check(overhanging > 20, "%d trees reach over the road" % overhanging)
	for zone in track.zones:
		for color in zone.tree_colors:
			_check(color in Trees.BLOSSOMS and Trees.SPECIES[zone.tree_kind].has("leaves"), "%s: trees can be %s" % [zone.title, color])
	var hollies := 0
	for section in view.sections():
		hollies += section.scenery.trees.species.count("holly")
	_check(hollies == track.hollies.size(), "%d hollies in their places" % hollies)
	for kind: String in ["magnolia", "crape_myrtle", "ginkgo", "holly"]:
		var count := 0
		for section in view.sections():
			count += section.scenery.trees.species.count(kind)
		_check(count > 0, "%d x %s: every track has some" % [count, kind])
	_check(beside > 60 * track.length / Units.METERS_PER_MILE, "%d trees within 10 m of the centre line" % beside)
	_check(lowest > CLEAR_HEIGHT, "lowest branch is %.2f m above the road" % lowest)

	var is_same := true
	for section in view.sections():
		var again := Trees.new()
		var scenery := section.scenery
		again.build(track, view, scenery.placed["leafy"],
				scenery.placed["pine"] if track.realistic_pines else [], scenery, section)
		is_same = is_same and again.placed == scenery.trees.placed and again.shapes == scenery.trees.shapes
		again.free()
	_check(is_same, "same trees every time")
	view.free()


## The lowest point in every square of 0.1 m, because only those can be in the way.
func _lowest_points(points: PackedVector3Array) -> PackedVector3Array:
	var lowest: Dictionary[Vector2i, Vector3] = {}
	for point in points:
		var square := Vector2i(floori(point.x * 10.0), floori(point.z * 10.0))
		if square not in lowest or point.y < lowest[square].y:
			lowest[square] = point
	return PackedVector3Array(lowest.values())


## Road height at the place on the road that is nearest to the point.
func _road_height(view: TrackView, point: Vector3) -> float:
	return view.road.height_at(view.along_road(point).x)
