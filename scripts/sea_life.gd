class_name SeaLife
extends Node3D
## Corals, rocks, seagrass, palms and animals of one section of an undersea track. The amounts come
## from the SeaZones, and each animal from a SeaAnimal. Always the same for a track.

const NEAREST := 5.5         # m from the centre line, outside the tube
const CLEAR := 4.8           # m, nothing comes nearer than this
const CORALS_TO := 30.0
const CHUNK := 25.0          # m of the lap drawn as one group
## Further away than this (from the middle of the group) corals have few triangles and no shadow.
const DETAILS_WITHIN := 24.0 # m
const PALM_DETAILS := Vector2(26.0, 75.0)  # m, where the lighter versions of a palm begin
const BOULDERS: Array[int] = [1, 3, 6, 9]  # few shapes, so few groups are needed
const CORAL_VISIBLE := 125.0 # m
const GRASS_VISIBLE := 60.0
const PATCH := 15.0          # m, size of the reefs, with sand between them

## size: smallest and largest, times the size of the model. sway: m per m of height.
const CORALS: Dictionary[String, Dictionary] = {
	"staghorn": {"size": Vector2(0.9, 2.4), "painted": 1.0, "sway": 0.0},
	"brain": {"size": Vector2(0.6, 2.0), "sunk": 0.3, "painted": 1.0, "sway": 0.0},
	"elkhorn": {"size": Vector2(0.9, 2.2), "painted": 0.75, "sway": 0.0},
	"table": {"size": Vector2(0.9, 2.3), "painted": 0.8, "sway": 0.0},
	"sea_fan": {"size": Vector2(0.8, 2.1), "painted": 0.7, "sway": 0.05},
	"tube_sponge": {"size": Vector2(0.8, 2.2), "painted": 0.55, "sway": 0.0},
}
const COLORS: Array[Color] = [Color(0.95, 0.20, 0.17), Color(1.0, 0.42, 0.06), Color(0.95, 0.68, 0.10),
		Color(0.62, 0.17, 0.72), Color(0.95, 0.25, 0.52), Color(0.20, 0.62, 0.36), Color(0.14, 0.38, 0.88)]
const STARFISH_COLORS: Array[Color] = [Color(1.0, 0.45, 0.2), Color(0.85, 0.2, 0.25), Color(0.35, 0.45, 0.95), Color(0.95, 0.75, 0.3)]
const GRASS_COLORS: Array[Color] = [Color(0.34, 0.72, 0.22), Color(0.55, 0.78, 0.20), Color(0.22, 0.60, 0.34)]

## Of the shader swim.gdshader. brightness evens out the pictures.
const ANIMALS: Dictionary[String, Dictionary] = {
	"sardine": {"body": 0.34, "beats": 3.2, "wiggle": 0.03, "brightness": 1.5},
	"blue_tang": {"body": 0.42, "beats": 2.0, "wiggle": 0.03, "brightness": 1.2},
	"butterflyfish": {"body": 0.36, "beats": 1.8, "wiggle": 0.022, "brightness": 1.1},
	"parrotfish": {"body": 0.75, "beats": 1.5, "wiggle": 0.05, "brightness": 1.1},
	"turtle": {"body": 1.3, "beats": 0.32, "flap": 0.26, "half_span": 0.67, "roll": 0.3, "brightness": 1.3},
	"manta": {"body": 3.8, "beats": 0.22, "flap": 0.75, "half_span": 2.3, "roll": 0.45, "brightness": 1.2},
	"reef_shark": {"body": 1.7, "beats": 0.8, "wiggle": 0.12, "brightness": 1.0},
}

static var _meshes: Dictionary[String, Mesh] = {}

## Where everything stands, by kind, for the tests.
var placed: Dictionary[String, Array] = {}
var schools: Array[MultiMeshInstance3D] = []

var _view: TrackView
var _part: TrackSection
var _random := RandomNumberGenerator.new()
var _patches := FastNoiseLite.new()
var _groups: Dictionary[String, Array] = {}  # places and colors by "kind chunk"


func build(track: TrackData, view: TrackView, part: TrackSection) -> void:
	_view = view
	_part = part
	_random.seed = hash(track.id + " sea" + part.key)
	_patches.seed = hash(track.id + " reef") & 0xffff
	_patches.frequency = 1.0 / PATCH
	_patches.fractal_octaves = 2
	for zone in track.sea_zones:
		var from := maxf(zone.from * track.length, part.from_s)
		var to := minf(zone.to * track.length, part.to_s)
		if to > from:
			_fill(zone, from, to)
	_show()
	for animal in track.sea_animals:
		var s := animal.at * track.length
		if s >= part.from_s and s < part.to_s:
			_add_animal(animal, s / track.length * view.samples)


