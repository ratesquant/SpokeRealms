class_name Roadside
extends Node3D
## Small things right beside the road, which show speed best: grass tufts, flowers, stones
## and wooden fences.
## Placed at random, but always the same for a track.

const TUFTS := 14000         # per mile
const TUFT_NEAR := 3.95      # m from the centre line
const TUFT_FAR := 11.0
const TUFT_VISIBLE := 60.0   # m
const CHUNK := 50.0          # m of the lap drawn as one piece

const FENCE_OFFSET := 4.6    # m from the centre line
const FENCE_STEP := 2.4      # m from post to post
const SHORTEST_FENCE := 4    # pieces
const FENCE_VISIBLE := 220.0 # m
const START_CLEARANCE := 12.0 # m around the start line, for the arch
const WOOD := Color(1.35, 1.25, 1.12)

const FLOWER_VISIBLE := 55.0 # m
const STONE_VISIBLE := 70.0  # m

## Places of fence posts and small things, for the tests.
var fence: Array[Transform3D] = []
var tufts: Array[Transform3D] = []
var flowers: Array[Transform3D] = []
var stones: Array[Transform3D] = []

var _scenery: Scenery
var _view: TrackView
var _part: TrackSection
var _chunks := 0
var _random := RandomNumberGenerator.new()


## Fences keep away from `trees`, which can be null.
func build(track: TrackData, view: TrackView, trees: Trees,
		scenery: Scenery, part: TrackSection) -> void:
	_scenery = scenery
	_view = view
	_part = part
	_chunks = maxi(1, roundi(part.length() / CHUNK))
	_random.seed = hash(track.id + " roadside" + part.key)
	_add_tufts(track, view)
	_add_fences(track, view, trees)
	_add_flowers(track, view)
	_add_stones(track, view)


func _add_tufts(track: TrackData, view: TrackView) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tufts.gdshader")
	material.set_shader_parameter("tuft_map", preload("res://textures/grass/tuft.png"))
	material.set_shader_parameter("variation_map", Clouds.NOISE)
	material.set_shader_parameter("visible_to", TUFT_VISIBLE)
	material.set_shader_parameter("autumn_grass", track.autumn)
	var mesh := _tuft_mesh()
	mesh.surface_set_material(0, material)
	var per_chunk := (_part.to_sample - _part.from_sample) / float(_chunks)
	for chunk in _chunks:
		var places: Array[Transform3D] = []
		for i in int(TUFTS * _part.length() / Units.METERS_PER_MILE / _chunks):
			var side := 1.0 if _random.randf() < 0.5 else -1.0
			# Most stand right at the edge of the road.
			var offset := side * lerpf(TUFT_NEAR, TUFT_FAR, _random.randf() ** 2.2)
			var sample := _part.from_sample + (chunk + _random.randf()) * per_chunk
			if view.is_under_bridge(sample) or not view.is_free(sample, offset):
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
		TrackView.add_group(self, mesh, places, TUFT_VISIBLE + 30.0, false)


## Flowers grow in patches, each patch mostly of one kind (see tufts.gdshader).
func _add_flowers(track: TrackData, view: TrackView) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/tufts.gdshader")
	material.set_shader_parameter("tuft_map", preload("res://textures/flowers/flowers.png"))
	material.set_shader_parameter("variation_map", Clouds.NOISE)
	material.set_shader_parameter("visible_to", FLOWER_VISIBLE)
	material.set_shader_parameter("pictures", 4)
	var mesh := _tuft_mesh()
	mesh.surface_set_material(0, material)
	var wanted := _part.share(track.flower_count)
	var patches := FastNoiseLite.new()
	patches.seed = _random.randi() & 0xffff
	patches.frequency = 0.03
	var chunks := _empty_chunks()
	for attempt in 12 * wanted:
		if flowers.size() >= wanted:
			break
		var sample := _part.from_sample + _random.randf() * (_part.to_sample - _part.from_sample)
		var offset := (1.0 if _random.randf() < 0.5 else -1.0) * lerpf(4.1, 13.0, _random.randf() ** 1.6)
		var at := view.ground_at(sample, offset)
		if patches.get_noise_2d(at.x, at.z) < 0.08 or view.is_under_bridge(sample) \
				or not view.is_free(sample, offset) or _scenery.is_at_house(at, true):
			continue
		var size := _random.randf_range(0.35, 0.6)
		var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)
		flowers.append(place)
		chunks[_chunk(sample)].append(place)
	for places: Array[Transform3D] in chunks:
		TrackView.add_group(self, mesh, places, FLOWER_VISIBLE + 30.0, false)


