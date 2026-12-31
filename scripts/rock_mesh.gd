class_name RockMesh
extends RefCounted
## The small stones beside the road. Rocks with flat faces and worn edges: a ball cut by random planes. About 1 m in radius,
## sunk a little into the ground.

const SHAPES := 4

static var _meshes: Dictionary[String, ArrayMesh] = {}
static var _material: ShaderMaterial


## detail 3 has 1,280 triangles, 1 has 80.
static func create(shape: int, detail: int) -> ArrayMesh:
	var key := "%d_%d" % [shape, detail]
	if key not in _meshes:
		_meshes[key] = _build(shape, detail)
	return _meshes[key]


static func _build(shape: int, detail: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 40 + shape
	var cuts: Array[Vector4] = []
	for i in 13:
		var out := Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
		cuts.append(Vector4(out.x, out.y, out.z, random.randf_range(0.62, 0.92)))
	var bumps := FastNoiseLite.new()
	bumps.seed = shape
	bumps.frequency = 1.4
	var stretch := Vector3(random.randf_range(0.95, 1.2), random.randf_range(0.75, 0.95),
			random.randf_range(0.8, 1.0))

	var ball := _ball(detail)
	var points: PackedVector3Array = ball[0]
	for i in points.size():
		var out := points[i]
		var reach := 1.08
		for cut in cuts:
			var toward := out.dot(Vector3(cut.x, cut.y, cut.z))
			if toward > 0.05:
				reach = minf(reach, cut.w / toward)
		reach += 0.07 * bumps.get_noise_3dv(out)
		points[i] = out * reach * stretch + Vector3(0, 0.38, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i: int in ball[1]:
		st.add_vertex(points[i])
	st.index()
	st.generate_normals()
	st.set_material(material())
	return st.commit()


## Points and triangles of a ball made of equal triangles.
static func _ball(detail: int) -> Array:
	var g := (1.0 + sqrt(5.0)) / 2.0
	var points := PackedVector3Array()
	for corner: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0),
			Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g),
			Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1),
			Vector3(-g, 0, 1)]:
		points.append(corner.normalized())
	# Clockwise seen from outside, as Godot expects.
	var faces := PackedInt32Array([0, 5, 11, 0, 1, 5, 0, 7, 1, 0, 10, 7, 0, 11, 10, 1, 9, 5, 5, 4, 11,
			11, 2, 10, 10, 6, 7, 7, 8, 1, 3, 4, 9, 3, 2, 4, 3, 6, 2, 3, 8, 6, 3, 9, 8, 4, 5, 9,
			2, 11, 4, 6, 10, 2, 8, 7, 6, 9, 1, 8])
	for step in detail:
		var middles: Dictionary[Vector2i, int] = {}
		var finer := PackedInt32Array()
		for f in range(0, faces.size(), 3):
			var mid: Array[int] = []
			for k in 3:
				var a := faces[f + k]
				var b := faces[f + (k + 1) % 3]
				var edge := Vector2i(mini(a, b), maxi(a, b))
				if edge not in middles:
					middles[edge] = points.size()
					points.append(((points[a] + points[b]) / 2.0).normalized())
				mid.append(middles[edge])
			finer.append_array([faces[f], mid[0], mid[2], faces[f + 1], mid[1], mid[0],
					faces[f + 2], mid[2], mid[1], mid[0], mid[1], mid[2]])
		faces = finer
	return [points, faces]


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/rock.gdshader")
		_material.set_shader_parameter("color_map", preload("res://textures/rock/color.jpg"))
		_material.set_shader_parameter("normal_map", preload("res://textures/rock/normal.jpg"))
	return _material
