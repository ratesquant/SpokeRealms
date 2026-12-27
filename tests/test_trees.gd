extends SceneTree
## Headless test: realistic trees stay beside the road, with their branches above it.
## godot --headless --path <project> --script res://tests/test_trees.gd

const CLEAR_HEIGHT := 3.3    # m above the road; the highest camera is at 2.6 m
const LANE := 3.0            # m from the centre line

var _failures := 0


func _initialize() -> void:
	_test_meshes()
	for track in TrackLibrary.load_all():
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
	view.build(track)
	var trees: Trees = view.find_children("*", "Trees", true, false)[0]
	var crowns: Dictionary[String, PackedVector3Array] = {}
	for species in Trees.SPECIES:
		for shape: int in Trees.SPECIES[species]["shapes"]:
			crowns["%s %d" % [species, shape]] = Trees.solid_points(
					Trees.tree_mesh(species, shape, "near"))
	var nearest_trunk := INF
	var lowest := INF
	var overhanging := 0
	for i in trees.placed.size():
		var at := trees.placed[i]
		var from_centre := absf(Vector2(at.origin.x, at.origin.z).length() - view.radius)
		nearest_trunk = minf(nearest_trunk, from_centre)
		if from_centre > 12.0:
			continue
		var reaches := false
		for vertex in crowns["%s %d" % [trees.species[i], trees.shapes[i]]]:
			var point := at * vertex
			if absf(Vector2(point.x, point.z).length() - view.radius) < LANE:
				reaches = true
				lowest = minf(lowest, point.y - _road_height(view, point))
		if reaches:
			overhanging += 1
	_check(nearest_trunk > TrackView.ROAD_HALF_WIDTH + 1.5,
			"%d trees, nearest trunk %.1f m from the centre line" % [trees.placed.size(), nearest_trunk])
	if Trees.SPECIES[track.roadside_tree]["overhangs"]:
		_check(overhanging > 20, "%d trees reach over the road" % overhanging)
	var beside := 0
	for at in trees.placed:
		if absf(Vector2(at.origin.x, at.origin.z).length() - view.radius) < 10.0:
			beside += 1
	_check(beside > 60, "%d trees within 10 m of the centre line" % beside)
	_check(lowest > CLEAR_HEIGHT, "lowest branch is %.2f m above the road" % lowest)

	var again := Trees.new()
	var scenery: Scenery = view.find_children("*", "Scenery", true, false)[0]
	again.build(track, view, scenery.placed["leafy"],
			scenery.placed["pine"] if track.realistic_pines else [], scenery)
	_check(again.placed == trees.placed and again.shapes == trees.shapes, "same trees every time")
	again.free()
	view.free()


## Road height at the place on the loop that is nearest to the point.
func _road_height(view: TrackView, point: Vector3) -> float:
	var angle := fposmod(atan2(-point.z, point.x), TAU)
	var i := clampi(view._angles.bsearch(angle), 1, TrackView.SAMPLES)
	var share := inverse_lerp(view._angles[i - 1], view._angles[i], angle)
	return lerpf(view._heights[i - 1], view._heights[i], share)
