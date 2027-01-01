class_name Scenery
extends Node3D
## Trees, rocks, boulders and houses around a track. Amounts come from the TrackData.
## Placement is random but always the same for the same track.

const ROAD_CLEARANCE := 9.0  # m from the road's centre line to the nearest object
const OUTER_REACH := 230.0   # m outside the road
const HOUSE_SPACE := 11.0    # m around a house without trees or rocks
const WALL_CLEARANCE := 5.6  # m from the centre line of any road to every wall
const HOUSE_VISIBLE := 420.0 # m
const ROADSIDE_FRONT := Vector2(6.6, 9.0)  # m from the centre line to the front wall

const BARK := Color("6b4a32")
const PINE := Color("2f6b4a")
const LEAVES := Color("5a9a3c")
const ROCK_VISIBLE := 260.0  # m
const BOULDER_NEAREST := 4.9 # m from the centre line to its edge, behind the fences
const BOULDER_FURTHEST := 11.0  # m from the centre line to its middle
const BOULDER_FROM_BRIDGE := 16.0  # m

## Where everything stands, by kind. Also used by the tests.
var placed: Dictionary[String, Array] = {"pine": [], "leafy": [], "rock": [], "boulder": [], "house": []}
var house_shapes: Array[int] = []  # HouseMesh shape of each house
var chosen := 0              # the first houses are in the places given by the track
var trees: Trees             # null without realistic trees
var shrubs: Shrubs           # null on long tracks without stretches
var pumpkins: Pumpkins       # the same
var sails: Array[Node3D] = []  # of windmills

var _houses := PlaceGrid.new()
var _part: TrackSection
var _random := RandomNumberGenerator.new()


func build(track: TrackData, view: TrackView, part: TrackSection) -> void:
	_part = part
	_random.seed = hash(track.id + part.key)
	_place_chosen(track, view)
	chosen = placed["house"].size()
	_place_roadside_houses(track, view)
	while placed["house"].size() - chosen < part.share(track.house_count):
		var before: int = placed["house"].size()
		_place_distant_house(track, view)
		if placed["house"].size() == before:
			break
	for i in part.share(track.tree_count):
		var kind := "pine" if _random.randf() < track.pine_share else "leafy"
		_place(track, view, kind, _random.randf_range(0.8, 1.5))
	for i in part.share(track.rock_count):
		_place(track, view, "rock", _random.randf_range(0.5, 1.6))
	view.done("places")
	if track.roadside_tree_spacing > 0.0:
		trees = Trees.new()
		add_child(trees)
		trees.build(track, view, placed["leafy"], placed["pine"] if track.realistic_pines else [], self, part)
	else:
		_show("leafy", _leafy_mesh())
	if trees == null or not track.realistic_pines:
		_show("pine", _pine_mesh())
	view.done("trees")
	_show_houses(track.evening)
	view.done("houses")
	if part.count == 1 or not track.zones.is_empty():
		shrubs = Shrubs.new()
		add_child(shrubs)
		shrubs.build(track, view, self, part)
		pumpkins = Pumpkins.new()
		add_child(pumpkins)
		pumpkins.build(track, view, self, part)
	view.done("shrubs")
	_place_boulders(track, view)
	_show_rocks(view)
	view.done("rocks")
	if track.is_sea:
		return  # see SeaLife
	var roadside := Roadside.new()
	add_child(roadside)
	roadside.build(track, view, trees, self, part)


func _place(track: TrackData, view: TrackView, kind: String, size: float) -> void:
	for attempt in 10:
		# Squaring puts more objects near the road, where they show speed and grade.
		var spread := _random.randf() ** 2
		var offset := lerpf(ROAD_CLEARANCE, OUTER_REACH, spread)
		if _random.randf() < 0.5:
			offset = -offset
		var i := _random.randi_range(_part.from_sample, _part.to_sample - 1)
		var point := view.ground_at(i, offset)
		if view.road_distance(point) < ROAD_CLEARANCE - 0.1 or not _part.owns(view, point) or is_near_house(point) or view.distance_to_bridge(i) < TrackView.BRIDGE_SPACE \
				or is_in_field(track, view, i, offset):
			continue
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size)
		placed[kind].append(Transform3D(turn, point))
		return


