class_name Trees
extends Node3D
## Realistic trees (see roadside_tree_spacing in TrackData): rows along the road,
## plus trees in the places that Scenery chose. Each has a detailed mesh when close,
## and simpler ones further away. The meshes are made by the scripts in tools/.

## leafy: grown by make_trees.gd. The others: Poly Haven trees made light by
## convert_poly_haven_trees.gd. sizes: smallest and largest, compared with the mesh.
## spacing: compared with other trees in a row. leaves: a shader of its own.
## own_leaves: picture of the leaves on the ground below. overhangs: branches reach over the road. fence_gap: m from the trunk without fences.
const SPECIES: Dictionary[String, Dictionary] = {
	"leafy": {"shapes": 4, "sizes": Vector2(1.0, 1.25), "twigs": "leafy_twig.png",
			"brightness": 1.05,
			"bark": "bark", "overhangs": true, "fence_gap": 2.4},
	"island": {"shapes": 2, "sizes": Vector2(0.9, 1.2), "twigs": "island_twigs.png",
			"brightness": 1.5,
			"bark": "island_bark", "overhangs": true, "fence_gap": 2.4},
	"broad": {"shapes": 2, "sizes": Vector2(0.85, 1.15), "twigs": "island_twigs.png",
			"brightness": 1.5,
			"bark": "broad_bark", "overhangs": true, "fence_gap": 2.6},
	"fir": {"shapes": 3, "sizes": Vector2(0.8, 1.25), "twigs": "fir_twigs.png",
			"brightness": 1.5,
			"bark": "fir_bark", "overhangs": false, "fence_gap": 4.5, "evergreen": true},
	"crape_myrtle": {"shapes": 4, "sizes": Vector2(0.85, 1.15), "twigs": "crape_myrtle_twigs.png",
			"brightness": 1.0, "leaves": "blossom_leaves", "spacing": 0.55,
			"bark": "crape_myrtle_bark", "overhangs": false, "fence_gap": 2.0},
	"magnolia": {"shapes": 4, "sizes": Vector2(0.85, 1.2), "twigs": "magnolia_twigs.png",
			"brightness": 1.0, "leaves": "photo_blossoms", "spacing": 0.7,
			"bark": "magnolia_bark", "overhangs": false, "fence_gap": 2.0},
	"ginkgo": {"shapes": 4, "sizes": Vector2(0.85, 1.15), "twigs": "ginkgo_twigs.png",
			"brightness": 1.0, "leaves": "photo_blossoms", "spacing": 0.75, "own_leaves": "ginkgo",
			"bark": "ginkgo_bark", "overhangs": false, "fence_gap": 2.2},
	"holly": {"shapes": 4, "sizes": Vector2(0.75, 1.15), "twigs": "holly_twigs.png",
			"brightness": 1.0, "leaves": "photo_blossoms", "evergreen": true,
			"bark": "magnolia_bark", "overhangs": false, "fence_gap": 2.4},
}
## Colors of the flowers, for TrackZone.tree_colors.
const BLOSSOMS: Dictionary[String, Color] = {
	"red": Color("d0213f"), "white": Color("f6f2ec"), "purple": Color("8f52c8"), "pink": Color("ee6ea6"),
	"light_pink": Color("f6bfd2"), "natural": Color(1.0, 1.0, 1.0, 0.0),  # natural: as photographed, for magnolias
}
const MIXED := 0.35          # share of the places with two or three colors that look like one tree
const MIXED_APART := 1.3     # m between their stems
const FOLDER := "res://models/trees"
## Preloaded, because sections are built by another processor core: loading a shader there waits
## for the main thread, which froze the game if it was waiting for the section itself.
const SHADERS: Dictionary[String, Shader] = {
	"bark": preload("res://shaders/bark.gdshader"),
	"leaves": preload("res://shaders/leaves.gdshader"),
	"blossom_leaves": preload("res://shaders/blossom_leaves.gdshader"),
	"photo_blossoms": preload("res://shaders/photo_blossoms.gdshader"),
}

## Distance in m from which each mesh is used, up to where the next one starts; times Detail.reach.
const DETAILS: Dictionary[String, float] = {"near": 0.0, "mid": 30.0, "far": 90.0}
const BARE := 0.40          # share of the twigs without leaves in full autumn

