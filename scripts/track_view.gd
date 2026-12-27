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

## Distances from the road's centre line, in m, of the rows of points of the ground mesh.
const GROUND_ROWS: Array[float] = [ROAD_HALF_WIDTH + ROAD_EDGE, 9.0, 13.0, 18.0, 24.0, 31.0,
		39.0, 48.0, 59.0, 72.0, 88.0, 107.0, 130.0, 158.0, 192.0, 226.0]
const OUTER_ROWS: Array[float] = [270.0, 330.0, 400.0, 480.0, 580.0, 700.0, 850.0, 1050.0,
		1400.0, 2000.0, 2700.0, 6000.0]

const BRIDGE_SPACE := 20.0   # m along the road without trees or houses, from the bridge
const POST_COLOR := Color("e6e6e1")
## Drawn after all other solid objects, so pixels hidden behind those cost nothing.
const DRAW_LAST := 10

var radius := 0.0
var fog: RoadFog

var _angles := PackedFloat64Array()
var _heights := PackedFloat64Array()
var _slopes := PackedFloat64Array()
var _ground_offsets: Array[float] = []
var _hills: Hills
var _bridge_sample := -1     # -1 without a bridge
var _leaves: AutumnLeaves
var _lamps: StreetLamps
var _birds: Birds


func build(track: TrackData, fog_color := Daylight.DAY_FOG) -> void:
	_sample(track)
	_build_curve(track.length / SAMPLES)
	_add_road(track)
	_add_ground(track)
	_add_bridge()
	_add_posts()
	_add_start_gate()
	var scenery := Scenery.new()
	add_child(scenery)
	scenery.build(track, self)
	var countryside := Countryside.new()
	add_child(countryside)
	countryside.build(track, self, scenery.trees, scenery)
	if track.falling_leaves > 0.0 and scenery.trees != null:
		_leaves = AutumnLeaves.new()
		add_child(_leaves)
		_leaves.build(track, self, scenery.trees)
	_lamps = StreetLamps.new()
	add_child(_lamps)
	_lamps.build(track, self, scenery.trees, scenery)
	_birds = Birds.new()
	add_child(_birds)
	_birds.build(track, self, scenery.trees, scenery)
	fog = RoadFog.new()
	add_child(fog)
	fog.build(track, self, fog_color)


## Moves everything that reacts to the rider. share: part of the lap, 0 to 1.
func animate(share: float, rider: Vector3, delta: float) -> void:
	if _leaves != null:
		_leaves.follow(share * SAMPLES, delta)
	_lamps.follow(rider)
	_birds.follow(rider, delta)


func _add_ground(track: TrackData) -> void:
	_hills = Hills.new(track)
	if track.bridge_at >= 0.0:
		_bridge_sample = roundi(track.bridge_at * SAMPLES) % SAMPLES
	_ground_offsets = [-radius]
	for i in range(GROUND_ROWS.size() - 1, -1, -1):
		_ground_offsets.append(-GROUND_ROWS[i])
	_ground_offsets.append_array(GROUND_ROWS)
	_ground_offsets.append_array(OUTER_ROWS)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ground.gdshader")
	material.render_priority = DRAW_LAST
	RoadSurface.set_grass(material, track.autumn)
	_add_mesh(_ring_mesh(_ground_offsets, _ground_height), material).cast_shadow = \
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_bridge() -> void:
	if _bridge_sample < 0:
		return
	var bridge := Bridge.new()
	bridge.build()
	bridge.transform = Transform3D(Basis(Vector3.UP, _angles[_bridge_sample]),
			_point(_bridge_sample, 0.0, _heights[_bridge_sample]))
	add_child(bridge)


## Metres along the road from the bridge, INF if there is none.
func distance_to_bridge(sample: float) -> float:
	if _bridge_sample < 0:
		return INF
	var apart := absf(sample - _bridge_sample)
	return minf(apart, SAMPLES - apart) * TAU * radius / SAMPLES


func is_under_bridge(sample: float) -> bool:
	return distance_to_bridge(sample) < Bridge.HALF_DEPTH + 0.5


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


