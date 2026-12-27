class_name Trees
extends Node3D
## Realistic leafy trees (trial, see roadside_tree_spacing in TrackData): rows along the road,
## plus trees in the places that Scenery chose. Each has a detailed mesh when close,
## and simpler ones further away. The meshes are made by the scripts in tools/.

## leafy: grown by make_trees.gd. island: a Poly Haven tree made light by
## convert_island_tree.gd. sizes: smallest and largest, compared with the mesh.
const SPECIES: Dictionary[String, Dictionary] = {
	"leafy": {"shapes": 4, "sizes": Vector2(1.0, 1.25), "twigs": "leafy_twig.png",
			"brightness": 1.05,
			"bark": "bark"},
	"island": {"shapes": 2, "sizes": Vector2(0.9, 1.2), "twigs": "island_twigs.png",
			"brightness": 1.5,
			"bark": "island_bark"},
}
const FOLDER := "res://models/trees"

## Distance in m from which each mesh is used, up to where the next one starts.
const DETAILS: Dictionary[String, float] = {"near": 0.0, "mid": 38.0, "far": 120.0}
const SWITCH_MARGIN := 2.0   # m, avoids switching back and forth

const FROM_ROAD := 1.9       # m from the asphalt to the nearest trunk
const DEPTH := 1.6           # m, trunks are not in one straight line
const START_CLEARANCE := 14.0 # m around the start line, for the arch

const CLEAR_HEIGHT := 3.4    # m above the road without branches; the camera is at 2.6 m
const LANE := TrackView.ROAD_HALF_WIDTH + 0.1
const SECTORS := 24          # directions around the trunk in the reach table
const REACH_STEP := 0.25     # m
const REACH_STEPS := 32

## Every tree, for the tests.
var placed: Array[Transform3D] = []
var shapes: Array[int] = []

static var _meshes: Dictionary[String, Mesh] = {}
static var _materials: Dictionary[String, ShaderMaterial] = {}
static var _reaches: Dictionary[String, PackedFloat32Array] = {}

var _species := ""
var _view: TrackView
var _steepest := 0.0

var _random := RandomNumberGenerator.new()


func build(track: TrackData, view: TrackView, more_places: Array) -> void:
	_random.seed = hash(track.id + " trees")
	_species = track.roadside_tree
	_view = view
	_steepest = track.max_grade()
	for side: float in [-1.0, 1.0]:
		_plant_row(track, view, side)
	for at: Transform3D in more_places:
		_plant(at.origin, 0.75 * at.basis.get_scale().x)


func _plant_row(track: TrackData, view: TrackView, side: float) -> void:
	# Groups of trees with open stretches between them keep the view changing.
	var sizes: Vector2 = SPECIES[_species]["sizes"]
	var gaps := FastNoiseLite.new()
	gaps.seed = _random.randi()
	gaps.frequency = 0.012
	var s := START_CLEARANCE + _random.randf() * track.roadside_tree_spacing
	while s < track.length - START_CLEARANCE:
		var offset := TrackView.ROAD_HALF_WIDTH + FROM_ROAD + _random.randf() * DEPTH
		var sample := s / track.length * TrackView.SAMPLES
		if gaps.get_noise_1d(s) > -0.12 \
				and view.distance_to_bridge(sample) > TrackView.BRIDGE_SPACE:
			_plant(view.ground_at(sample, side * offset),
					_random.randf_range(sizes.x, sizes.y))
		s += track.roadside_tree_spacing * _random.randf_range(0.6, 1.4)


func _plant(at: Vector3, size: float) -> void:
	var shape := _random.randi_range(0, SPECIES[_species]["shapes"] - 1)
	var from_centre := Vector2(at.x, at.z)
	var outward := signf(from_centre.length() - _view.radius)
	for attempt in 60:
		# Turn the tree until its branches clear the road; if that fails, step back.
		if attempt % 12 == 11:
			from_centre += from_centre.normalized() * outward * 0.7
		var turn := _random.randf() * TAU
		if _is_clear(shape, size, turn, from_centre):
			at = Vector3(from_centre.x, at.y, from_centre.y)
			_add_tree(shape, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at))
			return


## True if no branch hangs low over the road.
func _is_clear(shape: int, size: float, turn: float, at: Vector2) -> bool:
	var reach := _reach(_species, shape)
	var distance := at.length() - _view.radius
	var outward := at.angle()
	for sector in SECTORS:
		var angle := TAU * (sector + 0.5) / SECTORS - turn - outward
		for step in REACH_STEPS:
			var lowest := reach[sector * REACH_STEPS + step]
			if lowest == INF:
				continue
			var away := (step + 0.5) * REACH_STEP * size
			var along := absf(away * sin(angle)) + 0.5
			if absf(distance + away * cos(angle)) < LANE \
					and lowest * size < CLEAR_HEIGHT + _steepest * along:
				return false
	return true


## Height of the lowest part of a tree, for each direction and distance from the trunk.
static func _reach(species: String, shape: int) -> PackedFloat32Array:
	var key := "%s_%d" % [species, shape]
	if key not in _reaches:
		var reach := PackedFloat32Array()
		reach.resize(SECTORS * REACH_STEPS)
		reach.fill(INF)
		var mesh := tree_mesh(species, shape, "near")
		for surface in mesh.get_surface_count():
			for vertex: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var flat := Vector2(vertex.x, vertex.z)
				var sector := int(fposmod(flat.angle(), TAU) / TAU * SECTORS) % SECTORS
				var step := mini(int(flat.length() / REACH_STEP), REACH_STEPS - 1)
				var i := sector * REACH_STEPS + step
				reach[i] = minf(reach[i], vertex.y)
		_reaches[key] = reach
	return _reaches[key]


func _add_tree(shape: int, place: Transform3D) -> void:
	placed.append(place)
	shapes.append(shape)
	var details := DETAILS.keys()
	for i in details.size():
		var instance := MeshInstance3D.new()
		instance.mesh = tree_mesh(_species, shape, details[i])
		instance.transform = place
		instance.visibility_range_begin = DETAILS[details[i]]
		instance.visibility_range_begin_margin = SWITCH_MARGIN if i > 0 else 0.0
		if i + 1 < details.size():
			instance.visibility_range_end = DETAILS[details[i + 1]]
			instance.visibility_range_end_margin = SWITCH_MARGIN
		else:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)


static func tree_mesh(species: String, shape: int, detail: String) -> Mesh:
	var key := "%s_%d_%s" % [species, shape, detail]
	if key not in _meshes:
		var mesh: ArrayMesh = load("%s/%s.res" % [FOLDER, key])
		var bark: String = SPECIES[species]["bark"]
		mesh.surface_set_material(0, _material("bark", species,
				{"color_map": bark + "_color.jpg", "normal_map": bark + "_normal.jpg"}))
		mesh.surface_set_material(1, _material("leaves", species,
				{"twig_map": SPECIES[species]["twigs"]}))
		_meshes[key] = mesh
	return _meshes[key]


static func _material(shader: String, species: String, maps: Dictionary) -> ShaderMaterial:
	var key := shader + " " + species
	if key not in _materials:
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/%s.gdshader" % shader)
		if shader == "leaves":
			material.set_shader_parameter("brightness", SPECIES[species]["brightness"])
		for map: String in maps:
			material.set_shader_parameter(map, load("res://textures/trees/" + maps[map]))
		_materials[key] = material
	return _materials[key]