func _fill(zone: SeaZone, from: float, to: float) -> void:
	var hundreds := (to - from) / 100.0
	for i in roundi(zone.rocks * hundreds):
		_place_rock(zone, from, to)
	for i in roundi(zone.corals * hundreds):
		_place_coral(zone, from, to)
	for i in roundi(zone.seagrass * hundreds):
		var at := _find(from, to, 4.9, 20.0, 1.3, -0.25)
		if at.is_finite() and at.y < -0.8:
			var size := _random.randf_range(0.55, 1.25)
			var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size * 1.1, minf(size, -at.y - 0.2), size * 1.1))
			_keep("seagrass", Transform3D(turn, at), _pick(GRASS_COLORS))
	for i in roundi(zone.starfish * hundreds):
		var at := _find(from, to, 4.9, 9.0, 1.2, -2.0)
		if at.is_finite() and at.y < -0.3:
			_keep("starfish", _on_slope(at, _random.randf_range(0.7, 1.4), 0.03), _pick(STARFISH_COLORS))
	for i in roundi(zone.palms * hundreds):
		var at := _find(from, to, 7.5, 60.0, 1.5, -2.0)
		if at.is_finite() and at.y > 0.9 and _is_free("palm", at, 3.2):
			var lean := Basis(Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU), _random.randf_range(0.02, 0.16))
			var size := _random.randf_range(0.75, 1.25)
			_keep("palm", Transform3D(lean * Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at - Vector3(0, 0.15, 0)), Color.WHITE)
	for i in roundi(zone.beach_rocks * hundreds):
		var at := _find(from, to, 6.5, 45.0, 1.3, -2.0)
		if at.is_finite() and at.y > -0.8:
			_keep_rock(at, _random.randf_range(0.25, 1.0))
	for i in roundi(zone.shafts * hundreds):
		var at := _find(from, to, 8.0, 40.0, 1.0, -2.0)
		if at.is_finite() and at.y < -3.0:
			_keep("shaft", Transform3D(Basis(), at), Color.WHITE)
	for i in roundi(zone.bubbles * hundreds):
		var at := _find(from, to, 5.3, 8.0, 1.0, -2.0)
		if at.is_finite() and at.y < -3.0:
			for k in 26:
				_keep("bubble", Transform3D(Basis(), at), Color(_random.randf(), _random.randf(), _random.randf(), _random.randf()))


## A free place on the ground, INF if none was found. closer: more than 1 puts more near the road.
## reef: only where the noise of the patches is above this.
func _find(from: float, to: float, nearest: float, furthest: float, closer: float, reef: float) -> Vector3:
	for attempt in 6:
		var sample := _random.randf_range(from, to) / _view.sample_length()
		var side := -1.0 if _random.randf() < 0.5 else 1.0
		var offset := side * lerpf(nearest, furthest, _random.randf() ** closer)
		var at := _view.ground_at(sample, offset)
		if _patches.get_noise_2d(at.x, at.z) > reef and _view.road_distance(at) >= nearest - 0.05 and _part.owns(_view, at):
			return at
	return Vector3.INF


func _place_coral(zone: SeaZone, from: float, to: float) -> void:
	var at := _find(from, to, NEAREST + 0.7, CORALS_TO, 2.0, -0.12)
	if not at.is_finite() or zone.kinds.is_empty():
		return
	# One reef has mostly one kind.
	var here := _patches.get_noise_2d(at.x * 0.45 + 900.0, at.z * 0.45) + _random.randf_range(-0.28, 0.28)
	var kind := zone.kinds[clampi(int((here * 0.9 + 0.5) * zone.kinds.size()), 0, zone.kinds.size() - 1)]
	_keep_coral(zone, kind, at)


func _keep_coral(zone: SeaZone, kind: String, at: Vector3) -> void:
	var range_of: Vector2 = CORALS[kind]["size"]
	var size := lerpf(range_of.x, range_of.y, _random.randf() ** 1.4)
	var height := mesh_of(kind).get_aabb().end.y
	size = minf(size, (-at.y - 0.35) / height)
	size = minf(size, (_view.road_distance(at) - CLEAR) / _reach(kind))
	if size < 0.5 * range_of.x or not _is_free("coral", at, 0.62 * size):
		return
	var colors: Array = COLORS if zone.colors.is_empty() else Array(zone.colors)
	var place := _on_slope(at, size, CORALS[kind].get("sunk", 0.06))
	_keep(kind, place, _pick(colors).lightened(_random.randf_range(0.0, 0.12)))
	_list("coral").append(place)