const FROM_ROAD := 1.9       # m from the asphalt to the nearest trunk
const DEPTH := 1.6           # m, trunks are not in one straight line
const START_CLEARANCE := 14.0 # m around the start line, for the marker

const HOLLY_SPACE := 3.0     # m to the nearest other trunk

const CLEAR_HEIGHT := 3.4    # m above the road without branches; the camera is at 2.6 m
const LANE := TrackView.ROAD_HALF_WIDTH + 0.1
const SECTORS := 48          # directions around the trunk in the reach table
const REACH_STEP := 0.25     # m
const REACH_STEPS := 32

## Every tree, for the tests.
var placed: Array[Transform3D] = []
var shapes: Array[int] = []
var species: Array[String] = []

static var _meshes: Dictionary[String, Mesh] = {}
static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _reaches: Dictionary[String, PackedFloat32Array] = {}

var _view: TrackView
var _scenery: Scenery
var _part: TrackSection
var _grid := PlaceGrid.new()
var _steepest := 0.0
var _autumn := 0.0

var _random := RandomNumberGenerator.new()


## `leafy` and `pines` are more places for trees, away from the road.
func build(track: TrackData, view: TrackView, leafy: Array, pines: Array,
		scenery: Scenery, part: TrackSection) -> void:
	_random.seed = hash(track.id + " trees" + part.key)
	_view = view
	_part = part
	_scenery = scenery
	_steepest = track.max_grade()
	_autumn = track.autumn
	for side: float in [-1.0, 1.0]:
		_plant_row(track, view, side)
	for at: Transform3D in leafy:
		_plant(track.roadside_tree, at.origin, 0.75 * at.basis.get_scale().x)
	for at: Transform3D in pines:
		_plant("fir", at.origin, 0.75 * at.basis.get_scale().x)
	_plant_hollies(track)


## Last and with random numbers of their own, so they never move another tree.
func _plant_hollies(track: TrackData) -> void:
	_random.seed = hash(track.id + " hollies" + _part.key)
	var sizes: Vector2 = SPECIES["holly"]["sizes"]
	for share in track.hollies:
		var s := absf(share) * track.length
		if s < _part.from_s or s >= _part.to_s:
			continue
		var sample := s / track.length * _view.samples
		if _view.distance_to_bridge(sample) < TrackView.BRIDGE_SPACE:
			continue
		var size := _random.randf_range(sizes.x, sizes.y)
		for i in 16:
			var offset := signf(share) * (TrackView.ROAD_HALF_WIDTH + FROM_ROAD + 0.6 + 0.4 * i)
			var at := _view.ground_at(sample, offset)
			if _view.is_free(sample, offset) and nearest_trunk(at) > HOLLY_SPACE and not _scenery.is_near_house(at):
				_plant("holly", at, size, BLOSSOMS["natural"])
				break


## Trunks within PlaceGrid.CELL metres, and some a little further away.
func near(at: Vector3) -> Array[Vector3]:
	var trunks: Array[Vector3] = []
	for i in _grid.near(at):
		trunks.append(placed[i].origin)
	return trunks


## Metres to the nearest trunk, seen from above. INF if there is none nearby.
func nearest_trunk(at: Vector3) -> float:
	var nearest := INF
	for i in _grid.near(at):
		var tree := placed[i]
		nearest = minf(nearest, Vector2(tree.origin.x - at.x, tree.origin.z - at.z).length())
	return nearest


## True if a fence can stand here.
func has_room_for_fence(at: Vector3) -> bool:
	for i in _grid.near(at):
		if placed[i].origin.distance_to(at) < SPECIES[species[i]]["fence_gap"]:
			return false
	return true