## Like ground_at, but on top of the road where there is road.
func surface_at(sample: float, offset: float) -> Vector3:
	var at := ground_at(sample, offset)
	if absf(offset) <= ROAD_HALF_WIDTH + ROAD_EDGE:
		at.y += GROUND_DROP
	return at


func surface_normal(sample: float, offset: float) -> Vector3:
	var along := surface_at(fposmod(sample + 0.2, SAMPLES), offset) - surface_at(sample, offset)
	var across := surface_at(sample, offset + 0.3) - surface_at(sample, offset)
	return across.cross(along).normalized()


## Upright, with -Z in the riding direction and +X to the rider's right.
func facing(sample: float) -> Basis:
	return Basis(Vector3.UP, lerpf(_angles[int(sample)], _angles[int(sample) + 1], sample - int(sample)))


## Metres between two samples.
func sample_length() -> float:
	return TAU * radius / SAMPLES


## Sample (x) and offset (y) of a place in the world.
func along_road(at: Vector3) -> Vector2:
	var angle := fposmod(atan2(-at.z, at.x), TAU)
	var i := clampi(_angles.bsearch(angle), 1, SAMPLES)
	var sample := i - 1 + inverse_lerp(_angles[i - 1], _angles[i], angle)
	return Vector2(minf(sample, SAMPLES - 0.001), Vector2(at.x, at.z).length() - radius)


## Draws one mesh in many places. visible_to: m from the middle of the group, 0 = always.
static func add_group(parent: Node3D, mesh: Mesh, places: Array[Transform3D], visible_to: float,
		shadows: bool) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.visibility_range_end = visible_to
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


## Heights fade to zero away from the road, so the hills blend into flat ground.
func _ground_height(i: int, offset: float) -> float:
	var blend_end := OUTER_BLEND if offset > 0.0 else radius
	var away := absf(offset)
	var place := _point(i, offset, 0.0)
	var ground := _heights[i] * (1.0 - smoothstep(FLAT_NEAR_ROAD, blend_end, away)) \
			+ _hills.height(Vector2(place.x, place.z), offset)
	# Slopes up to the deck on both sides of the bridge.
	var from_bridge := distance_to_bridge(i)
	if from_bridge < 26.0:
		var share := smoothstep(Hills.FROM_ROAD, 18.0, away) * (1.0 - smoothstep(35.0, 100.0, away)) \
				* (1.0 - smoothstep(4.0, 26.0, from_bridge))
		var deck := _heights[_bridge_sample] + Bridge.DECK - 0.1
		ground = lerpf(ground, maxf(ground, deck), share)
	return ground - GROUND_DROP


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


func _add_mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
	return instance


## The lines are part of the road material.
func _add_road(track: TrackData) -> void:
	var lap_length := track.length
	var edge := ROAD_HALF_WIDTH + ROAD_EDGE
	var mesh := _ring_mesh([-edge, edge],
			func(i: int, _offset: float) -> float: return _heights[i], lap_length)
	var road_material := RoadSurface.create(track.road_texture, lap_length,
			lap_length * DASH_EVERY / SAMPLES, ROAD_HALF_WIDTH, track.autumn)
	road_material.render_priority = DRAW_LAST
	_add_mesh(mesh, road_material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_posts() -> void:
	var poses: Array[Transform3D] = []
	for i in range(POST_EVERY, SAMPLES, POST_EVERY):  # the gate is at 0
		for side: float in [-1.0, 1.0]:
			var pose := _pose(i, side * (ROAD_HALF_WIDTH + 0.9), 0.0)
			# Truly vertical, not square to the road: this helps show the grade.
			pose.basis = Basis(Vector3.UP, _angles[i])
			poses.append(pose)
	var post := LowPoly.new() \
			.add_box(Vector3(0.11, 1.5, 0.07), Vector3(0, 0.25, 0), POST_COLOR) \
			.add_box(Vector3(0.115, 0.2, 0.075), Vector3(0, 0.78, 0), HexTheme.DARK_GRAY) \
			.add_box(Vector3(0.05, 0.13, 0.085), Vector3(0, 0.78, 0), HexTheme.ORANGE) \
			.commit()
	add_group(self, post, poses, 0.0, true)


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
