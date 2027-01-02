extends SceneTree
## Writes into UV2 of models/sea/flamingo.res how far along the neck each corner is (0 on the body, 1 at
## the beak), for shaders/sea/flamingo.gdshader, and makes flamingo_feeding.res from it: the body leans
## ahead and the neck hangs down to the water, with the head upside down as real ones feed.
## Only needed after converting the model again:
## godot --headless --path <project> --script res://tools/make_flamingo_poses.gd

const FOLDER := "res://models/sea/%s.res"
## The middle of the neck from the body to the tip of the beak, seen from the side: m ahead and m up.
const NECK: Array[Vector2] = [Vector2(0.272, 0.894), Vector2(0.294, 0.979), Vector2(0.272, 1.080), Vector2(0.222, 1.182),
		Vector2(0.171, 1.283), Vector2(0.179, 1.376), Vector2(0.230, 1.419), Vector2(0.289, 1.393), Vector2(0.349, 1.334), Vector2(0.366, 1.216)]
## Where each piece of it points while feeding: degrees from up (0) to ahead (90) to down (180).
const FEEDING: Array[float] = [55.0, 102.0, 140.0, 165.0, 175.0, 203.0, 243.0, 264.0, 284.0]
const THICK := Vector2(0.056, 0.10)  # m from the middle: all of it is neck, and nothing is
const HIP := Vector2(-0.030, 0.680)
const LEAN := 24.0            # degrees
const STEPS := 24             # per piece


func _initialize() -> void:
	var arrays: Array = load(FOLDER % "flamingo").surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var total := 0.0
	for i in NECK.size() - 1:
		total += NECK[i].distance_to(NECK[i + 1])
	# The line of the neck now and while feeding, in small steps, with its direction at each.
	var now := PackedVector3Array()   # ahead, up, angle
	var then := PackedVector3Array()
	var at := NECK[0]
	var to := _lean(NECK[0])
	for i in (NECK.size() - 1) * STEPS + 1:
		var s := float(i) / STEPS
		var angle_now := _angle(s, false)
		var angle_then := _angle(s, true)
		now.append(Vector3(at.x, at.y, angle_now))
		then.append(Vector3(to.x, to.y, angle_then))
		var k := mini(int(s), NECK.size() - 2)
		var step := NECK[k].distance_to(NECK[k + 1]) / STEPS
		at += step * Vector2(sin(angle_now), cos(angle_now))
		to += step * Vector2(sin(angle_then), cos(angle_then))
	var uv2 := PackedVector2Array()
	var fed := points.duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	for i in points.size():
		var here := Vector2(points[i].z, points[i].y)
		var nearest := 0
		for k in now.size():
			if here.distance_squared_to(Vector2(now[k].x, now[k].y)) < here.distance_squared_to(Vector2(now[nearest].x, now[nearest].y)):
				nearest = k
		var away := here.distance_to(Vector2(now[nearest].x, now[nearest].y))
		var along := float(nearest) / (now.size() - 1)
		if along < 0.45:  # the back is close to the neck there
			along *= 1.0 - smoothstep(THICK.x, THICK.y, away)
		uv2.append(Vector2(along, 0.0))
		# The body turns around the hip, the legs stay.
		var body := smoothstep(HIP.y - 0.06, HIP.y + 0.05, here.y)
		var turned := deg_to_rad(LEAN) * body
		var moved := HIP + (here - HIP).rotated(-turned)
		var k := roundi(along * (now.size() - 1))
		if k > 0:
			turned = then[k].z - now[k].z
			moved = Vector2(then[k].x, then[k].y) + (here - Vector2(now[k].x, now[k].y)).rotated(-turned)
		fed[i] = Vector3(points[i].x, moved.y, moved.x)
		normals[i] = normals[i].rotated(Vector3.RIGHT, turned)
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	_save(arrays, "flamingo")
	arrays[Mesh.ARRAY_VERTEX] = fed
	arrays[Mesh.ARRAY_NORMAL] = normals
	var surface := SurfaceTool.new()
	surface.create_from_arrays(arrays)
	surface.generate_tangents()
	_save(surface.commit_to_arrays(), "flamingo_feeding")
	quit()


func _lean(at: Vector2) -> Vector2:
	return HIP + (at - HIP).rotated(-deg_to_rad(LEAN))


## Direction of the neck, in radians from up to ahead. s: pieces from the body.
func _angle(s: float, is_feeding: bool) -> float:
	var angles := PackedFloat32Array()
	for i in NECK.size() - 1:
		var piece := NECK[i + 1] - NECK[i]
		angles.append(deg_to_rad(FEEDING[i]) if is_feeding else atan2(piece.x, piece.y))
	# The middle of a piece has its own direction, and it changes evenly in between. Where it leaves the
	# body, the neck turns with it.
	var k := s - 0.5
	if k < 0.0:
		var first := angles[0]
		if is_feeding:
			var piece := NECK[1] - NECK[0]
			first = atan2(piece.x, piece.y) + deg_to_rad(LEAN)
		return lerpf(first, angles[0], s / 0.5)
	var i := mini(int(k), angles.size() - 1)
	return lerpf(angles[i], angles[mini(i + 1, angles.size() - 1)], k - i)


func _save(arrays: Array, name: String) -> void:
	var mesh := ImporterMesh.new()
	mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.generate_lods(60.0, -1.0, [])
	ResourceSaver.save(mesh.get_mesh(), FOLDER % name, ResourceSaver.FLAG_COMPRESS)
	print("%s: %d triangles, %s" % [name, arrays[Mesh.ARRAY_INDEX].size() / 3, mesh.get_mesh().get_aabb()])
