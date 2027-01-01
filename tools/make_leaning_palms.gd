extends SceneTree
## Makes the palms that bend over the water on the beaches of Reefhaven, from the straight palm: the
## trunk leaves the sand at a flat angle and curves up towards the light. Also the two lighter versions.
## Only needed after changing this script or the palm:
## godot --headless --path <project> --script res://tools/make_leaning_palms.gd

const FOLDER := "res://models/sea/"
const AT_FOOT := 64.0        # degrees from upright
const AT_CROWN := 16.0
const CROWN := 6.0           # m, height where the trunk of the straight palm ends
const TRUNK := 0.5           # m, everything further from the middle is a leaf
const LONGEST := 1.0         # m, so that a trunk of few triangles bends too


func _initialize() -> void:
	for level: String in ["", "_far", "_furthest"]:
		var palm: Mesh = load(FOLDER + "palm%s.res" % level)
		var arrays := palm.surface_get_arrays(0)
		if level != "":
			arrays = _split(arrays)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents := PackedFloat32Array()
		if arrays[Mesh.ARRAY_TANGENT] != null:
			tangents = arrays[Mesh.ARRAY_TANGENT]
		for i in points.size():
			var at := points[i]
			# Leaves keep their shape, also those that hang down beside the trunk.
			var up := at.y if Vector2(at.x, at.z).length() < TRUNK else maxf(at.y, CROWN)
			var along := minf(up, CROWN)
			var turn := Basis(Vector3.BACK, -_angle(along))
			points[i] = _trunk(along) + turn * Vector3(at.x, at.y - along, at.z)
			normals[i] = turn * normals[i]
			if not tangents.is_empty():
				var tangent := turn * Vector3(tangents[4 * i], tangents[4 * i + 1], tangents[4 * i + 2])
				for k in 3:
					tangents[4 * i + k] = tangent[k]
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		if not tangents.is_empty():
			arrays[Mesh.ARRAY_TANGENT] = tangents
		var bent := ArrayMesh.new()
		bent.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		print("leaning_palm%s: %d triangles, %s" % [level, arrays[Mesh.ARRAY_INDEX].size() / 3, bent.get_aabb()])
		ResourceSaver.save(bent, FOLDER + "leaning_palm%s.res" % level, ResourceSaver.FLAG_COMPRESS)
	quit()


## Of the trunk from upright, in radians. It leans towards +x.
func _angle(up: float) -> float:
	return deg_to_rad(lerpf(AT_FOOT, AT_CROWN, clampf(up / CROWN, 0.0, 1.0)))


## Where the middle of the trunk is after bending.
func _trunk(up: float) -> Vector3:
	var at := Vector3.ZERO
	for i in 40:
		var angle := _angle(up * (i + 0.5) / 40.0)
		at += Vector3(sin(angle), cos(angle), 0) * up / 40.0
	return at


## Cuts long edges of the trunk in half until none is left.
func _split(arrays: Array) -> Array:
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var is_trunk := func(i: int) -> bool: return Vector2(points[i].x, points[i].z).length() < TRUNK and points[i].y < CROWN + 0.5
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var middles: Dictionary[Vector2i, int] = {}
	var is_done := false
	while not is_done:
		is_done = true
		var cut := PackedInt32Array()
		for i in range(0, index.size(), 3):
			var longest := -1
			var length := LONGEST
			for k in 3:
				var a := index[i + k]
				var b := index[i + (k + 1) % 3]
				if is_trunk.call(a) and is_trunk.call(b) and points[a].distance_to(points[b]) > length:
					length = points[a].distance_to(points[b])
					longest = k
			if longest < 0:
				cut.append_array([index[i], index[i + 1], index[i + 2]])
				continue
			is_done = false
			var from := index[i + longest]
			var to := index[i + (longest + 1) % 3]
			var other := index[i + (longest + 2) % 3]
			var edge := Vector2i(mini(from, to), maxi(from, to))
			if edge not in middles:
				middles[edge] = points.size()
				for part in arrays.size():
					if arrays[part] == null or part == Mesh.ARRAY_INDEX:
						continue
					var values: Variant = arrays[part]
					@warning_ignore("integer_division")
					var each: int = values.size() / points.size() if part != Mesh.ARRAY_VERTEX else 1
					if part != Mesh.ARRAY_VERTEX:
						for k in each:
							values.append((values[from * each + k] + values[to * each + k]) / 2.0)
						arrays[part] = values
				points.append((points[from] + points[to]) / 2.0)
				arrays[Mesh.ARRAY_VERTEX] = points
			cut.append_array([from, middles[edge], other, middles[edge], to, other])
		index = cut
	arrays[Mesh.ARRAY_INDEX] = index
	return arrays