## In groups of one large one and up to two small ones. Last, and with random numbers of their own, so
## they never move anything else.
func _place_boulders(track: TrackData, view: TrackView) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " boulders" + _part.key)
	var wanted := _part.share(track.boulder_count)
	for attempt in 12 * wanted:
		if placed["boulder"].size() >= wanted:
			return
		var middle := random.randf_range(_part.from_sample, _part.to_sample)
		var side := 1.0 if random.randf() < 0.5 else -1.0
		var away := random.randf() ** 1.4
		for i in random.randi_range(1, 3):
			var size := random.randf_range(0.65, 1.4) if i == 0 else random.randf_range(0.25, 0.6)
			var reach := BoulderMesh.REACH * size
			var sample := middle + (0.0 if i == 0 else random.randf_range(-2.6, 2.6) / view.sample_length())
			var offset := side * lerpf(BOULDER_NEAREST + reach, BOULDER_FURTHEST, clampf(away + (0.0 if i == 0 else random.randf_range(-0.3, 0.3)), 0.0, 1.0))
			if sample < _part.from_sample or sample >= _part.to_sample or view.distance_to_bridge(sample) < BOULDER_FROM_BRIDGE \
					or is_in_field(track, view, sample, offset):
				continue
			var at := view.ground_at(sample, offset)
			if view.road_distance(at) < BOULDER_NEAREST + reach - 0.05 or not _part.owns(view, at) \
					or is_at_house(at, true, reach + 0.8) or is_at_boulder(at, 0.3 * reach) \
					or (trees != null and trees.nearest_trunk(at) < reach + 0.3) \
					or (shrubs != null and shrubs.is_taken(at, reach + 0.5)):
				continue
			placed["boulder"].append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), at))


## True on a boulder, or less than `extra` m from it.
func is_at_boulder(point: Vector3, extra := 0.0) -> bool:
	for place: Transform3D in placed["boulder"]:
		if Vector2(place.origin.x - point.x, place.origin.z - point.z).length() < BoulderMesh.REACH * place.basis.get_scale().x + extra:
			return true
	return false


## In a field of flowers, where nothing else may stand.
static func is_in_field(track: TrackData, view: TrackView, sample: float, offset: float) -> bool:
	var zone := track.zone_at(sample / view.samples)
	return zone != null and zone.is_field(offset)


## The buildings and tents in the places given by the track.
func _place_chosen(track: TrackData, view: TrackView) -> void:
	for place in track.places:
		var s := place.at * track.length
		if s < _part.from_s or s >= _part.to_s:
			continue
		var shape := HouseMesh.KINDS.find(place.kind)
		if shape < 0 or not _try_house(track, view, s, place.front, shape, 2.4):
			push_warning("%s: no room for %s at %.3f" % [track.id, place.kind, place.at])


## Houses in small groups close to the road, where passing them shows speed.
func _place_roadside_houses(track: TrackData, view: TrackView) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " houses" + _part.key)
	var left := _part.share(track.roadside_house_count)
	for attempt in 400:
		if left <= 0:
			return
		var s := _part.from_s + random.randf() * _part.length()
		var side := 1.0 if random.randf() < 0.5 else -1.0
		for i in mini(left, random.randi_range(2, 3)):
			var front := random.randf_range(ROADSIDE_FRONT.x, ROADSIDE_FRONT.y)
			if _try_house(track, view, s, side * front, random.randi() % HouseMesh.SHAPES, 0.9):
				left -= 1
			s = _part.from_s + fposmod(s - _part.from_s + random.randf_range(13.0, 18.0), _part.length())
			side = -side if random.randf() < 0.7 else side


func _place_distant_house(track: TrackData, view: TrackView) -> void:
	for attempt in 60:
		var side := 1.0 if _random.randf() < 0.5 else -1.0
		if _try_house(track, view, _part.from_s + _random.randf() * _part.length(),
				side * _random.randf_range(20.0, 45.0), _random.randi() % HouseMesh.SHAPES, 2.0):
			return


## Builds a house with its front wall `front` m from the centre line, if the ground there
## is free and no more than `uneven` m higher or lower along the front.
func _try_house(track: TrackData, view: TrackView, s: float, front: float, shape: int,
		uneven: float) -> bool:
	var size := HouseMesh.SIZES[shape]
	var margin := 6.0 if HouseMesh.is_small(shape) else HOUSE_SPACE + 8.0
	if s < _part.from_s + margin or s > _part.to_s - margin:
		return false  # the start line and the next section need space
	var per_metre := view.samples / track.length
	var sample := s * per_metre
	if view.distance_to_bridge(sample) < 1.5 * TrackView.BRIDGE_SPACE:
		return false
	var middle := front + signf(front) * size.y / 2.0
	var low := INF
	var high := -INF
	for along: float in [-0.5, 0.0, 0.5]:
		var ground := view.ground_at(sample + along * size.x * per_metre, front).y
		low = minf(low, ground)
		high = maxf(high, ground)
	var point := view.ground_at(sample, middle)
	if not _part.owns(view, point) or high - low > uneven or absf(point.y - high) > 1.8:
		return false
	for i in _houses.near(point):
		var apart := HOUSE_SPACE + 3.5
		if HouseMesh.is_small(shape) or HouseMesh.is_small(house_shapes[i]):
			apart = (size.length() + HouseMesh.SIZES[house_shapes[i]].length()) / 2.0
		if placed["house"][i].origin.distance_to(point) < apart:
			return false
	point.y = high + 0.1
	# The front of the house is on its -Z side; turn it to the road.
	var to_road := view.ground_at(sample, 0.0) - point
	to_road.y = 0.0
	var place := Transform3D(Basis.looking_at(to_road), point)
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.5]:
			if view.road_distance(place * Vector3(x * size.x, 0, z * size.y)) < WALL_CLEARANCE:
				return false
	_houses.add(point, placed["house"].size())
	placed["house"].append(place)
	house_shapes.append(shape)
	return true


