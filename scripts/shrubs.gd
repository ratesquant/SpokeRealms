class_name Shrubs
extends Node3D
## Shrubs beside the road, some in blossom. Much cheaper than trees, because they cover few
## pixels: one mesh of 28 cards with twigs, drawn many times.

const VISIBLE := 150.0       # m
const NEAREST := 5.4         # m from the centre line
const FURTHEST := 13.0
const CARDS := 28
const VINE_CARDS := 14       # smaller, and there are many
const APART := 1.3           # m between the middles
const CHUNK := 50.0          # m of the lap drawn as one piece
const PICTURES := 4          # in twigs.png; the autumn colors use the green one
const VINES_FROM := 5.8      # m from the centre line
const VINES_TO := 18.0
const VINES := 13            # in a row
const VINE_SIZE := Vector3(0.52, 0.86, 0.52)
const POST := Color("6f5a43")
const AUTUMN: Dictionary[String, Color] = {"golden": Color("d8a032"), "rust": Color("b04a24")}
## As in tools/make_shrub_twigs.gd.
const BLOSSOMS: Array[Color] = [Color("f4f2ea"), Color("ea74a4"), Color("9a6ad2")]

## Real flowers: width and height at their usual size (1 = as the others). They look like
## textures/shrubs/<kind>.png, made by tools/make_flowering_shrub_twigs.gd.
const FLOWERING: Dictionary[String, Vector2] = {
	"hydrangea_blue": Vector2(0.72, 0.72), "hydrangea_pink": Vector2(0.72, 0.72),
	"rhododendron_purple": Vector2(0.98, 1.0), "rhododendron_pink": Vector2(0.98, 1.0),
	"camellia_red": Vector2(0.78, 1.15), "camellia_white": Vector2(0.78, 1.15)}
## In gardens and at the bridge: low ones below the windows, and tall ones at the corners.
const LOW: Array[String] = ["hydrangea_blue", "hydrangea_pink"]
const TALL: Array[String] = ["rhododendron_purple", "rhododendron_pink", "camellia_red", "camellia_white"]
const GARDEN_REACH := 32.0   # m from the road to the middle of a house with a garden
const DOOR := 2.75           # m to each side without shrubs
const EDGE := 3.75           # m from the centre line to the edge of a shrub

static var _meshes: Dictionary[Vector2i, ArrayMesh] = {}

## For the tests.
var placed: Array[Transform3D] = []
var in_gardens := 0          # the last ones, at houses and the bridge

var _grid := PlaceGrid.new()


func build(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection) -> void:
	for zone in track.zones:
		var from := maxf(zone.from * view.samples, part.from_sample)
		var to := minf(zone.to * view.samples, part.to_sample)
		if zone.shrub_count > 0 and to > from:
			if zone.shrub_rows:
				_plant_vines(track, view, scenery, part, zone, from, to)
			else:
				_plant(track, view, scenery, part, zone, from, to)
	var before := placed.size()
	for house in scenery.placed["house"].size():
		_plant_garden(track, view, scenery, part, house)
	_plant_at_bridge(track, view, scenery, part)
	in_gardens = placed.size() - before


## Along the walls of a house, to hide where they meet the ground.
func _plant_garden(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection, number: int) -> void:
	var house: Transform3D = scenery.placed["house"][number]
	var shape := scenery.house_shapes[number]
	if HouseMesh.is_small(shape) or view.road_distance(house.origin) > GARDEN_REACH:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s garden %d%s" % [track.id, number, part.key])
	var low := LOW[random.randi() % LOW.size()]
	var tall := TALL[random.randi() % TALL.size()]
	var half := HouseMesh.SIZES[shape] / 2.0
	var groups: Dictionary[int, Array] = {}
	for side: float in [-1.0, 1.0]:
		_plant_one(view, scenery, random, tall, house * Vector3(side * (half.x + 0.55), 0, -half.y - 0.1), groups)
		var x := DOOR
		while x < half.x - 0.6:
			if random.randf() < 0.88:
				_plant_one(view, scenery, random, low, house * Vector3(side * x, 0, -half.y - 0.6), groups)
			x += random.randf_range(1.0, 1.35)
		var z := -half.y + 1.6
		while z < half.y:
			if random.randf() < 0.75:
				_plant_one(view, scenery, random, low if random.randf() < 0.6 else tall,
						house * Vector3(side * (half.x + 0.6), 0, z), groups)
			z += random.randf_range(1.2, 1.9)
	for kind in groups:
		TrackView.add_group(self, _mesh(kind), groups[kind], VISIBLE, true)


