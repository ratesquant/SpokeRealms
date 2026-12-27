class_name TrackView
extends Path3D
## Builds the visible track from a TrackData: the rail curve, road and ground.
## Purely visual; physics only ever uses distance along the rail.

const SAMPLES := 512         # points around the loop
const ROAD_HALF_WIDTH := 3.0 # m, asphalt
const ROAD_EDGE := 0.6       # m beyond the asphalt, where gravel fades into grass
const GROUND_DROP := 0.06    # m, ground sits just below the road
const FLAT_NEAR_ROAD := 10.0 # m from the centre line before the ground blends
const OUTER_BLEND := 450.0   # m outside the road where the ground is level
const DASH_EVERY := 2        # samples
const POST_EVERY := 16       # samples

const GROUND_COLOR := Color("5f9e6e")
const POST_COLOR := Color("f07d2e")

var radius := 0.0

var _angles := PackedFloat64Array()
var _heights := PackedFloat64Array()
var _slopes := PackedFloat64Array()
var _ground_offsets: Array[float] = []


func build(track: TrackData) -> void:
	_sample(track)
	_build_curve(track.length / SAMPLES)
	_add_road(track)
	# Rings under the road edges give the ground the same shading as the road there.
	var edge := ROAD_HALF_WIDTH + ROAD_EDGE
	_ground_offsets = [-radius, -0.85 * radius, -0.7 * radius, -0.55 * radius,
			-0.4 * radius, -0.25 * radius, -0.12 * radius, -FLAT_NEAR_ROAD, -edge, edge, FLAT_NEAR_ROAD,
			30.0, 60.0, 110.0, 170.0, 240.0, 310.0, 380.0, OUTER_BLEND, 6000.0]
	_add_mesh(_ring_mesh(_ground_offsets, _ground_height), _material(GROUND_COLOR))
	_add_posts()
	_add_start_gate()
	var scenery := Scenery.new()
	add_child(scenery)
	scenery.build(track, self)


## Point on the ground mesh beside sample i. Negative offsets are inside the loop.
func ground_point(i: int, offset: float) -> Vector3:
	var k := clampi(_ground_offsets.bsearch(offset), 1, _ground_offsets.size() - 1)
	var from := _ground_offsets[k - 1]
	var to := _ground_offsets[k]
	# The mesh is straight between rings, so interpolate instead of using the curve.
	var y := lerpf(_ground_height(i, from), _ground_height(i, to), (offset - from) / (to - from))
	return _point(i, offset, y)


## Like ground_point, but for a place between two samples.
func ground_at(sample: float, offset: float) -> Vector3:
	var i := int(sample)
	return ground_point(i, offset).lerp(ground_point(i + 1, offset), sample - i)


## Heights fade to zero away from the road, so the hills blend into flat ground.
func _ground_height(i: int, offset: float) -> float:
	var blend_end := OUTER_BLEND if offset > 0.0 else radius
	return _heights[i] * (1.0 - smoothstep(FLAT_NEAR_ROAD, blend_end, absf(offset))) \
			- GROUND_DROP


## Walks the rail, adding up horizontal distance, so the plan view is a circle
## while the distance along the rail stays exact on slopes.
func _sample(track: TrackData) -> void:
	var ds := track.length / SAMPLES
	var horizontal := PackedFloat64Array([0.0])
	for i in SAMPLES:
		var sin_mid := track.sin_slope((i + 0.5) * ds)
		horizontal.append(horizontal[i] + ds * sqrt(1.0 - sin_mid * sin_mid))
	var circumference := horizontal[SAMPLES]
	radius = circumference / TAU
	_angles.clear()
	_heights.clear()
	_slopes.clear()
	for i in SAMPLES + 1:
		var s := (i % SAMPLES) * ds
		_angles.append(TAU * horizontal[i] / circumference)
		_heights.append(track.height(s))
		_slopes.append(track.sin_slope(s))