func is_near_house(point: Vector3) -> bool:
	for i in _houses.near(point):
		var house: Transform3D = placed["house"][i]
		if Vector2(house.origin.x - point.x, house.origin.z - point.z).length() < _space(house_shapes[i]):
			return true
	return false


## m around a house without trees or rocks.
static func _space(shape: int) -> float:
	return 4.5 if HouseMesh.is_small(shape) else maxf(HOUSE_SPACE, HouseMesh.SIZES[shape].length() / 2.0 + 3.0)


func house_within(point: Vector3, distance: float) -> bool:
	for i in _houses.near(point):
		if placed["house"][i].origin.distance_to(point) < distance:
			return true
	return false


## True inside a house, and in front of its door if `with_path`.
func is_at_house(point: Vector3, with_path: bool, extra := 0.3) -> bool:
	for i in _houses.near(point):
		var house: Transform3D = placed["house"][i]
		if house.origin.distance_squared_to(point) > 400.0:
			continue
		var at := house.affine_inverse() * point
		var half := HouseMesh.SIZES[house_shapes[i]] / 2.0
		if absf(at.x) < half.x + extra and absf(at.z) < half.y + extra:
			return true
		if with_path and absf(at.x) < 2.2 and at.z < 0.0:
			return true
	return false


func _show_houses(evening: bool) -> void:
	HouseMesh.light_windows(evening)
	for shape in HouseMesh.KINDS.size():
		var places: Array[Transform3D] = []
		for i in house_shapes.size():
			if house_shapes[i] == shape:
				places.append(placed["house"][i])
		for place in places:
			# One by one, so houses out of view cost nothing.
			var house := MeshInstance3D.new()
			house.mesh = HouseMesh.create(shape)
			house.transform = place
			house.visibility_range_end = HOUSE_VISIBLE if not HouseMesh.is_small(shape) else 200.0
			add_child(house)
			if shape == HouseMesh.WINDMILL:
				var turning := MeshInstance3D.new()
				turning.mesh = HouseMesh.model("windmill_sails", "windmill")
				turning.transform = place.translated_local(HouseMesh.SAILS_AT)
				turning.visibility_range_end = HOUSE_VISIBLE
				add_child(turning)
				sails.append(turning)


func _show_rocks(view: TrackView) -> void:
	for place: Transform3D in placed["rock"] + placed["boulder"]:
		var at := view.along_road(place.origin)
		var rock := MeshInstance3D.new()
		rock.mesh = BoulderMesh.create(BoulderMesh.shape_at(place))
		rock.transform = BoulderMesh.lying(place, view.surface_normal(at.x, at.y))
		rock.visibility_range_end = ROCK_VISIBLE
		add_child(rock)


func _show(kind: String, mesh: Mesh) -> void:
	if placed[kind].is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = placed[kind].size()
	for i in multimesh.instance_count:
		multimesh.set_instance_transform(i, placed[kind][i])
		var shade := _random.randf_range(0.82, 1.0)
		multimesh.set_instance_color(i, Color(shade, shade, shade))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	add_child(instance)


# Meshes start below y = 0, so nothing floats on sloping ground.

func _pine_mesh() -> ArrayMesh:
	return LowPoly.new() \
			.add_cone(0.22, 0.16, 1.9, Vector3(0, -0.5, 0), BARK, 5) \
			.add_cone(1.5, 0.4, 1.9, Vector3(0, 1.1, 0), PINE) \
			.add_cone(1.1, 0.0, 2.4, Vector3(0, 2.6, 0), PINE.lightened(0.08)) \
			.commit()


func _leafy_mesh() -> ArrayMesh:
	return LowPoly.new() \
			.add_cone(0.2, 0.14, 2.6, Vector3(0, -0.5, 0), BARK, 5) \
			.add_ball(1.5, Vector3(0, 3.0, 0), LEAVES) \
			.add_ball(1.0, Vector3(0.7, 4.0, 0.3), LEAVES.lightened(0.08)) \
			.commit()