## Up the slopes on both sides, on the face that the rider sees.
func _plant_at_bridge(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection) -> void:
	if view.distance_to_bridge(0.0) == INF:
		return
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " bridge shrubs")
	var groups: Dictionary[int, Array] = {}
	for side: float in [-1.0, 1.0]:
		var x := Bridge.OPENING + 0.7
		while x < Bridge.HALF_LENGTH - 2.0:
			var at := view.at_bridge(side * x, Bridge.HALF_DEPTH + random.randf_range(0.7, 1.1))
			if part.owns(view, at):
				_plant_one(view, scenery, random, TALL[random.randi() % TALL.size()], at, groups)
			var before := view.at_bridge(side * (x + 0.6), Bridge.HALF_DEPTH + random.randf_range(2.1, 2.8))
			if part.owns(view, before) and random.randf() < 0.6:
				_plant_one(view, scenery, random, LOW[random.randi() % LOW.size()], before, groups)
			x += random.randf_range(1.25, 1.8)
	for kind in groups:
		TrackView.add_group(self, _mesh(kind), groups[kind], VISIBLE, true)


func _plant_one(view: TrackView, scenery: Scenery, random: RandomNumberGenerator, name: String, at: Vector3,
		groups: Dictionary[int, Array]) -> void:
	at = view.on_ground(at)
	var size := FLOWERING[name] * random.randf_range(0.85, 1.12)
	var turn := random.randf() * TAU
	if view.road_distance(at) < EDGE + 0.95 * size.x or scenery.is_at_house(at, true) or is_taken(at, 0.85) \
			or (scenery.trees != null and scenery.trees.nearest_trunk(at) < 0.8):
		return
	var place := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size.x, size.y, size.x)), at)
	_grid.add(at, placed.size())
	placed.append(place)
	groups.get_or_add(TrackZone.SHRUBS.find(name), [] as Array[Transform3D]).append(place)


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
			if zone.is_field(offset) or scenery.is_at_house(at, true, 1.2) or is_taken(at) \
					or (scenery.trees != null and scenery.trees.nearest_trunk(at) < 1.0):
				continue
			var usual: Vector2 = FLOWERING.get(TrackZone.SHRUBS[kind], Vector2.ONE)
			var turn := Basis(Vector3.UP, random.randf() * TAU) \
					.scaled(Vector3(size * usual.x, size * usual.y * random.randf_range(0.8, 1.15), size * usual.x))
			var place := Transform3D(turn, at)
			_grid.add(at, placed.size())
			placed.append(place)
			count += 1
			var key := Vector2i(kind, mini(chunks - 1, int((beside - from) / (to - from) * chunks)))
			groups.get_or_add(key, [] as Array[Transform3D]).append(place)
	for key in groups:
		TrackView.add_group(self, _mesh(key.x), groups[key], VISIBLE, true)