## Riding direction is anticlockwise seen from above.
func _forward(i: int) -> Vector3:
	var cos_a := sqrt(1.0 - _slopes[i] * _slopes[i])
	return Vector3(-sin(_angles[i]) * cos_a, _slopes[i], -cos(_angles[i]) * cos_a)


## Point beside sample i. Positive offset is outwards (the rider's right).
func _point(i: int, offset: float, y: float) -> Vector3:
	var r := radius + offset
	return Vector3(r * cos(_angles[i]), y, -r * sin(_angles[i]))


func _pose(i: int, offset: float, lift: float) -> Transform3D:
	return Transform3D(Basis.looking_at(_forward(i)), _point(i, offset, _heights[i] + lift))


func _build_curve(ds: float) -> void:
	var rail := Curve3D.new()
	for i in SAMPLES + 1:
		var handle := _forward(i) * ds / 3.0
		rail.add_point(_point(i, 0.0, _heights[i]), -handle, handle)
	curve = rail


## Closed strip around the loop, with one ring of vertices per offset.
## With a lap length it also gets UVs in metres, for the road texture.
func _ring_mesh(offsets: Array[float], height_at: Callable, lap_length := 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := offsets.size()
	for i in SAMPLES + 1:
		for offset in offsets:
			if lap_length > 0.0:
				st.set_uv(Vector2(offset, lap_length * i / SAMPLES))
			st.add_vertex(_point(i, offset, height_at.call(i, offset)))
	for i in SAMPLES:
		for k in rings - 1:
			var a := i * rings + k
			var b := a + rings
			for index: int in [a, b, b + 1, a, b + 1, a + 1]:
				st.add_index(index)
	st.generate_normals()
	if lap_length > 0.0:
		st.generate_tangents()
	return st.commit()


func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	return material


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance


func _add_multimesh(size: Vector3, color: Color, poses: Array[Transform3D]) -> void:
	var box := BoxMesh.new()
	box.size = size
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = box
	multimesh.instance_count = poses.size()
	for i in poses.size():
		multimesh.set_instance_transform(i, poses[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = _material(color)
	add_child(instance)


## The lines are part of the road material.
func _add_road(track: TrackData) -> void:
	var lap_length := track.length
	var edge := ROAD_HALF_WIDTH + ROAD_EDGE
	var mesh := _ring_mesh([-edge, edge],
			func(i: int, _offset: float) -> float: return _heights[i], lap_length)
	var road_material := RoadSurface.create(track.road_texture, lap_length,
			lap_length * DASH_EVERY / SAMPLES, ROAD_HALF_WIDTH, GROUND_COLOR)
	_add_mesh(mesh, road_material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_posts() -> void:
	var poses: Array[Transform3D] = []
	for i in range(POST_EVERY, SAMPLES, POST_EVERY):  # the gate is at 0
		for side: float in [-1.0, 1.0]:
			var pose := _pose(i, side * (ROAD_HALF_WIDTH + 0.9), 0.5)
			# Truly vertical, not square to the road: this helps show the grade.
			pose.basis = Basis(Vector3.UP, _angles[i])
			poses.append(pose)
	_add_multimesh(Vector3(0.12, 1.0, 0.12), POST_COLOR, poses)


## Arch over the start line, so the end of a lap is easy to see coming.
func _add_start_gate() -> void:
	var gate := LowPoly.new()
	for side: float in [-1.0, 1.0]:
		gate.add_box(Vector3(0.25, 5.0, 0.25),
				Vector3(side * (ROAD_HALF_WIDTH + 0.8), 2.0, 0), HexTheme.DARK_GRAY)
	gate.add_box(Vector3(2.0 * ROAD_HALF_WIDTH + 2.0, 0.9, 0.3), Vector3(0, 4.7, 0), HexTheme.TEAL)
	gate.add_box(Vector3(2.0 * ROAD_HALF_WIDTH + 2.0, 0.15, 0.34), Vector3(0, 4.2, 0), HexTheme.YELLOW)
	var instance := MeshInstance3D.new()
	instance.mesh = gate.commit()
	instance.position = _point(0, 0.0, _heights[0])
	add_child(instance)