func _plant_row(track: TrackData, view: TrackView, side: float) -> void:
	# Groups of trees with open stretches between them keep the view changing.
	var sizes: Vector2 = SPECIES[track.roadside_tree]["sizes"]
	var gaps := FastNoiseLite.new()
	gaps.seed = _random.randi()
	gaps.frequency = 0.012
	var s := _part.from_s + START_CLEARANCE + _random.randf() * track.roadside_tree_spacing
	while s < _part.to_s - START_CLEARANCE:
		var offset := TrackView.ROAD_HALF_WIDTH + FROM_ROAD + _random.randf() * DEPTH
		var sample := s / track.length * view.samples
		var zone := track.zone_at(s / track.length)
		var spacing := 1.0
		if (gaps.get_noise_1d(s) > -0.12 or zone != null and zone.trees > 1.0 and _random.randf() < zone.trees - 1.0) \
				and view.is_free(sample, side * offset) \
				and view.distance_to_bridge(sample) > TrackView.BRIDGE_SPACE:
			var size := _random.randf_range(sizes.x, sizes.y)
			if zone == null or ((zone.trees >= 1.0 or _random.randf() < zone.trees) and not zone.is_field(offset)):
				var kind := zone.tree_kind if zone != null and not zone.tree_kind.is_empty() else track.roadside_tree
				spacing = SPECIES[kind].get("spacing", 1.0)
				if zone != null and not zone.tree_colors.is_empty():
					_plant_in_colors(kind, sample, side * offset, zone.tree_colors)
				else:
					_plant(kind, view.ground_at(sample, side * offset), size)
		s += track.roadside_tree_spacing * spacing * _random.randf_range(0.6, 1.4)


## One tree in one of the colors, or several of different colors with their stems so close
## together that they look like one tree.
func _plant_in_colors(kind: String, sample: float, offset: float, names: PackedStringArray) -> void:
	var sizes: Vector2 = SPECIES[kind]["sizes"]
	var count := 1
	if names.size() > 1 and _random.randf() < MIXED:
		count = mini(_random.randi_range(2, 3), names.size())
	var first := _random.randi_range(0, names.size() - 1)
	for i in count:
		var along := (i - (count - 1) / 2.0) * MIXED_APART / _view.sample_length()
		var outward := signf(offset) * 0.8 * (i % 2)
		_plant(kind, _view.ground_at(sample + along, offset + outward), _random.randf_range(sizes.x, sizes.y),
				BLOSSOMS[names[(first + i) % names.size()]])


func _plant(kind: String, at: Vector3, size: float, blossom := Color.WHITE) -> void:
	var shape := _random.randi_range(0, SPECIES[kind]["shapes"] - 1)
	var spot := _view.along_road(at)
	var right := _view.road.right(spot.x)
	var place := Vector2(at.x, at.z)
	if _view.road.is_narrow(spot.x) and absf(spot.y) < LANE + _low_reach(kind, shape, size):
		return  # the check below only knows one part of the road
	for attempt in 60:
		# Turn the tree until its branches clear the road; if that fails, step back.
		if attempt % 12 == 11:
			place += right * signf(spot.y) * 0.7
			spot.y += signf(spot.y) * 0.7
		var turn := _random.randf() * TAU
		if _is_clear(kind, shape, size, turn, spot.y, right.angle(), _view.road.curvature_at(spot.x)):
			if attempt >= 11:
				at = _view.on_ground(Vector3(place.x, 0.0, place.y))
			if _scenery.is_near_house(at):
				return
			_add_tree(kind, shape, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at), blossom)
			return


## True if no branch hangs low over the road. `distance` is the offset from the centre
## line, `outward` the angle of the direction to the right of the road, and `curvature` is
## positive in a left bend.
func _is_clear(kind: String, shape: int, size: float, turn: float, distance: float,
		outward: float, curvature: float) -> bool:
	var reach := _reach(kind, shape)
	# Nothing nearer to the trunk than this can be over the road.
	var first_step := int((absf(distance) - LANE) / 1.1 / (REACH_STEP * size))
	if first_step >= REACH_STEPS:
		return true
	var is_bend := absf(curvature) > 0.01
	for sector in SECTORS:
		var angle := TAU * (sector + 0.5) / SECTORS - turn - outward
		if distance * cos(angle) > 0.0 and not is_bend:
			continue  # points away from the road
		for step in range(maxi(0, first_step), REACH_STEPS):
			var lowest := reach[sector * REACH_STEPS + step]
			if lowest == INF:
				continue
			var away := (step + 0.5) * REACH_STEP * size
			var along := absf(away * sin(angle)) + 0.5
			var across := distance + away * cos(angle) + 0.5 * curvature * along * along
			# The second part covers the width of the sector.
			if absf(across) < LANE + away * absf(sin(angle)) * PI / SECTORS \
					and lowest * size < CLEAR_HEIGHT + _steepest * along:
				return false
	return true