func _add_stones(track: TrackData, view: TrackView) -> void:
	var chunks := _empty_chunks()
	for i in _part.share(track.roadside_stone_count):
		var sample := _part.from_sample + _random.randf() * (_part.to_sample - _part.from_sample)
		var offset := (1.0 if _random.randf() < 0.5 else -1.0) * lerpf(4.0, 9.0, _random.randf() ** 1.8)
		var at := view.ground_at(sample, offset)
		if view.is_under_bridge(sample) or not view.is_free(sample, offset) or _scenery.is_at_house(at, true):
			continue
		# Small ones at the edge of the road, larger ones further away.
		var size := _random.randf_range(0.06, 0.16) * remap(absf(offset), 4.0, 9.0, 1.0, 3.2)
		var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)
		stones.append(place)
		chunks[_chunk(sample)].append(place)
	for i in chunks.size():
		TrackView.add_group(self, RockMesh.create(i % RockMesh.SHAPES, 1), chunks[i],
				STONE_VISIBLE + 25.0, false)


func _chunk(sample: float) -> int:
	return clampi(int((sample - _part.from_sample) * _chunks / (_part.to_sample - _part.from_sample)), 0, _chunks - 1)


func _empty_chunks() -> Array:
	var chunks: Array = []
	for chunk in _chunks:
		chunks.append([] as Array[Transform3D])
	return chunks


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
	# Its own seed, so that the amount of grass does not move the fences.
	stretches.seed = hash(track.id + " fences") & 0xffff
	stretches.frequency = 0.011
	var chunks := _empty_chunks()
	for side: float in [-1.0, 1.0]:
		var s := _part.from_s + START_CLEARANCE
		var stretch: Array[Transform3D] = []
		while s < _part.to_s - START_CLEARANCE - FENCE_STEP:
			var sample := s / track.length * view.samples
			s += FENCE_STEP
			var from := view.ground_at(sample, side * FENCE_OFFSET)
			var to := view.ground_at(s / track.length * view.samples, side * FENCE_OFFSET)
			if stretches.get_noise_2d(s, side * 500.0) > 0.1 and not view.is_under_bridge(sample) \
					and view.is_free(sample, side * FENCE_OFFSET) \
					and not _scenery.is_at_house((from + to) / 2.0, true) \
					and (trees == null or trees.has_room_for_fence((from + to) / 2.0)):
				# Skewed instead of turned, so the posts stay vertical on slopes.
				stretch.append(Transform3D(Basis(Vector3.UP.cross(from - to).normalized(), Vector3.UP,
						(from - to) / FENCE_STEP), from))
				continue
			_keep_stretch(stretch, chunks)
			stretch.clear()
		_keep_stretch(stretch, chunks)
	var rail := Vector3(0.05, 0.13, FENCE_STEP)
	var piece := PropMesh.new(1.1) \
			.box(Vector3(0.12, 1.55, 0.12), Vector3(0, 0.36, 0), 0.8) \
			.box(rail, Vector3(0, 0.9, -FENCE_STEP / 2.0)) \
			.box(rail, Vector3(0, 0.5, -FENCE_STEP / 2.0)) \
			.commit("wood", WOOD)
	for places: Array[Transform3D] in chunks:
		TrackView.add_group(self, piece, places, FENCE_VISIBLE, true)


func _keep_stretch(stretch: Array[Transform3D], chunks: Array) -> void:
	if stretch.size() < SHORTEST_FENCE:
		return
	for place in stretch:
		fence.append(place)
		chunks[_chunk(_view.along_road(place.origin).x)].append(place)