## Large ones carry corals.
func _place_rock(zone: SeaZone, from: float, to: float) -> void:
	var size := _random.randf_range(0.7, 3.4)
	var at := _find(from, to, NEAREST + BoulderMesh.REACH * size, CORALS_TO + 6.0, 1.3, -0.15)
	if not at.is_finite() or at.y > -1.5 or not _is_free("rock", at, size):
		return
	size = minf(size, (-at.y - 0.8) / 1.2)
	var top := _keep_rock(at, size)
	if size < 1.1 or zone.kinds.is_empty():
		return
	for i in _random.randi_range(1, 3):
		var turn := _random.randf() * TAU
		var out := _random.randf_range(0.0, 0.35) * size
		_keep_coral(zone, zone.kinds[_random.randi() % zone.kinds.size()],
				Vector3(at.x + cos(turn) * out, top.end.y - 0.22 * top.size.y, at.z + sin(turn) * out))


## Returns the space it takes.
func _keep_rock(at: Vector3, size: float) -> AABB:
	var upright := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)
	var shape: int = BOULDERS[_random.randi() % BOULDERS.size()]
	var tilt := Basis(Vector3.RIGHT, _random.randf_range(-0.2, 0.2)) * Basis(Vector3.BACK, _random.randf_range(-0.2, 0.2))
	var stretch := Vector3(_random.randf_range(0.85, 1.2), _random.randf_range(0.8, 1.4), _random.randf_range(0.85, 1.2))
	var sunk := -_random.randf_range(0.15, 0.35) * stretch.y * BoulderMesh.create(shape).get_aabb().size.y
	var place := Transform3D(Basis(Quaternion(Vector3.UP, _up(at))) * upright.basis, at) \
			* Transform3D(tilt * Basis.from_scale(stretch), Vector3(0, sunk, 0))
	_keep("boulder_%d" % shape, place, Color.WHITE)
	_list("rock").append(upright)
	return place * BoulderMesh.create(shape).get_aabb()


## m to the side at size 1.
static func _reach(kind: String) -> float:
	var box := mesh_of(kind).get_aabb()
	return maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))


func _on_slope(at: Vector3, size: float, sink: float) -> Transform3D:
	var tilt := Basis(Quaternion(Vector3.UP, _up(at)))
	return Transform3D(tilt * Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at - Vector3(0, sink * size, 0))


func _up(at: Vector3) -> Vector3:
	var x := _view.on_ground(at + Vector3(0.6, 0, 0)).y - _view.on_ground(at - Vector3(0.6, 0, 0)).y
	var z := _view.on_ground(at + Vector3(0, 0, 0.6)).y - _view.on_ground(at - Vector3(0, 0, 0.6)).y
	return Vector3(-x, 1.2, -z).normalized()


func _is_free(kind: String, at: Vector3, space: float) -> bool:
	return not _list(kind).any(func(other: Transform3D) -> bool: return other.origin.distance_to(at) < space)


func _list(kind: String) -> Array:
	if kind not in placed:
		placed[kind] = []
	return placed[kind]


func _pick(colors: Array) -> Color:
	return colors[_random.randi() % colors.size()]


func _keep(kind: String, place: Transform3D, color: Color) -> void:
	var chunk := int(_view.along_road(place.origin).x * _view.sample_length() / CHUNK)
	var key := "%s %d" % [kind, chunk]
	if key not in _groups:
		_groups[key] = [[] as Array[Transform3D], [] as Array[Color]]
	_groups[key][0].append(place)
	_groups[key][1].append(color)
	if kind not in ["bubble"] and not kind.begins_with("boulder"):
		_list(kind).append(place)


func _show() -> void:
	for key in _groups:
		var kind := key.get_slice(" ", 0)
		var places: Array[Transform3D] = _groups[key][0]
		var colors: Array[Color] = _groups[key][1]
		if kind == "palm":
			_show_palms(places)
			continue
		var group := MultiMeshInstance3D.new()
		group.multimesh = _many(mesh_of(kind), places, colors, kind == "bubble")
		group.material_override = material_of(kind)
		group.visibility_range_end = GRASS_VISIBLE if kind in ["seagrass", "bubble", "starfish"] else CORAL_VISIBLE
		if kind in ["shaft", "bubble"]:
			group.custom_aabb = AABB(places[0].origin, Vector3.ZERO).merge(group.multimesh.get_aabb()).grow(24.0)
		if kind in ["seagrass", "shaft", "bubble", "starfish"]:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
		if kind in CORALS:
			group.visibility_range_end = DETAILS_WITHIN
			var far := MultiMeshInstance3D.new()
			far.multimesh = _many(mesh_of(kind + "_far"), places, colors, false)
			far.material_override = far_material(kind)
			far.visibility_range_begin = DETAILS_WITHIN
			far.visibility_range_end = CORAL_VISIBLE
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(far)
	_groups.clear()


## is_custom: the colors are numbers for the shader.
func _many(mesh: Mesh, places: Array[Transform3D], colors: Array[Color], is_custom: bool) -> MultiMesh:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not is_custom
	multimesh.use_custom_data = is_custom
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
		if is_custom:
			multimesh.set_instance_custom_data(i, colors[i])
		else:
			multimesh.set_instance_color(i, colors[i])
	return multimesh