## Metres from the trunk to the furthest branch that is too low to ride under.
func _low_reach(kind: String, shape: int, size: float) -> float:
	var reach := _reach(kind, shape)
	for step in range(REACH_STEPS - 1, -1, -1):
		for sector in SECTORS:
			if reach[sector * REACH_STEPS + step] * size < CLEAR_HEIGHT + _steepest * 8.0:
				return (step + 1) * REACH_STEP * size
	return 0.0


## Height of the lowest part of a tree, for each direction and distance from the trunk.
static func _reach(kind: String, shape: int) -> PackedFloat32Array:
	var key := "%s_%d" % [kind, shape]
	if key not in _reaches:
		var reach := PackedFloat32Array()
		reach.resize(SECTORS * REACH_STEPS)
		reach.fill(INF)
		var mesh := tree_mesh(kind, shape, "near")
		for point in solid_points(mesh):
			var flat := Vector2(point.x, point.z)
			var sector := int(fposmod(flat.angle(), TAU) / TAU * SECTORS) % SECTORS
			var step := mini(int(flat.length() / REACH_STEP), REACH_STEPS - 1)
			var i := sector * REACH_STEPS + step
			reach[i] = minf(reach[i], point.y)
		_reaches[key] = reach
	return _reaches[key]


## Corners of the trunk, and points spread over every card with leaves.
static func solid_points(mesh: ArrayMesh) -> PackedVector3Array:
	var points: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var cards: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	for card in range(0, cards.size(), 4):
		for i in 5:
			var from := cards[card].lerp(cards[card + 1], i / 4.0)
			var to := cards[card + 3].lerp(cards[card + 2], i / 4.0)
			for k in 5:
				points.append(from.lerp(to, k / 4.0))
	return points


func _add_tree(kind: String, shape: int, place: Transform3D, blossom: Color) -> void:
	_grid.add(place.origin, placed.size())
	placed.append(place)
	shapes.append(shape)
	species.append(kind)
	var places: Array[Transform3D] = [place]
	var details := DETAILS.keys()
	for i in details.size():
		var instance := MeshInstance3D.new()
		instance.mesh = tree_mesh(kind, shape, details[i])
		instance.transform = place
		if kind != "fir":
			_material("leaves", kind, details[i]).set_shader_parameter("autumn", _autumn)
			_material("leaves", kind, details[i]).set_shader_parameter("bare", BARE * _autumn)
		Detail.limit(instance, _shown(details[i]), Detail.apart_of(Detail.box_of(instance.mesh, places), places))
		if i + 1 == details.size():
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if SPECIES[kind].has("leaves"):
			instance.set_instance_shader_parameter("blossom", blossom)
		add_child(instance)


## For the shader: from where to where a version is used, 0 = no limit.
static func _shown(detail: String) -> Vector2:
	var next := DETAILS.keys().find(detail) + 1
	return Vector2(DETAILS[detail], DETAILS.values()[next] if next < DETAILS.size() else 0.0)


static func tree_mesh(kind: String, shape: int, detail: String) -> Mesh:
	var key := "%s_%d_%s" % [kind, shape, detail]
	if key not in _meshes:
		var mesh: ArrayMesh = load("%s/%s.res" % [FOLDER, key])
		var bark: String = SPECIES[kind]["bark"]
		mesh.surface_set_material(0, _material("bark", kind, detail,
				{"color_map": bark + "_color.jpg", "normal_map": bark + "_normal.jpg"}))
		mesh.surface_set_material(1, _material("leaves", kind, detail,
				{"twig_map": SPECIES[kind]["twigs"]}))
		_meshes[key] = mesh
	return _meshes[key]


static func _material(shader: String, kind: String, detail: String, maps: Dictionary = {}) -> ShaderMaterial:
	var key := "%s %s %s" % [shader, kind, detail]
	if key not in _materials:
		var material := ShaderMaterial.new()
		material.shader = SHADERS[SPECIES[kind].get("leaves", shader) if shader == "leaves" else shader]
		material.set_shader_parameter("shown", _shown(detail))
		if shader == "leaves":
			material.set_shader_parameter("brightness", SPECIES[kind]["brightness"])
		for map: String in maps:
			material.set_shader_parameter(map, load("res://textures/trees/" + maps[map]))
		_materials[key] = material
	return _materials[key]
