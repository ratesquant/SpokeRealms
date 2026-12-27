class_name Countryside
extends Node3D
## Things in the fields beside the road: a power line, hay bales and sheep.

const POLE_STEP := 38.0      # m
const POLE_OFFSET := 9.5     # m from the centre line
const POLE_HEIGHT := 7.4     # m
const LONGEST_SPAN := 80.0   # m
const WIRES: Array[Vector3] = [Vector3(-0.85, 7.05, 0), Vector3(0.0, 7.5, 0), Vector3(0.85, 7.05, 0)]
const HAY := Color(2.7, 2.05, 1.05)
const WOOL := Color(0.86, 0.83, 0.75, 1.0)
const FACE := Color(0.13, 0.11, 0.10, 0.9)
const VISIBLE := 330.0       # m

## Everything placed, by kind, for the tests.
var placed: Dictionary[String, Array] = {"pole": [], "bale": [], "sheep": []}

var _part: TrackSection
var _random := RandomNumberGenerator.new()


func build(track: TrackData, view: TrackView, trees: Trees, scenery: Scenery,
		part: TrackSection) -> void:
	_random.seed = hash(track.id + " countryside" + part.key)
	_part = part
	if track.power_line:
		_add_power_line(track, view, trees, scenery)
	_place_groups("bale", part.share(track.hay_bale_count), view, trees, scenery)
	_place_groups("sheep", part.share(track.sheep_count), view, trees, scenery)
	var bale := PropMesh.new(1.3).post(Vector3(-0.62, 0.68, 0), Vector3(0.62, 0.68, 0), 0.74, 0.74, 18) \
			.commit("hay", HAY)
	_show("bale", bale)
	for pose in 2:
		var flock: Array[Transform3D] = []
		for i in range(pose, placed["sheep"].size(), 2):
			flock.append(placed["sheep"][i])
		TrackView.add_group(self, _sheep_mesh(pose == 0), flock, 0.0, true)


func _show(kind: String, mesh: Mesh) -> void:
	var places: Array[Transform3D] = []
	places.assign(placed[kind])
	TrackView.add_group(self, mesh, places, 0.0, true)


func _place_groups(kind: String, count: int, view: TrackView, trees: Trees, scenery: Scenery) -> void:
	for attempt in 60:
		if placed[kind].size() >= count:
			return
		var sample := _part.from_sample + _random.randf() * (_part.to_sample - _part.from_sample)
		var middle := (1.0 if _random.randf() < 0.5 else -1.0) * _random.randf_range(13.0, 38.0)
		for i in _random.randi_range(3, 6):
			var offset := middle + _random.randf_range(-5.0, 5.0)
			var beside := sample + _random.randf_range(-9.4, 9.4) / view.sample_length()
			if absf(offset) < 9.5 or view.distance_to_bridge(beside) < 45.0:
				continue
			var at := view.surface_at(view.wrap_sample(beside), offset)
			if view.road_distance(at) < 9.0 or not _part.owns(view, at) or scenery.is_near_house(at) or (trees != null and trees.nearest_trunk(at) < 2.5) \
					or placed[kind].any(func(other: Transform3D) -> bool:
						return other.origin.distance_to(at) < 2.0):
				continue
			var up := view.surface_normal(view.wrap_sample(beside), offset)
			if up.y < 0.93:
				continue  # bales roll away
			placed[kind].append(Transform3D(Basis(Quaternion(Vector3.UP, up))
					* Basis(Vector3.UP, _random.randf() * TAU), at))


