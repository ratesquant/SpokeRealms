class_name Roadside
extends Node3D
## Small things right beside the road, which show speed best: grass tufts and wooden fences.
## Placed at random, but always the same for a track.

const TUFTS := 7000
const TUFT_NEAR := 3.95      # m from the centre line
const TUFT_FAR := 11.0
const TUFT_VISIBLE := 60.0   # m
const CHUNKS := 32           # parts of the lap that are drawn separately

const FENCE_OFFSET := 4.6    # m from the centre line
const FENCE_STEP := 2.4      # m from post to post
const SHORTEST_FENCE := 4    # pieces
const FENCE_VISIBLE := 220.0 # m
const START_CLEARANCE := 12.0 # m around the start line, for the arch
const WOOD := Color("7d7061")

## Places of fence posts and tufts, for the tests.
var fence: Array[Transform3D] = []
var tufts: Array[Transform3D] = []

var _scenery: Scenery
var _random := RandomNumberGenerator.new()


## Fences keep away from `trees`, which can be null.
func build(track: TrackData, view: TrackView, trees: Trees,
		scenery: Scenery) -> void:
	_scenery = scenery
	_random.seed = hash(track.id + " roadside")
	_add_tufts(view)
	_add_fences(track, view, trees)


func _add_tufts(view: TrackView) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tufts.gdshader")
	material.set_shader_parameter("tuft_map", preload("res://textures/grass/tuft.png"))
	material.set_shader_parameter("variation_map", Clouds.NOISE)
	material.set_shader_parameter("visible_to", TUFT_VISIBLE)
	var mesh := _tuft_mesh()
	mesh.surface_set_material(0, material)
	var per_chunk := TrackView.SAMPLES / float(CHUNKS)
	for chunk in CHUNKS:
		var places: Array[Transform3D] = []
		for i in TUFTS / CHUNKS:
			var side := 1.0 if _random.randf() < 0.5 else -1.0
			# Most stand right at the edge of the road.
			var offset := side * lerpf(TUFT_NEAR, TUFT_FAR, _random.randf() ** 2.2)
			var sample := (chunk + _random.randf()) * per_chunk
			if view.is_under_bridge(sample):
				continue
			var size := _random.randf_range(0.28, 0.6)
			var turn := _random.randf() * TAU
			var height := size * _random.randf_range(0.7, 1.1)
			var at := view.ground_at(sample, offset)
			if _scenery.is_at_house(at, false):
				continue
			places.append(Transform3D(Basis(Vector3.UP, turn).scaled(
					Vector3(size, height, size)), at))
		tufts.append_array(places)
		_add_group(mesh, places, TUFT_VISIBLE + 30.0, false)


## Two crossed cards.
func _tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for turn: float in [0.0, PI / 2.0]:
		var side := Vector3.RIGHT.rotated(Vector3.UP, turn) * 0.5
		var corners: Array[Vector3] = [-side, side, side + Vector3.UP, -side + Vector3.UP]
		var uvs: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uvs[i])
			st.add_vertex(corners[i] - Vector3(0, 0.04, 0))
	return st.commit()


func _add_fences(track: TrackData, view: TrackView, trees: Trees) -> void:
	var stretches := FastNoiseLite.new()
	stretches.seed = _random.randi() & 0xffff
	stretches.frequency = 0.011
	var chunks: Array = []
	for chunk in CHUNKS:
		chunks.append([] as Array[Transform3D])
	for side: float in [-1.0, 1.0]:
		var s := START_CLEARANCE
		var stretch: Array[Transform3D] = []
		while s < track.length - START_CLEARANCE - FENCE_STEP:
			var sample := s / track.length * TrackView.SAMPLES
			s += FENCE_STEP
			var from := view.ground_at(sample, side * FENCE_OFFSET)
			var to := view.ground_at(s / track.length * TrackView.SAMPLES, side * FENCE_OFFSET)
			if stretches.get_noise_2d(s, side * 500.0) > 0.1 and not view.is_under_bridge(sample) \
					and not _scenery.is_at_house((from + to) / 2.0, true) \
					and (trees == null or trees.has_room_for_fence((from + to) / 2.0)):
				# Skewed instead of turned, so the posts stay vertical on slopes.
				stretch.append(Transform3D(Basis(Vector3.UP.cross(from - to).normalized(), Vector3.UP,
						(from - to) / FENCE_STEP), from))
				continue
			_keep_stretch(stretch, chunks)
			stretch.clear()
		_keep_stretch(stretch, chunks)
	var piece := LowPoly.new() \
			.add_box(Vector3(0.11, 1.5, 0.11), Vector3(0, 0.35, 0), WOOD.darkened(0.15)) \
			.add_box(Vector3(0.05, 0.13, FENCE_STEP), Vector3(0, 0.9, -FENCE_STEP / 2.0), WOOD) \
			.add_box(Vector3(0.05, 0.13, FENCE_STEP), Vector3(0, 0.5, -FENCE_STEP / 2.0), WOOD) \
			.commit()
	for places: Array[Transform3D] in chunks:
		_add_group(piece, places, FENCE_VISIBLE, true)


func _keep_stretch(stretch: Array[Transform3D], chunks: Array) -> void:
	if stretch.size() < SHORTEST_FENCE:
		return
	for place in stretch:
		fence.append(place)
		var turn := fposmod(atan2(-place.origin.z, place.origin.x), TAU) / TAU
		chunks[int(turn * CHUNKS) % CHUNKS].append(place)


func _add_group(mesh: Mesh, places: Array[Transform3D], visible_to: float, shadows: bool) -> void:
	if places.is_empty():
		return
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
	add_child(instance)
