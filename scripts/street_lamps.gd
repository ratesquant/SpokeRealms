class_name StreetLamps
extends Node3D
## Old street lamps: near the houses, and along the whole lap in the evening, when they
## are lit. The Mobile renderer allows only a few lights per object, and the road is one
## object, so the pools of light on the ground are drawn, and one real light, which only
## shines on the rider, moves from lamp to lamp.

const STEP := 26.0           # m between lamps
const NEAR_HOUSE := 26.0     # m
const OFFSET := 4.35         # m from the centre line to the post
const ARM := 0.95            # m toward the road
const HEIGHT := 4.4          # m
const START_CLEARANCE := 12.0
const VISIBLE := 320.0       # m
const RIDER_LAYER := 2       # render layer of the bike and rider
const POOL_OFFSETS: Array[float] = [-3.6, -1.8, 0.0, 1.8, 3.6, 5.2, 7.0, 9.0, 11.0]
const POOL_RADIUS := 7.5     # m

const IRON := Color(0.07, 0.085, 0.08, 0.5)
const LIT_COLOR := Color(1.0, 0.66, 0.30)

## Every lamp, for the tests. The arm points to -X.
var placed: Array[Transform3D] = []

var _grid := PlaceGrid.new()
var _rider_light: OmniLight3D


func build(track: TrackData, view: TrackView, trees: Trees, scenery: Scenery,
		part: TrackSection) -> void:
	var samples: Array[Vector2] = []  # sample and side
	var side := 1.0
	var s := part.from_s + START_CLEARANCE
	while s < part.to_s - START_CLEARANCE:
		var sample := s / track.length * view.samples
		s += STEP
		side = -side
		for try_side: float in [side, -side]:
			var foot := view.surface_at(sample, try_side * OFFSET)
			if not view.is_free(sample, try_side * OFFSET) or view.distance_to_bridge(sample) < Bridge.HALF_DEPTH + 2.0 \
					or scenery.is_at_house(foot, true) \
					or not (track.evening or scenery.house_within(foot, NEAR_HOUSE)) \
					or (trees != null and trees.nearest_trunk(foot) < 1.5):
				continue
			var turn := view.facing(sample) * Basis(Vector3.UP, 0.0 if try_side > 0.0 else PI)
			_grid.add(foot, placed.size())
			placed.append(Transform3D(turn, foot))
			samples.append(Vector2(sample, try_side))
			break
	TrackView.add_group(self, _lamp_mesh(track.evening), placed, 0.0, true)
	if track.evening and not placed.is_empty():
		_add_glow()
		_add_pools(view, samples)
		_rider_light = OmniLight3D.new()
		_rider_light.light_color = LIT_COLOR
		_rider_light.light_energy = 3.0
		_rider_light.omni_range = 12.0
		_rider_light.light_cull_mask = RIDER_LAYER
		add_child(_rider_light)


func follow(rider: Vector3) -> void:
	if _rider_light == null:
		return
	var nearest := INF
	_rider_light.visible = false
	for i in _grid.near(rider):
		var lamp := placed[i]
		var away := lamp.origin.distance_squared_to(rider)
		if away < nearest:
			nearest = away
			_rider_light.visible = true
			_rider_light.position = lamp * Vector3(-ARM, HEIGHT, 0)


func _lamp_mesh(lit: bool) -> ArrayMesh:
	var glass := Color(1.0, 0.85, 0.55, 0.3) if lit else Color(0.75, 0.78, 0.74, 0.15)
	var lamp := SmoothMesh.new()
	lamp.bar(Vector3(0, -0.5, 0), Vector3(0, 0.55, 0), 0.085, IRON, 10)
	lamp.bar(Vector3(0, 0.5, 0), Vector3(0, HEIGHT - 0.2, 0), 0.045, IRON, 8)
	lamp.ball(Vector3(0, 0.62, 0), Vector3(0.1, 0.05, 0.1), IRON, Basis.IDENTITY, 10, 5)
	lamp.tube([Vector3(0, HEIGHT - 0.25, 0), Vector3(-0.08, HEIGHT + 0.28, 0),
			Vector3(-0.55, HEIGHT + 0.42, 0), Vector3(-ARM, HEIGHT + 0.24, 0)],
			[Vector2.ONE * 0.04, Vector2.ONE * 0.034, Vector2.ONE * 0.03, Vector2.ONE * 0.028], IRON, 8, 5)
	lamp.tube([Vector3(-ARM, HEIGHT + 0.27, 0), Vector3(-ARM, HEIGHT + 0.13, 0)],
			[Vector2(0.05, 0.05), Vector2(0.21, 0.21)], IRON, 12, 3)
	lamp.tube([Vector3(-ARM, HEIGHT + 0.12, 0), Vector3(-ARM, HEIGHT - 0.17, 0)],
			[Vector2(0.15, 0.15), Vector2(0.09, 0.09)], glass, 12, 2)
	return lamp.commit()


func _add_glow() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.material = _glow_material(0.9, true)
	var places: Array[Transform3D] = []
	for lamp in placed:
		places.append(Transform3D(Basis.IDENTITY, lamp * Vector3(-ARM, HEIGHT, 0)))
	TrackView.add_group(self, quad, places, 0.0, false)


## Follows the shape of the road and the ground, a little above them.
func _add_pools(view: TrackView, samples: Array[Vector2]) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var columns := POOL_OFFSETS.size()
	var first := 0
	var rows := ceili(9.0 / view.sample_length())  # samples before and after the lamp
	for lamp in samples:
		var middle := roundi(lamp.x)
		for row in range(-rows, rows + 1):
			for offset in POOL_OFFSETS:
				var at := Vector2(row * view.sample_length(), offset - (OFFSET - ARM)) / POOL_RADIUS
				st.set_uv(at * 0.5 + Vector2(0.5, 0.5))
				st.add_vertex(view.surface_at(view.wrap_sample(middle + row), lamp.y * offset)
						+ Vector3(0, 0.025, 0))
		for row in 2 * rows:
			for k in columns - 1:
				var a := first + row * columns + k
				for index: int in [a, a + columns, a + columns + 1, a, a + columns + 1, a + 1]:
					st.add_index(index)
		first += (2 * rows + 1) * columns
	st.set_material(_glow_material(0.30, false))
	var pools := MeshInstance3D.new()
	pools.mesh = st.commit()
	pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pools)


func _glow_material(strength: float, faces_camera: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/glow.gdshader")
	material.set_shader_parameter("color", LIT_COLOR)
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("faces_camera", faces_camera)
	return material
