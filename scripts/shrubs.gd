class_name Shrubs
extends Node3D
## Shrubs beside the road, some in blossom. Much cheaper than trees, because they cover few
## pixels: one mesh of 28 cards with twigs, drawn many times.

const VISIBLE := 150.0       # m
const NEAREST := 5.4         # m from the centre line
const FURTHEST := 13.0
const CARDS := 28
const APART := 1.3           # m between the middles
const CHUNK := 50.0          # m of the lap drawn as one piece
## As in tools/make_shrub_twigs.gd.
const BLOSSOMS: Array[Color] = [Color("f4f2ea"), Color("ea74a4"), Color("9a6ad2")]

static var _meshes: Dictionary[int, ArrayMesh] = {}

## For the tests.
var placed: Array[Transform3D] = []

var _grid := PlaceGrid.new()


func build(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection) -> void:
	for zone in track.zones:
		var from := maxf(zone.from * view.samples, part.from_sample)
		var to := minf(zone.to * view.samples, part.to_sample)
		if zone.shrub_count > 0 and to > from:
			_plant(track, view, scenery, part, zone, from, to)


func _plant(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection, zone: TrackZone,
		from: float, to: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s shrubs %.4f%s" % [track.id, zone.from, part.key])
	var wanted := roundi(zone.shrub_count * (to - from) / ((zone.to - zone.from) * view.samples))
	var chunks := maxi(1, roundi((to - from) * view.sample_length() / CHUNK))
	var groups: Dictionary[Vector2i, Array] = {}  # by kind and chunk
	var count := 0
	for attempt in 12 * wanted:
		if count >= wanted:
			break
		# In small groups of one kind.
		var sample := random.randf_range(from, to)
		var side := 1.0 if random.randf() < 0.5 else -1.0
		var middle := lerpf(NEAREST + 0.6, FURTHEST, random.randf() ** 1.8)
		var kind := TrackZone.SHRUBS.find(zone.shrubs[random.randi() % zone.shrubs.size()])
		for i in mini(wanted - count, random.randi_range(1, 4)):
			var beside := sample + random.randf_range(-2.4, 2.4) / view.sample_length()
			var offset := side * maxf(NEAREST, middle + random.randf_range(-1.4, 1.4))
			var size := random.randf_range(0.7, 1.3)
			if beside < from or beside >= to or view.distance_to_bridge(beside) < 6.0 or not view.is_free(beside, offset):
				continue
			var at := view.ground_at(beside, offset)
			if zone.is_field(offset) or scenery.is_at_house(at, true, 1.2) or _is_taken(at) \
					or (scenery.trees != null and scenery.trees.nearest_trunk(at) < 1.0):
				continue
			var turn := Basis(Vector3.UP, random.randf() * TAU) \
					.scaled(Vector3(size, size * random.randf_range(0.8, 1.15), size))
			var place := Transform3D(turn, at)
			_grid.add(at, placed.size())
			placed.append(place)
			count += 1
			var key := Vector2i(kind, mini(chunks - 1, int((beside - from) / (to - from) * chunks)))
			groups.get_or_add(key, [] as Array[Transform3D]).append(place)
	for key in groups:
		TrackView.add_group(self, _mesh(key.x), groups[key], VISIBLE, true)


func _is_taken(at: Vector3) -> bool:
	for i in _grid.near(at):
		if placed[i].origin.distance_to(at) < APART:
			return true
	return false


## A dome of twigs that point outward, lit like one round shape.
static func _mesh(kind: int) -> ArrayMesh:
	if kind in _meshes:
		return _meshes[kind]
	var random := RandomNumberGenerator.new()
	random.seed = 7 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for card in CARDS:
		# Evenly over a dome.
		var height := 1.0 - 0.96 * (card + 0.5) / CARDS
		var flat := sqrt(1.0 - height * height)
		var angle := card * 2.39996 + random.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
		var up := (out * 0.75 + Vector3.UP * 0.8).normalized()
		var side := up.cross(out)
		side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
		side = side.rotated(up, random.randf_range(-0.5, 0.5))
		var size := random.randf_range(0.85, 1.1)
		var foot := Vector3(out.x * 0.42, out.y * 0.55 - 0.1, out.z * 0.42) - up * 0.15
		var shade := random.randf()
		var corners: Array[Vector3] = [foot - side * size / 2.0, foot + side * size / 2.0,
				foot + side * size / 2.0 + up * size, foot - side * size / 2.0 + up * size]
		for i: int in [0, 1, 2, 0, 2, 3]:
			var is_top := i >= 2
			st.set_color(Color(lerpf(0.55, 1.0, height) * (1.0 if is_top else 0.62), 0.35 if is_top else 0.0, shade))
			st.set_normal((out + Vector3.UP * 0.5).normalized())
			st.set_uv(Vector2((kind + (1.0 if i in [1, 2] else 0.0)) / TrackZone.SHRUBS.size(), 0.0 if is_top else 1.0))
			st.add_vertex(corners[i])
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/shrubs.gdshader")
	material.set_shader_parameter("twig_map", preload("res://textures/shrubs/twigs.png"))
	if kind > 0:
		material.set_shader_parameter("has_blossom", 1.0)
		material.set_shader_parameter("blossom", BLOSSOMS[kind - 1])
	st.set_material(material)
	st.index()
	_meshes[kind] = st.commit()
	return _meshes[kind]
