extends SceneTree
## Headless test: scenery stays off the road, and the rider's legs fit the bike.
## godot --headless --path <project> --script res://tests/test_scenery.gd

## Largest distance in m from an object's origin to its edge, at size 1.
const REACH: Dictionary[String, float] = {"pine": 1.5, "leafy": 1.8, "rock": 1.4, "boulder": 1.25}
const ROAD_EDGE := 3.0       # m from the centre line

var _failures := 0


func _initialize() -> void:
	for track in preload("res://tests/chosen_tracks.gd").load_on_land():
		_test_scenery(track)
	_test_boulders()
	_test_houses()
	_test_windows()
	_test_pumpkin()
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
	_test_zones(track, view)
	_test_boulder_places(track, view)
	_test_gardens(track, view)
	view.free()


func _test_section(track: TrackData, view: TrackView, section: TrackSection) -> void:
	if section.count > 1:
		print("  section %d" % section.number)
	# Beside a road that is used twice, things stand only once.
	var is_repeated := view.road.is_repeated(section.from_sample) or view.road.is_repeated(section.to_sample - 1)
	var scenery := section.scenery
	var placed := scenery.placed
	_check(is_repeated or placed["pine"].size() + placed["leafy"].size() > 0.95 * section.share(track.tree_count)
			and placed["house"].size() == section.share(track.house_count) + scenery.chosen,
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
		if wall < 10.0 and i >= scenery.chosen:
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
	_check(again.placed == placed and (scenery.shrubs == null or again.shrubs.placed == scenery.shrubs.placed),
			"same placement every time")
	again.free()


## Boulders are free of trees, shrubs, houses and fences, and there are enough of them.
func _test_boulder_places(track: TrackData, view: TrackView) -> void:
	var count := 0
	var blocked := 0
	for section in view.sections():
		var scenery := section.scenery
		var roadside: Roadside = section.find_children("*", "Roadside", true, false)[0]
		count += scenery.placed["boulder"].size()
		for at: Transform3D in scenery.placed["boulder"]:
			var reach := BoulderMesh.REACH * at.basis.get_scale().x
			if scenery.is_at_house(at.origin, true, reach) or scenery.trees.nearest_trunk(at.origin) < reach \
					or scenery.shrubs != null and scenery.shrubs.is_taken(at.origin, reach):
				blocked += 1
			for post in roadside.fence + roadside.flags:
				if post.origin.distance_to(at.origin) < 0.9 * reach:
					blocked += 1
		for kind: String in section.countryside.placed:
			for animal: Transform3D in section.countryside.placed[kind]:
				if scenery.is_at_boulder(animal.origin, 1.0):
					blocked += 1
	_check(count >= 0.9 * track.boulder_count and blocked == 0, "%d boulders, %d in the way of something" % [count, blocked])


## Shrubs along the houses near the road and at the bridge, and never in front of a door.
func _test_gardens(track: TrackData, view: TrackView) -> void:
	var gardens := 0
	var homes := 0
	var at_bridge := 0
	var wells := 0
	for section in view.sections():
		var scenery := section.scenery
		if scenery.shrubs == null:
			continue
		gardens += scenery.shrubs.in_gardens
		for i in scenery.house_shapes.size():
			wells += int(scenery.house_shapes[i] == HouseMesh.WELL)
			homes += int(not HouseMesh.is_small(scenery.house_shapes[i])
					and view.road_distance(scenery.placed["house"][i].origin) < Shrubs.GARDEN_REACH)
		for at in scenery.shrubs.placed.slice(-scenery.shrubs.in_gardens):
			var near := view.along_road(at.origin)
			at_bridge += int(view.distance_to_bridge(near.x) < Bridge.HALF_DEPTH + 4.0)
			if view.distance_to_bridge(near.x) < Bridge.HALF_DEPTH and absf(near.y) < Bridge.OPENING:
				_check(false, "a shrub stands under the bridge")
	_check(gardens - at_bridge > 4 * homes and (track.bridge_at < 0.0 or at_bridge > 20) and wells > 0,
			"%d shrubs at %d houses, %d at the bridge, %d wells" % [gardens - at_bridge, homes, at_bridge, wells])


func _test_boulders() -> void:
	print("Boulders")
	var is_right := true
	var most := 0
	for shape in BoulderMesh.SHAPES:
		var mesh := BoulderMesh.create(shape)
		var box := mesh.get_aabb()
		most = maxi(most, mesh.surface_get_array_index_len(0) / 3)
		is_right = is_right and absf(maxf(box.size.x, box.size.z) - 2.0) < 0.05 and box.position.y > -0.05
	_check(is_right and most <= 5000, "%d shapes of 2 m, at most %d triangles" % [BoulderMesh.SHAPES, most])
	var sunk := true
	var shapes := {}
	for i in 100:
		var place := Transform3D(Basis(Vector3.UP, i).scaled(Vector3.ONE * 0.9), Vector3(i * 3.0, 5.0, i * 7.0))
		var lying := BoulderMesh.lying(place, Vector3.UP)
		var height := BoulderMesh.create(BoulderMesh.shape_at(place)).get_aabb().size.y
		shapes[BoulderMesh.shape_at(place)] = true
		sunk = sunk and lying.origin.y < 5.0 - 0.1 * height and lying.origin.y > 5.0 - 0.6 * height \
				and lying == BoulderMesh.lying(place, Vector3.UP)
	_check(sunk and shapes.size() > 10, "sunk into the ground, %d shapes in 100 places" % shapes.size())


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


	for shape in range(HouseMesh.SHAPES, HouseMesh.KINDS.size()):
		var mesh := HouseMesh.create(shape)
		var triangles := 0
		for surface in mesh.get_surface_count():
			triangles += (mesh.surface_get_array_index_len(surface) if mesh.surface_get_array_index_len(surface) > 0
					else mesh.surface_get_array_len(surface)) / 3
		var box := mesh.get_aabb()
		_check(triangles < 10500 and absf(box.size.x - HouseMesh.SIZES[shape].x) < (4.6 if shape == HouseMesh.WINDMILL else 0.3)
				and box.position.y < -0.2, "%s: %d triangles, %.1f m wide, %.1f m high" % [
				HouseMesh.KINDS[shape], triangles, box.size.x, box.end.y])
	_test_windmill()


## Every building with windows lights them in the evening, and they are inside its front.
func _test_windows() -> void:
	var is_right := true
	for kind: String in HouseMesh.WINDOWS:
		var shape := HouseMesh.KINDS.find(kind)
		var box := HouseMesh.create(shape).get_aabb()
		for w: Vector4 in HouseMesh.WINDOWS[kind]:
			is_right = is_right and w.x < w.z and w.y < w.w and w.x > box.position.x and w.z < box.end.x \
					and w.y > 0.0 and w.w < box.end.y
		var material := HouseMesh.create(shape).surface_get_material(0) as ShaderMaterial
		for lit: bool in [true, false]:
			HouseMesh.light_windows(lit)
			is_right = is_right and material.get_shader_parameter("window_light") == (1.0 if lit else 0.0)
	_check(is_right, "%d kinds of buildings light their windows in the evening" % HouseMesh.WINDOWS.size())


## Godot draws triangles whose corners go clockwise, so the other way round looks hollow.
func _test_pumpkin() -> void:
	var arrays := Pumpkins._mesh(0).surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var inward := 0
	for t in range(0, index.size(), 3):
		var a := points[index[t]]
		var out := (points[index[t + 2]] - a).cross(points[index[t + 1]] - a)
		var middle := (a + points[index[t + 1]] + points[index[t + 2]]) / 3.0
		if middle.y < 1.1 and out.dot(middle - Vector3(0, 0.6, 0)) < 0.0:  # without the dent and stalk
			inward += 1
	_check(inward == 0 and index.size() / 3 < 300, "a pumpkin has %d triangles, all facing out" % (index.size() / 3))


## Only the sails turn, around their middle, and they never touch the tower.
func _test_windmill() -> void:
	var sails := HouseMesh.model("windmill_sails", "windmill")
	var box := sails.get_aabb()
	_check(box.size.z < 0.6 and box.size.x > 11.0 and absf(box.get_center().x) < 0.15 and absf(box.get_center().y) < 0.15,
			"only the sails of the windmill turn, around their middle")
	# How far the tower comes forward, for each 25 cm of height, and in the middle only.
	var front := PackedFloat32Array()
	front.resize(80)
	var tower := HouseMesh.model("windmill", "windmill").surface_get_arrays(0)
	var points: PackedVector3Array = tower[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = tower[Mesh.ARRAY_INDEX]
	var is_axle := func(at: Vector3) -> bool:
		return Vector2(at.x, at.y).distance_to(Vector2(HouseMesh.SAILS_AT.x, HouseMesh.SAILS_AT.y)) < 0.5
	for t in range(0, index.size(), 3):
		if [0, 1, 2].any(func(k: int) -> bool: return is_axle.call(points[index[t + k]])):
			continue
		for step in 21:  # along each edge
			for k in 3:
				var at := points[index[t + k]].lerp(points[index[t + (k + 1) % 3]], step / 20.0)
				var row := clampi(int(at.y / 0.25), 0, 79)
				front[row] = minf(front[row], at.z)
	var room := INF
	for at: Vector3 in sails.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var reach := Vector2(at.x, at.y).length()
		if reach > 0.6:
			# Straight down is the closest to the wall, because the tower is wider there.
			var row := clampi(int((HouseMesh.SAILS_AT.y - reach) / 0.25), 0, 79)
			for higher in range(row, int(HouseMesh.SAILS_AT.y / 0.25)):
				room = minf(room, front[higher] - (HouseMesh.SAILS_AT.z + at.z))
	_check(room > 0.02, "the sails stay clear of the tower (%.2f m)" % room)


## The stretches of a lap, and the places chosen for buildings and tents.
func _test_zones(track: TrackData, view: TrackView) -> void:
	var chosen := 0
	var shrubs: Array[Transform3D] = []
	var flags: Array[Transform3D] = []
	var pumpkins: Array[Transform3D] = []
	var zone_flowers := 0
	for section in view.sections():
		chosen += section.scenery.chosen
		if section.scenery.shrubs != null:
			shrubs.append_array(section.scenery.shrubs.placed)
			for at in section.scenery.shrubs.placed:
				if section.scenery.is_at_house(at.origin, true):
					_check(false, "a shrub stands in a house")
			pumpkins.append_array(section.scenery.pumpkins.placed)
			for at in section.scenery.pumpkins.placed:
				if section.scenery.is_at_house(at.origin, true):
					_check(false, "a pumpkin lies in a house")
		var roadside: Roadside = section.find_children("*", "Roadside", true, false)[0]
		flags.append_array(roadside.flags)
		zone_flowers += roadside.zone_flowers
	_check(chosen == track.places.size(), "%d of %d chosen places are free" % [chosen, track.places.size()])
	var gardens := 0
	for section in view.sections():
		gardens += section.scenery.shrubs.in_gardens if section.scenery.shrubs != null else 0
	var wanted_shrubs := 0
	var wanted_flowers := 0
	var wanted_pumpkins := 0
	var until := 0.0
	for zone in track.zones:
		wanted_shrubs += zone.shrub_count
		wanted_flowers += zone.flower_count
		wanted_pumpkins += zone.pumpkin_count
		_check(zone.from >= until and zone.to > zone.from and (zone.flower_count == 0 or not zone.flowers.is_empty())
				and Array(zone.flowers).all(func(kind: String) -> bool: return kind in TrackZone.FLOWERS)
				and Array(zone.shrubs).all(func(kind: String) -> bool: return kind in TrackZone.SHRUBS)
				and (zone.tree_kind.is_empty() or zone.tree_kind in Trees.SPECIES),
				"stretch \"%s\" is in order" % zone.title)
		until = zone.to
	if track.zones.is_empty():
		return
	_check(shrubs.size() - gardens >= 0.9 * wanted_shrubs and zone_flowers >= 0.9 * wanted_flowers
			and pumpkins.size() >= 0.9 * wanted_pumpkins,
			"%d shrubs, %d flowers and %d pumpkins in the stretches" % [shrubs.size() - gardens, zone_flowers, pumpkins.size()])
	var nearest := INF
	for at in shrubs:
		nearest = minf(nearest, view.road_distance(at.origin) - 0.95 * at.basis.get_scale().x)
	for at in pumpkins:
		nearest = minf(nearest, view.road_distance(at.origin) - at.basis.get_scale().x)
	for at in flags:
		nearest = minf(nearest, view.road_distance(at.origin))
	_check(nearest > ROAD_EDGE + 0.5, "shrubs, pumpkins and flags stay off the road (%.1f m from the centre line)" % nearest)
	var markers := view.find_children("*", "StartMarker", true, false)
	# A one-way track can end at its start line, when the ride went back over the same road.
	var has_one := track.is_loop or view.road.plan_at(0, 0.0).distance_to(view.road.plan_at(view.samples, 0.0)) <= 5.0
	_check(markers.size() == (1 if has_one else 2), "the start marker is there")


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