func _add_power_line(track: TrackData, view: TrackView, trees: Trees, scenery: Scenery) -> void:
	var wires := SurfaceTool.new()
	wires.begin(Mesh.PRIMITIVE_LINES)
	var previous: Variant = null
	var is_first := _part.number == 0
	var is_last := _part.number == _part.count - 1
	var s := 20.0 if is_first else _part.from_s
	# The wires go on to the first pole of the next section.
	var end := _part.to_s - 15.0 if is_last else _part.to_s + 0.01
	while s < end:
		var sample := s / track.length * view.samples
		var is_border := not is_last and s >= _part.to_s - 0.01
		s = _part.to_s if not is_last and not is_border and s + 1.4 * POLE_STEP > _part.to_s else s + POLE_STEP
		var foot := view.surface_at(sample, POLE_OFFSET)
		if view.road_distance(foot) < 8.5 or scenery.is_near_house(foot) or (trees != null and trees.nearest_trunk(foot) < 2.0) \
				or view.distance_to_bridge(sample) < 5.0:
			s = minf(s, sample * track.length / view.samples + 0.25 * POLE_STEP)  # try a little further on
			continue
		var pole := Transform3D(view.facing(sample), foot)
		if not is_border:
			placed["pole"].append(pole)
		if previous != null and previous.origin.distance_to(foot) < LONGEST_SPAN:
			var is_free := true  # wires must not cross a house
			for share: float in [0.2, 0.4, 0.6, 0.8]:
				var under: Vector3 = previous.origin.lerp(foot, share)
				is_free = is_free and not scenery.is_near_house(under) and view.road_distance(under) > 6.0
			if is_free:
				_hang_wires(wires, previous, pole)
		previous = pole
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.05, 0.05, 0.055)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wires.set_material(material)
	var lines := MeshInstance3D.new()
	lines.mesh = wires.commit()
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	var pole_mesh := PropMesh.new(1.6) \
			.post(Vector3(0, -0.8, 0), Vector3(0, POLE_HEIGHT, 0), 0.15, 0.10, 9, 0.8) \
			.box(Vector3(2.0, 0.12, 0.1), Vector3(0, 6.85, -0.12), 0.75) \
			.post(Vector3(-0.85, 6.88, -0.12), Vector3(-0.85, 7.07, -0.12), 0.05, 0.035, 6, 2.0) \
			.post(Vector3(0.85, 6.88, -0.12), Vector3(0.85, 7.07, -0.12), 0.05, 0.035, 6, 2.0) \
			.commit("wood", Color(1.0, 0.92, 0.82))
	_show("pole", pole_mesh)


func _hang_wires(wires: SurfaceTool, from: Transform3D, to: Transform3D) -> void:
	const PIECES := 8
	for wire in WIRES:
		var a := from * wire
		var b := to * wire
		var sag := 0.018 * a.distance_to(b)
		for i in PIECES:
			for share: float in [float(i) / PIECES, float(i + 1) / PIECES]:
				wires.add_vertex(a.lerp(b, share) - Vector3(0, sag * 4.0 * share * (1.0 - share), 0))


func _sheep_mesh(grazing: bool) -> ArrayMesh:
	var sheep := SmoothMesh.new()
	sheep.tube([Vector3(0, 0.62, 0.42), Vector3(0, 0.66, 0.1), Vector3(0, 0.67, -0.25), Vector3(0, 0.70, -0.42)],
			[Vector2(0.2, 0.2), Vector2(0.29, 0.27), Vector2(0.26, 0.25), Vector2(0.15, 0.15)], WOOL, 10, 2)
	var head := Vector3(0, 0.20, -0.78) if grazing else Vector3(0, 0.98, -0.72)
	sheep.tube([Vector3(0, 0.70, -0.42), Vector3(0, 0.70, -0.42).lerp(head, 0.65)],
			[Vector2(0.14, 0.14), Vector2(0.095, 0.1)], WOOL, 8, 2)
	var nose := head + (Vector3(0, -0.10, -0.10) if grazing else Vector3(0, -0.05, -0.17))
	sheep.tube([head.lerp(nose, -0.4), nose], [Vector2(0.075, 0.09), Vector2(0.045, 0.05)], FACE, 8, 2)
	for x: float in [-0.13, 0.13]:
		sheep.bar(head + Vector3(x * 0.4, 0.05, 0.02), head + Vector3(x, 0.04, 0.04), 0.022, FACE, 5)
		for z: float in [-0.28, 0.3]:
			sheep.bar(Vector3(x, 0.5, z), Vector3(x, -0.05, z), 0.035, FACE, 6)
	return sheep.commit()
