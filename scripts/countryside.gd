class_name Countryside
extends Node3D
## Things in the fields beside the road: a power line, hay bales, sheep and cows.

const POLE_STEP := 38.0      # m
const POLE_OFFSET := 9.5     # m from the centre line
const POLE_HEIGHT := 7.4     # m
const LONGEST_SPAN := 80.0   # m
const WIRES: Array[Vector3] = [Vector3(-0.85, 7.05, 0), Vector3(0.0, 7.5, 0), Vector3(0.85, 7.05, 0)]
const HAY := Color(2.7, 2.05, 1.05)
const WOOL := Color(0.86, 0.83, 0.75, 1.0)
const FACE := Color(0.13, 0.11, 0.10, 0.9)
const CREAM := Color(0.86, 0.78, 0.64, 0.9)
const WHITE := Color(0.88, 0.86, 0.80, 0.9)
const RED := Color(0.40, 0.17, 0.07, 0.85)
const MUZZLE := Color(0.62, 0.45, 0.38, 0.6)
const HOOF := Color(0.13, 0.11, 0.10, 0.7)
const HORN := Color(0.80, 0.74, 0.60, 0.5)
## Nearest and furthest from the centre line (m), and the smallest space between two.
const HERDS: Dictionary[String, Vector3] = {
	"bale": Vector3(13.0, 38.0, 2.0), "sheep": Vector3(13.0, 38.0, 2.0), "cow": Vector3(12.0, 24.0, 3.2),
}
const VISIBLE := 330.0       # m

## Everything placed, by kind, for the tests.
var placed: Dictionary[String, Array] = {"pole": [], "bale": [], "sheep": [], "cow": []}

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
	_place_groups("cow", part.share(track.cow_count), view, trees, scenery)
	var bale := PropMesh.new(1.3).post(Vector3(-0.62, 0.68, 0), Vector3(0.62, 0.68, 0), 0.74, 0.74, 18) \
			.commit("hay", HAY)
	_show("bale", bale)
	for pose in 2:
		for kind: String in ["sheep", "cow"]:
			var herd: Array[Transform3D] = []
			for i in range(pose, placed[kind].size(), 2):
				herd.append(placed[kind][i])
			if not herd.is_empty():
				var mesh := _sheep_mesh(pose == 0) if kind == "sheep" else _cow_mesh(pose == 0)
				TrackView.add_group(self, mesh, herd, 0.0, true)


func _show(kind: String, mesh: Mesh) -> void:
	var places: Array[Transform3D] = []
	places.assign(placed[kind])
	TrackView.add_group(self, mesh, places, 0.0, true)


func _place_groups(kind: String, count: int, view: TrackView, trees: Trees, scenery: Scenery) -> void:
	var herd := HERDS[kind]
	for attempt in 60:
		if placed[kind].size() >= count:
			return
		var sample := _part.from_sample + _random.randf() * (_part.to_sample - _part.from_sample)
		var middle := (1.0 if _random.randf() < 0.5 else -1.0) * _random.randf_range(herd.x, herd.y)
		for i in _random.randi_range(3, 6):
			var offset := middle + _random.randf_range(-5.0, 5.0)
			var beside := sample + _random.randf_range(-9.4, 9.4) / view.sample_length()
			if absf(offset) < 9.5 or view.distance_to_bridge(beside) < 45.0:
				continue
			var at := view.surface_at(view.wrap_sample(beside), offset)
			if view.road_distance(at) < 9.0 or not _part.owns(view, at) or scenery.is_near_house(at) or (trees != null and trees.nearest_trunk(at) < 2.5) \
					or placed[kind].any(func(other: Transform3D) -> bool:
						return other.origin.distance_to(at) < herd.z):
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


## 1.4 m high at the back. The grazing ones are cream Charolais, the others red and white
## Montbéliardes.
func _cow_mesh(grazing: bool) -> ArrayMesh:
	var coat := CREAM if grazing else WHITE
	var patches := func(along: float, angle: float) -> Color:
		var is_red := sin(along * 12.0 + 0.6) + 0.9 * sin(angle * 2.0 + along * 5.0) > -0.35
		return coat if grazing or not is_red else RED
	var cow := SmoothMesh.new()
	cow.tube([Vector3(0, 1.05, 0.86), Vector3(0, 1.0, 0.55), Vector3(0, 0.93, 0.0), Vector3(0, 0.96, -0.5),
			Vector3(0, 1.03, -0.80)], [Vector2(0.24, 0.30), Vector2(0.36, 0.41), Vector2(0.43, 0.47),
			Vector2(0.35, 0.45), Vector2(0.20, 0.32)], patches, 12, 3)
	var head := Vector3(0, 0.42, -1.30) if grazing else Vector3(0, 1.32, -1.32)
	var nose := head + (Vector3(0, -0.36, -0.14) if grazing else Vector3(0, -0.24, -0.34))
	cow.tube([Vector3(0, 1.02, -0.62), Vector3(0, 1.02, -0.62).lerp(head, 0.6), head],
			[Vector2(0.22, 0.38), Vector2(0.16, 0.26), Vector2(0.12, 0.15)], coat if grazing else RED, 9, 2)
	cow.tube([head, head.lerp(nose, 0.55), nose], [Vector2(0.155, 0.16), Vector2(0.12, 0.13),
			Vector2(0.11, 0.095)], func(along: float, _angle: float) -> Color:
				return MUZZLE if along > 0.78 else coat, 9, 2, [0.78] as Array[float])
	for side: float in [-1.0, 1.0]:
		var ear := head + Vector3(side * 0.13, 0.05, 0.03)
		cow.tube([ear, ear + Vector3(side * 0.20, -0.03, 0.02)], [Vector2(0.05, 0.06), Vector2(0.02, 0.02)],
				coat if grazing else RED, 5, 1)
		cow.bar(ear + Vector3(-side * 0.04, 0.05, 0), ear + Vector3(side * 0.09, 0.14, -0.03), 0.02, HORN, 4)
		for z: float in [-0.58, 0.68]:
			cow.tube([Vector3(side * 0.21, 0.80, z), Vector3(side * 0.21, 0.42, z + 0.02), Vector3(side * 0.21, 0.09, z)],
					[Vector2(0.14, 0.20), Vector2(0.075, 0.085), Vector2(0.06, 0.065)], coat, 7, 2)
			cow.bar(Vector3(side * 0.21, 0.08, z), Vector3(side * 0.21, -0.08, z), 0.072, HOOF, 6)
	cow.bar(Vector3(0, 1.25, 1.10), Vector3(0, 0.60, 1.16), 0.024, coat, 4)
	cow.bar(Vector3(0, 0.60, 1.16), Vector3(0, 0.42, 1.15), 0.05, coat.darkened(0.3), 5)
	cow.ball(Vector3(0, 0.55, 0.42), Vector3(0.17, 0.14, 0.21), MUZZLE, Basis.IDENTITY, 7, 4)
	return cow.commit()
