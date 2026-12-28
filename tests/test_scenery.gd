extends SceneTree
## Headless test: scenery stays off the road, and the rider's legs fit the bike.
## godot --headless --path <project> --script res://tests/test_scenery.gd

## Largest distance in m from an object's origin to its edge, at size 1.
const REACH: Dictionary[String, float] = {"pine": 1.5, "leafy": 1.8, "rock": 1.4}
const ROAD_EDGE := 3.0       # m from the centre line

var _failures := 0


func _initialize() -> void:
	for track in preload("res://tests/chosen_tracks.gd").load_all():
		_test_scenery(track)
	_test_houses()
	_test_bike()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_scenery(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	view.build(track, Daylight.DAY_FOG, true)
	for section in view.sections():
		_test_section(track, view, section)
	view.free()


func _test_section(track: TrackData, view: TrackView, section: TrackSection) -> void:
	if section.count > 1:
		print("  section %d" % section.number)
	# Beside a road that is used twice, things stand only once.
	var is_repeated := view.road.is_repeated(section.from_sample) or view.road.is_repeated(section.to_sample - 1)
	var scenery := section.scenery
	var placed := scenery.placed
	_check(is_repeated or placed["pine"].size() + placed["leafy"].size() > 0.95 * section.share(track.tree_count)
			and placed["house"].size() == section.share(track.house_count),
			"%d pines, %d leafy trees, %d rocks, %d houses" % [placed["pine"].size(),
			placed["leafy"].size(), placed["rock"].size(), placed["house"].size()])
	var nearest := INF
	for kind in REACH:
		for at: Transform3D in placed[kind]:
			var from_road := view.road_distance(at.origin)
			nearest = minf(nearest, from_road - REACH[kind] * at.basis.get_scale().x - ROAD_EDGE)
	_check(scenery.house_shapes.size() == placed["house"].size(), "every house has a shape")
	var nearest_wall := INF
	var close := 0
	for i in placed["house"].size():
		var house: Transform3D = placed["house"][i]
		var half := HouseMesh.SIZES[scenery.house_shapes[i]] / 2.0
		var wall := INF
		for x: float in [-half.x, 0.0, half.x]:
			for z: float in [-half.y, half.y]:
				var corner := house * Vector3(x, 0, z)
				wall = minf(wall, view.road_distance(corner))
		nearest_wall = minf(nearest_wall, wall)
		if wall < 10.0:
			close += 1
	_check(nearest_wall > ROAD_EDGE + 2.5 and (is_repeated or close == section.share(track.roadside_house_count)),
			"%d houses close to the road, nearest wall %.1f m from the centre line" % [close, nearest_wall])
	var blocked := 0
	for trees: Trees in section.find_children("*", "Trees", true, false):
		for at in trees.placed:
			if scenery.is_near_house(at.origin):
				blocked += 1
	_check(blocked == 0, "no trees against a house")
	_check(nearest > 1.0, "nearest object is %.1f m from the road edge" % nearest)

	var again := Scenery.new()
	again.build(track, view, section)
	_check(again.placed == placed, "same placement every time")
	again.free()


func _test_houses() -> void:
	print("House shapes")
	for shape in HouseMesh.SHAPES:
		var mesh := HouseMesh.create(shape)
		var triangles := 0
		for surface in mesh.get_surface_count():
			triangles += mesh.surface_get_array_index_len(surface) / 3
		var box := mesh.get_aabb()
		_check(triangles < 1000 and box.position.y <= -HouseMesh.BASE_DEPTH + 0.01
				and box.size.x < HouseMesh.SIZES[shape].x + 1.5,
				"shape %d: %d triangles, %.1f m wide, %.1f m high" % [shape, triangles, box.size.x, box.end.y])


func _test_bike() -> void:
	print("Bike and rider")
	var bike := BikeModel.new()
	bike._ready()
	var box := AABB()
	for part in bike.get_children():
		if part is MeshInstance3D:
			box = box.merge(part.transform * part.get_aabb())
	for point in bike.bent_points():
		box = box.expand(point)
	_check(box.end.y <= 1.56 and box.position.z >= -0.86 and box.end.z <= 0.86,
			"fits the size used by the camera test (%.2f m high, %.2f m long)" % [
			box.end.y, box.size.z])
	_check(absf(box.position.y) < 0.02, "wheels touch the road")
	var worst := 0.0
	var knees_forward := true
	for i in 200:
		bike.animate(8.0, 200.0, 0.01)
		for side in 2:
			var foot := bike.ankle_position(side)
			var knee := bike.knee_position(side)
			var hip := bike.hip_position(side)
			worst = maxf(worst, absf(hip.distance_to(knee) - BikeModel.THIGH))
			worst = maxf(worst, absf(knee.distance_to(foot) - BikeModel.SHIN))
			knees_forward = knees_forward and knee.z < (hip.z + foot.z) / 2.0
	_check(worst < 0.001, "legs keep their length through the pedal turn")
	_check(knees_forward, "knees bend forward")
	_test_skin(bike)
	var before := bike.pedal_position(0)
	bike.animate(8.0, 0.0, 0.1)
	_check(bike.pedal_position(0) == before, "pedals stop when coasting")
	bike.free()


## A corner that belongs to the wrong bone pulls a long triangle out of the skin.
func _test_skin(bike: BikeModel) -> void:
	var arrays := preload("res://models/rider/rider.res").surface_get_arrays(0)
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var longest := 0.0
	for phase in 16:
		bike.animate(8.0, 200.0, 1.0 / BikeModel.MAX_CADENCE / 16.0)
		var points := bike.bent_points()
		for t in range(0, index.size(), 3):
			for k in 3:
				longest = maxf(longest, points[index[t + k]].distance_to(points[index[t + (k + 1) % 3]]))
	_check(longest < 0.075, "skin stays whole through the pedal turn (longest edge %.0f mm)" % (longest * 1000.0))
