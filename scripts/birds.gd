class_name Birds
extends Node3D
## Flocks circling over the fields, and small groups beside the road that fly up when
## the rider comes close.

const STARTLE := 13.0        # m
const GONE := 9.0            # s after which birds are hidden
const BACK := 120.0          # m the rider must be away before they sit there again
const PER_GROUP := 9
const PER_FLOCK := 26
const COLORS: Array[Color] = [Color(0.09, 0.09, 0.11), Color(0.15, 0.16, 0.19),
		Color(0.15, 0.11, 0.08)]

## Where groups sit, for the tests.
var groups: Array[Vector3] = []

var _sitting: Array[MultiMeshInstance3D] = []
var _flown := PackedFloat32Array()


func build(track: TrackData, view: TrackView, trees: Trees, scenery: Scenery,
		part: TrackSection) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " birds" + part.key)
	var amount := part.share(track.bird_groups)
	for i in amount:
		for attempt in 20:
			var sample := part.from_sample \
					+ (i + random.randf_range(0.15, 0.85)) * (part.to_sample - part.from_sample) / amount
			var side := 1.0 if random.randf() < 0.5 else -1.0
			var at := view.surface_at(sample, side * random.randf_range(4.6, 6.5))
			if view.road_distance(at) < 4.4 or view.distance_to_bridge(sample) < 12.0 or scenery.is_at_house(at, false) or scenery.is_at_boulder(at, 0.4) \
					or (trees != null and trees.nearest_trunk(at) < 2.8):
				continue
			_add_group(view, sample, side, at, random)
			break
	for i in part.share(track.bird_flocks):
		_add_flock(view, random, part)


## Returns the places where birds fly up in this frame.
func follow(rider: Vector3, delta: float) -> Array[Vector3]:
	var flying_up: Array[Vector3] = []
	for i in groups.size():
		var away := groups[i].distance_to(rider)
		if _flown[i] == 0.0:
			if away > STARTLE:
				continue
			flying_up.append(groups[i])
		elif away > BACK and _flown[i] > GONE:
			_flown[i] = 0.0
			_sitting[i].visible = true
			_sitting[i].set_instance_shader_parameter("flown", 0.0)
			continue
		_flown[i] += delta
		if _flown[i] > GONE:
			_sitting[i].visible = false
		else:
			_sitting[i].set_instance_shader_parameter("flown", _flown[i])
	return flying_up


func has_flown(group: int) -> bool:
	return _flown[group] > 0.0


func _add_group(view: TrackView, sample: float, side: float, at: Vector3,
		random: RandomNumberGenerator) -> void:
	var places: Array[Transform3D] = []
	# They leave ahead of the rider, across the road.
	var away := view.facing(sample) * Basis(Vector3.UP, side * 0.45)
	for i in random.randi_range(5, PER_GROUP):
		var spot := view.along_road(at + Vector3(random.randf_range(-1.7, 1.7), 0,
				random.randf_range(-1.7, 1.7)))
		if absf(spot.y) < TrackView.ROAD_HALF_WIDTH + 0.7:
			continue
		places.append(Transform3D(away * Basis(Vector3.UP, random.randf_range(-0.5, 0.5)),
				view.surface_at(spot.x, spot.y) + Vector3(0, 0.2, 0)))
	var group := TrackView.add_group(self, _bird_mesh(0.95), places, 130.0, false)
	if group == null:
		return
	group.material_override = _material(COLORS[random.randi() % COLORS.size()])
	group.extra_cull_margin = 60.0
	groups.append(at)
	_sitting.append(group)
	_flown.append(0.0)


func _add_flock(view: TrackView, random: RandomNumberGenerator, part: TrackSection) -> void:
	var places: Array[Transform3D] = []
	for i in PER_FLOCK:
		places.append(Transform3D.IDENTITY)
	var flock := TrackView.add_group(self, _bird_mesh(1.5), places, 0.0, false)
	var radius := random.randf_range(28.0, 55.0)
	var material := _material(COLORS[0])
	material.set_shader_parameter("circling", true)
	material.set_shader_parameter("radius", radius)
	material.set_shader_parameter("laps_per_hour", roundf(3600.0 * 10.0 / (TAU * radius)))
	flock.material_override = material
	flock.position = view.surface_at(part.from_sample + random.randf() * (part.to_sample - part.from_sample),
			random.randf_range(-60.0, 60.0)) + Vector3(0, random.randf_range(20.0, 32.0), 0)
	flock.custom_aabb = AABB(Vector3(-1.3 * radius, -6, -1.3 * radius),
			Vector3(2.6 * radius, 24, 2.6 * radius))


func _material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/birds.gdshader")
	material.set_shader_parameter("color", color)
	return material


## 14 triangles, flying to -Z. `span` is from wing tip to wing tip in m.
static func _bird_mesh(span: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var beak := Vector3(0, 0.01, -0.34) * span
	var tail := Vector3(0, 0.0, 0.30) * span
	var rim: Array[Vector3] = [Vector3(0.065, 0, -0.08) * span, Vector3(0, 0.07, -0.10) * span,
			Vector3(-0.065, 0, -0.08) * span, Vector3(0, -0.08, -0.06) * span]
	for i in 4:
		for end: Vector3 in [beak, tail]:
			for point: Vector3 in [end, rim[i], rim[(i + 1) % 4]]:
				st.set_color(Color(0, 1.0 if point.y < 0.0 else 0.2, 0))
				st.add_vertex(point)
	for side: float in [-1.0, 1.0]:
		var wing: Array[Vector3] = [Vector3(side * 0.04, 0.03, -0.14) * span, Vector3(side * 0.27, 0.03, -0.17) * span,
				Vector3(side * 0.5, 0.03, 0.02) * span, Vector3(side * 0.25, 0.03, 0.03) * span,
				Vector3(side * 0.04, 0.03, 0.08) * span]
		for i: int in [1, 2, 3]:
			for k: int in [0, i, i + 1]:
				st.set_color(Color(absf(wing[k].x) / (0.5 * span), 0.3, 0))
				st.add_vertex(wing[k])
	st.generate_normals()
	return st.commit()