## Rows that point away from the road, so they open one by one while riding past.
func _plant_vines(track: TrackData, view: TrackView, scenery: Scenery, part: TrackSection, zone: TrackZone,
		from: float, to: float) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash("%s vines %.4f%s" % [track.id, zone.from, part.key])
	var step := (zone.to - zone.from) * view.samples * 2.0 * VINES / zone.shrub_count  # samples between rows
	var chunks := maxi(1, roundi((to - from) * view.sample_length() / CHUNK))
	var groups: Dictionary[Vector2i, Array] = {}  # by kind and chunk
	var posts: Array[Transform3D] = []
	var sample := from + step / 2.0
	while sample < to:
		var kind := TrackZone.SHRUBS.find(zone.shrubs[random.randi() % zone.shrubs.size()])
		for side: float in [-1.0, 1.0]:
			for i in VINES:
				var offset := side * lerpf(VINES_FROM, VINES_TO, i / (VINES - 1.0))
				var at := view.ground_at(sample, offset)
				if view.distance_to_bridge(sample) < 6.0 or not view.is_free(sample, offset) \
						or scenery.is_at_house(at, true, 1.0):
					continue
				if i % 6 == 0:
					posts.append(Transform3D(view.facing(sample), at))
				var place := Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(
						VINE_SIZE * random.randf_range(0.88, 1.12)), at)
				_grid.add(at, placed.size())
				placed.append(place)
				var key := Vector2i(kind, mini(chunks - 1, int((sample - from) / (to - from) * chunks)))
				groups.get_or_add(key, [] as Array[Transform3D]).append(place)
		sample += step
	for key in groups:
		TrackView.add_group(self, _mesh(key.x, VINE_CARDS), groups[key], VISIBLE, false)
	TrackView.add_group(self, LowPoly.new().add_box(Vector3(0.09, 1.9, 0.09), Vector3(0, 0.75, 0), POST).commit(),
			posts, VISIBLE, false)


## True if a shrub stands less than `apart` m away.
func is_taken(at: Vector3, apart := APART) -> bool:
	for i in _grid.near(at):
		if placed[i].origin.distance_to(at) < apart:
			return true
	return false


## A dome of twigs that point outward, lit like one round shape.
static func _mesh(kind: int, cards := CARDS) -> ArrayMesh:
	var key := Vector2i(kind, cards)
	if key in _meshes:
		return _meshes[key]
	var name := TrackZone.SHRUBS[kind]
	var is_photo := name in FLOWERING
	var picture := kind if kind < PICTURES else 0
	var pictures := 2 if is_photo else PICTURES
	var random := RandomNumberGenerator.new()
	random.seed = 7 + kind
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for card in cards:
		# Evenly over a dome.
		var height := 1.0 - 0.96 * (card + 0.5) / cards
		var flat := sqrt(1.0 - height * height)
		var angle := card * 2.39996 + random.randf_range(-0.2, 0.2)
		var out := Vector3(cos(angle) * flat, height, sin(angle) * flat)
		var up := (out * 0.75 + Vector3.UP * 0.8).normalized()
		var side := up.cross(out)
		side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
		side = side.rotated(up, random.randf_range(-0.5, 0.5))
		var size := random.randf_range(0.85, 1.1) * (1.0 if cards == CARDS else 1.2)
		var foot := Vector3(out.x * 0.42, out.y * 0.55 - 0.1, out.z * 0.42) - up * 0.15
		var shade := random.randf()
		if is_photo:
			picture = card % 2
		var corners: Array[Vector3] = [foot - side * size / 2.0, foot + side * size / 2.0,
				foot + side * size / 2.0 + up * size, foot - side * size / 2.0 + up * size]
		for i: int in [0, 1, 2, 0, 2, 3]:
			var is_top := i >= 2
			st.set_color(Color(lerpf(0.55, 1.0, height) * (1.0 if is_top else 0.62), 0.35 if is_top else 0.0, shade))
			st.set_normal((out + Vector3.UP * 0.5).normalized())
			st.set_uv(Vector2((picture + (1.0 if i in [1, 2] else 0.0)) / pictures, 0.0 if is_top else 1.0))
			st.add_vertex(corners[i])
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/shrubs.gdshader")
	material.set_shader_parameter("twig_map", load("res://textures/shrubs/%s.png" % name) if is_photo
			else preload("res://textures/shrubs/twigs.png"))
	if is_photo:
		material.set_shader_parameter("is_photo", 1.0)
	elif name in AUTUMN:
		material.set_shader_parameter("autumn", 1.0)
		material.set_shader_parameter("autumn_color", AUTUMN[name])
	elif kind > 0:
		material.set_shader_parameter("has_blossom", 1.0)
		material.set_shader_parameter("blossom", BLOSSOMS[kind - 1])
	st.set_material(material)
	st.index()
	_meshes[key] = st.commit()
	return _meshes[key]
