class_name Balloons
extends MultiMeshInstance3D
## Colorful hot air balloons in the distance, drifting slowly (balloons.gdshader). One mesh and
## one draw call for the whole track. They glow in the evening.

const RADIUS := 8.5          # m, of the envelope
const HEIGHT := 23.0         # m, from the floor of the basket to the top
const AWAY := Vector2(220.0, 540.0)  # m ahead of the place on the road they belong to
const ASIDE := Vector2(0.2, 0.85)    # rad, from the riding direction
const RISE := Vector2(0.09, 0.22)    # height above the road per metre away
const ABOVE_GROUND := 32.0   # m, at least
const FROM_ROAD := 150.0     # m, at least, from any road
const APART := 90.0          # m
const DRIFT := 24.0          # m, the largest way from its place; also in balloons.gdshader
const PATTERNS := 5
const SIDES := 24            # one side per panel of cloth
const PALETTES: Array[Array] = [
	[Color("d8322b"), Color("f6c833")], [Color("1f6fc4"), Color("f4f1e6")], [Color("f07d2e"), Color("0f8b8d")],
	[Color("7a3fa8"), Color("f2a9c8")], [Color("f2c14e"), Color("2b4fa0")], [Color("2f9a4c"), Color("f6ecc0")],
	[Color("e0446c"), Color("fff0d8")], [Color("12a5b8"), Color("f0533a")],
]

## Radius (share of RADIUS) and height (m) of the envelope, from its mouth to the top.
const SHAPE: Array[Vector2] = [Vector2(0.17, 4.6), Vector2(0.36, 6.4), Vector2(0.62, 8.9), Vector2(0.84, 11.6), Vector2(0.97, 14.2),
		Vector2(1.0, 16.2), Vector2(0.95, 18.4), Vector2(0.8, 20.5), Vector2(0.55, 22.0), Vector2(0.27, 22.8), Vector2(0.0, 23.0)]

## Middle of each basket, for the tests.
var placed: Array[Vector3] = []


func build(track: TrackData, view: TrackView) -> void:
	if track.balloon_spacing <= 0.0:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " balloons")
	var count := maxi(1, roundi(track.length / track.balloon_spacing))
	for i in count:
		for attempt in 30:
			var sample := (i + random.randf()) * view.samples / count
			var turn := random.randf_range(ASIDE.x, ASIDE.y) * (1.0 if random.randf() < 0.5 else -1.0)
			var away := random.randf_range(AWAY.x, AWAY.y)
			var from := view.road.plan_at(sample, 0.0)
			var at := from + Vector2(0, -1).rotated(-view.road.yaw_at(sample) + turn) * away
			if view.road.distance(at) < FROM_ROAD or view.fireworks.is_near(at, view) or placed.any(func(other: Vector3) -> bool:
					return Vector2(other.x, other.z).distance_to(at) < APART):
				continue
			var y := maxf(view.road.height_at(sample) + away * random.randf_range(RISE.x, RISE.y), view.terrain.height(at) + ABOVE_GROUND)
			placed.append(Vector3(at.x, y, at.y))
			break
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _balloon_mesh()
	multimesh.instance_count = placed.size()
	var first := random.randi()
	for i in placed.size():
		var palette := PALETTES[(first + i) % PALETTES.size()]
		var size := random.randf_range(0.88, 1.15)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), placed[i]))
		multimesh.set_instance_color(i, Color(palette[0], (random.randi() % PATTERNS) / float(PATTERNS)))
		multimesh.set_instance_custom_data(i, Color(palette[1], random.randf()))
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/balloons.gdshader")
	material.set_shader_parameter("glow", 1.0 if track.evening else 0.0)
	material_override = material
	extra_cull_margin = DRIFT + 10.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## UV: around and up the envelope. UV2.x: 1 for the cloth, 0 for basket and ropes.
static func _balloon_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := SHAPE.size() - 1
	for row in last:
		for side in SIDES:
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
				var k := row + corner.y
				var angle := TAU * (side + corner.x) / SIDES
				var out := Vector3(cos(angle), 0, sin(angle))
				var along := SHAPE[mini(k + 1, last)] - SHAPE[maxi(k - 1, 0)]
				st.set_normal((out * along.y + Vector3.DOWN * along.x * RADIUS).normalized() if k < last else Vector3.UP)
				st.set_uv(Vector2(float(side + corner.x) / SIDES, float(k) / last))
				st.set_uv2(Vector2.ONE)
				st.add_vertex(out * SHAPE[k].x * RADIUS + Vector3.UP * SHAPE[k].y)
	# Mostly seen from far away: a box and four ropes are enough.
	_box(st, Vector3(1.5, 1.15, 1.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0)), 0.0)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var low := Vector3(x * 0.68, 1.1, z * 0.58)
			var high := Vector3(x * 0.95, SHAPE[0].y, z * 0.95)
			_box(st, Vector3(0.09, low.distance_to(high), 0.09), LowPoly.between(low, high), 0.5)
	return st.commit()


static func _box(st: SurfaceTool, size: Vector3, at: Transform3D, part: float) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		st.set_normal((at.basis * arrays[Mesh.ARRAY_NORMAL][i]).normalized())
		st.set_uv(Vector2(part, 0))
		st.set_uv2(Vector2.ZERO)
		st.add_vertex(at * arrays[Mesh.ARRAY_VERTEX][i])