## One by one, because they are large and seen from far away.
func _show_palms(places: Array[Transform3D]) -> void:
	for place in places:
		for level: Array in [["palm", 0.0, PALM_DETAILS.x], ["palm_far", PALM_DETAILS.x, PALM_DETAILS.y], ["palm_furthest", PALM_DETAILS.y, 0.0]]:
			var palm := MeshInstance3D.new()
			palm.mesh = mesh_of(level[0])
			palm.transform = place
			palm.material_override = material_of("palm") if level[0] == "palm" else far_material("palm")
			palm.visibility_range_begin = level[1]
			palm.visibility_range_end = level[2]
			if level[0] == "palm_furthest":
				palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(palm)


func _add_animal(animal: SeaAnimal, sample: float) -> void:
	var around := PI * (animal.radius.x + animal.radius.y)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = mesh_of(animal.kind)
	multimesh.instance_count = animal.count
	for i in animal.count:
		var share := _random.randf_range(-0.7, 0.7) * animal.spread / around
		if animal.ring:
			share = (i + _random.randf_range(-0.3, 0.3)) / animal.count
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(fposmod(share, 1.0), _random.randf(), _random.randf(),
				0.5 * animal.size * _random.randf_range(0.8, 1.2)))
	var school := MultiMeshInstance3D.new()
	school.multimesh = multimesh
	school.material_override = material_of(animal.kind)
	var at := _view.road.plan_at(sample, animal.offset)
	school.transform = Transform3D(_view.facing(sample), Vector3(at.x, _view.road.height_at(sample) + animal.above, at.y))
	var laps := maxf(1.0, roundf(absf(animal.speed) * 3600.0 / around)) * signf(animal.speed)
	var up := 0.35 * animal.spread
	var room := Vector3(animal.radius.x + animal.spread + 3.0, up + 3.0, animal.radius.y + animal.spread + 3.0)
	school.custom_aabb = AABB(-room, 2.0 * room)
	school.set_instance_shader_parameter("radius", animal.radius)
	school.set_instance_shader_parameter("laps", laps)
	school.set_instance_shader_parameter("spread", Vector2(0.5 * animal.spread, up))
	school.set_instance_shader_parameter("wave", minf(0.6, 0.04 * around))
	school.visibility_range_end = 150.0
	school.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(school)
	schools.append(school)


static func mesh_of(kind: String) -> Mesh:
	if kind.begins_with("boulder"):
		return BoulderMesh.create(int(kind.get_slice("_", 1)))
	if kind not in _meshes:
		match kind:
			"seagrass":
				_meshes[kind] = Roadside.tuft_mesh()
			"shaft":
				var card := QuadMesh.new()
				card.center_offset = Vector3(0, 0.5, 0)
				_meshes[kind] = card
			"bubble":
				_meshes[kind] = QuadMesh.new()
			_:
				_meshes[kind] = load("res://models/sea/%s.res" % kind)
	return _meshes[kind]


static func far_material(kind: String) -> ShaderMaterial:
	var settings: Dictionary = {"is_far": true, "sway": 0.012, "brightness": 1.2} if kind == "palm" \
			else {"is_far": true, "painted": CORALS[kind]["painted"]}
	return SeaLook.shared(kind + " far", SeaLook.OBJECT, settings)


static func material_of(kind: String) -> ShaderMaterial:
	if kind.begins_with("boulder"):
		var picture := "res://textures/boulders/set_0%d_" % (1 if int(kind.get_slice("_", 1)) < BoulderMesh.FIRST_SET else 2)
		return SeaLook.shared(picture, SeaLook.OBJECT, {"color_map": load(picture + "color.jpg"),
				"normal_map": load(picture + "normal.jpg"), "brightness": 1.35})
	if kind in ANIMALS:
		return SeaLook.model(kind, SeaLook.SWIM, ANIMALS[kind])
	if kind in CORALS:
		return SeaLook.model(kind, SeaLook.OBJECT, {"painted": CORALS[kind]["painted"], "sway": CORALS[kind]["sway"]})
	match kind:
		"seagrass":
			return SeaLook.shared(kind, SeaLook.SEAGRASS, {"tuft_map": preload("res://textures/grass/tuft.png"), "visible_to": GRASS_VISIBLE})
		"shaft":
			return SeaLook.shared(kind, SeaLook.SHAFTS)
		"bubble":
			return SeaLook.shared(kind, SeaLook.BUBBLES)
		"starfish":
			return SeaLook.model(kind, SeaLook.OBJECT, {"painted": 0.5})
	return SeaLook.model(kind, SeaLook.OBJECT, {"sway": 0.012, "brightness": 1.2})
