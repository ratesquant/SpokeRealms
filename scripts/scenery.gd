class_name Scenery
extends Node3D
## Trees, rocks and houses around a track. Amounts come from the TrackData.
## Placement is random but always the same for the same track.

const ROAD_CLEARANCE := 9.0  # m from the road's centre line to the nearest object
const OUTER_REACH := 230.0   # m outside the road
const HOUSE_SPACE := 11.0    # m around a house without trees or rocks

const BARK := Color("6b4a32")
const PINE := Color("2f6b4a")
const LEAVES := Color("5a9a3c")
const ROCK := Color("8d9296")
const WALL := Color("e9dfc9")
const ROOF := Color("b5533c")
const DOOR := Color("4a3a30")
const WINDOW := Color("7fb6c4")

## Where everything stands, by kind. Also used by the tests.
var placed: Dictionary[String, Array] = {"pine": [], "leafy": [], "rock": [], "house": []}

var _random := RandomNumberGenerator.new()


func build(track: TrackData, view: TrackView) -> void:
	_random.seed = hash(track.id)
	for i in track.house_count:
		_place_house(view)
	for i in track.tree_count:
		var kind := "pine" if _random.randf() < track.pine_share else "leafy"
		_place(view, kind, _random.randf_range(0.8, 1.5))
	for i in track.rock_count:
		_place(view, "rock", _random.randf_range(0.5, 1.6))
	var trees: Trees
	if track.roadside_tree_spacing > 0.0:
		trees = Trees.new()
		add_child(trees)
		trees.build(track, view, placed["leafy"], placed["pine"] if track.realistic_pines else [])
	else:
		_show("leafy", _leafy_mesh())
	if trees == null or not track.realistic_pines:
		_show("pine", _pine_mesh())
	_show("rock", _rock_mesh())
	_show("house", _house_mesh())
	var roadside := Roadside.new()
	add_child(roadside)
	roadside.build(track, view, trees)


func _place(view: TrackView, kind: String, size: float) -> void:
	for attempt in 10:
		# Squaring puts more objects near the road, where they show speed and grade.
		var spread := _random.randf() ** 2
		var offset := lerpf(ROAD_CLEARANCE, OUTER_REACH, spread)
		if _random.randf() < 0.5:
			offset = -lerpf(ROAD_CLEARANCE, 0.9 * view.radius, spread)
		var i := _random.randi_range(0, TrackView.SAMPLES - 1)
		var point := view.ground_point(i, offset)
		if _is_near_house(point) or view.distance_to_bridge(i) < TrackView.BRIDGE_SPACE:
			continue
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
		placed[kind].append(Transform3D(turn, point))
		return


func _place_house(view: TrackView) -> void:
	for attempt in 10:
		var i := _random.randi_range(0, TrackView.SAMPLES - 1)
		var side := 1.0 if _random.randf() < 0.5 else -1.0
		var point := view.ground_point(i, side * _random.randf_range(20.0, 45.0))
		if _is_near_house(point) or view.distance_to_bridge(i) < 1.5 * TrackView.BRIDGE_SPACE:
			continue
		# The door is on the house's -Z side; turn it to the road.
		var to_road := view.ground_point(i, 0.0) - point
		to_road.y = 0.0
		placed["house"].append(Transform3D(Basis.looking_at(to_road), point))
		return


func _is_near_house(point: Vector3) -> bool:
	for house: Transform3D in placed["house"]:
		if house.origin.distance_to(point) < HOUSE_SPACE:
			return true
	return false


func _show(kind: String, mesh: Mesh) -> void:
	if placed[kind].is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = placed[kind].size()
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, placed[kind][i])
		var shade := _random.randf_range(0.82, 1.0)
		multimesh.set_instance_color(i, Color(shade, shade, shade))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)


# Meshes start below y = 0, so nothing floats on sloping ground.

func _pine_mesh() -> ArrayMesh:
	return LowPoly.new() \
			.add_cone(0.22, 0.16, 1.9, Vector3(0, -0.5, 0), BARK, 5) \
			.add_cone(1.5, 0.4, 1.9, Vector3(0, 1.1, 0), PINE) \
			.add_cone(1.1, 0.0, 2.4, Vector3(0, 2.6, 0), PINE.lightened(0.08)) \
			.commit()


func _leafy_mesh() -> ArrayMesh:
	return LowPoly.new() \
			.add_cone(0.2, 0.14, 2.6, Vector3(0, -0.5, 0), BARK, 5) \
			.add_ball(1.5, Vector3(0, 3.0, 0), LEAVES) \
			.add_ball(1.0, Vector3(0.7, 4.0, 0.3), LEAVES.lightened(0.08)) \
			.commit()


func _rock_mesh() -> ArrayMesh:
	return LowPoly.new() \
			.add_ball(0.9, Vector3(0, 0.1, 0), ROCK, 0.7) \
			.add_ball(0.5, Vector3(0.8, 0.0, 0.3), ROCK.darkened(0.1), 0.8) \
			.commit()


func _house_mesh() -> ArrayMesh:
	var roof := PrismMesh.new()
	roof.size = Vector3(7.0, 2.4, 9.0)
	var house := LowPoly.new() \
			.add_box(Vector3(6.0, 5.4, 8.0), Vector3(0, 0.7, 0), WALL) \
			.add(roof, Transform3D(Basis.IDENTITY, Vector3(0, 4.6, 0)), ROOF) \
			.add_box(Vector3(0.7, 1.8, 0.7), Vector3(1.6, 5.2, 2.0), ROOF.darkened(0.3)) \
			.add_box(Vector3(1.1, 2.1, 0.1), Vector3(0, 1.05, -4.0), DOOR)
	for x: float in [-1.9, 1.9]:
		house.add_box(Vector3(1.1, 1.1, 0.1), Vector3(x, 1.8, -4.0), WINDOW)
	return house.commit()
