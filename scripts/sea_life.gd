class_name SeaLife
extends Node3D
## Corals, rocks, seagrass, kelp, animals, and everything on the beaches of one section of an undersea
## track. The amounts come from the SeaZones, each animal from a SeaAnimal, and huts and the like from
## SeaPlaces. Always the same for a track.
##
## Life grows in clusters: Perlin noise says how good a place is, and a SeaZone which share of the seabed
## is good enough. Corals are larger and closer together in the middle of a reef than at its edge.

const NEAREST := 5.5         # m from the centre line, outside the tube
const CLEAR := 4.8           # m, nothing comes nearer than this
const CORALS_TO := 30.0
const CHUNK := 25.0          # m of the lap drawn as one group
const SMALL_CHUNK := 16.0     # m, squares of the ground, for everything with a light version
## Further away than this corals have few triangles and no shadow. All these distances times Detail.reach.
const DETAILS_WITHIN := 22.5 # m, so that half of the change is done at 24
const PALM_DETAILS := Vector2(26.0, 75.0)  # m, where the lighter versions of a palm begin
const PALM_VERSIONS: Dictionary[String, Vector2] = {"": Vector2(0.0, PALM_DETAILS.x), "_far": PALM_DETAILS, "_furthest": Vector2(PALM_DETAILS.y, 0.0)}
const BOULDERS: Array[int] = [1, 3, 6, 9]  # few shapes, so few groups are needed
const CORAL_VISIBLE := 125.0 # m
const GRASS_VISIBLE := 60.0
const PATCH := 24.0          # m, about the distance between two reefs
const SOFT_EDGE := 0.16      # of a reef, in shares of the seabed
const COLOR_PATCH := 11.0    # m with corals of mostly one color
const PLANT_CLEAR := 4.1     # m from the centre line, on dry land
const TORCH_AT := 4.25
const WIDEST := 90.0          # m from the road, nothing of a section is further away
const SQUARE := 4.0           # m, size of the squares in which neighbours are looked up
const DRY := 0.4              # m above the sea, where the palms stand that bend over it
const CRABS_AT := Vector2(4.4, 6.8)  # m from the centre line
const PEARL_LAYER := 1 << 10  # what the light of the pearl falls on
const CRAB_RUNS := 1.7       # m away from the road when the rider comes

## size: smallest and largest, times the size of the model. sway: m per m of height.
const CORALS: Dictionary[String, Dictionary] = {
	"staghorn": {"size": Vector2(0.9, 2.4), "painted": 1.0, "sway": 0.0},
	"brain": {"size": Vector2(0.6, 2.0), "sunk": 0.3, "painted": 1.0, "sway": 0.0},
	"elkhorn": {"size": Vector2(0.9, 2.2), "painted": 0.75, "sway": 0.0},
	"table": {"size": Vector2(0.9, 2.3), "painted": 0.8, "sway": 0.0},
	"sea_fan": {"size": Vector2(0.8, 2.1), "painted": 0.7, "sway": 0.05},
	"tube_sponge": {"size": Vector2(0.8, 2.2), "painted": 0.55, "sway": 0.0},
}
const KELP_SIZE := Vector2(0.55, 1.5)
## Plants of the beaches. group: how many stand together. apart: m between them.
const PLANTS: Dictionary[String, Dictionary] = {
	"agave": {"size": Vector2(0.6, 1.15), "group": 4, "apart": 1.0},
	"hibiscus": {"size": Vector2(0.75, 1.25), "group": 5, "apart": 0.8},
	"sago_palm": {"size": Vector2(0.6, 1.2), "group": 3, "apart": 1.2},
	"strelitzia": {"size": Vector2(0.7, 1.2), "group": 4, "apart": 0.95},
	"monstera": {"size": Vector2(0.7, 1.3), "group": 5, "apart": 0.8},
	"banana": {"size": Vector2(0.65, 1.25), "group": 3, "apart": 2.0, "is_tall": true},
	"windmill_palm": {"size": Vector2(0.6, 1.15), "group": 2, "apart": 2.6, "is_tall": true},
}
const LEVELS := Vector2(DETAILS_WITHIN, CORAL_VISIBLE)  # m, where the light version begins and ends
const PLANT_LEVELS := Vector2(22.0, 190.0)
const TALL_LEVELS := Vector2(28.0, 420.0)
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
	"hammerhead": {"body": 3.4, "beats": 0.55, "wiggle": 0.24, "brightness": 1.5},
	"whale_shark": {"body": 9.0, "beats": 0.2, "wiggle": 0.5, "brightness": 1.7},
	"humpback": {"body": 13.0, "beats": 0.12, "flap": 1.1, "half_span": 4.9, "roll": 0.12, "brightness": 2.2},
	"stingray": {"body": 1.6, "beats": 0.6, "flap": 0.24, "half_span": 0.71, "roll": 0.2, "brightness": 1.5},
	"jellyfish": {"body": 0.55, "beats": 0.45, "pulse": 0.13, "glow": 0.5, "brightness": 0.75},
	"octopus_swimming": {"body": 2.6, "beats": 0.5, "arms": 0.55, "half_span": 0.9, "brightness": 3.2},
	"giant_octopus_swimming": {"body": 2.9, "beats": 0.42, "arms": 0.6, "half_span": 1.0, "brightness": 4.6},
}

## Brighter than their pictures, because water takes light away.
const DECORATION_LOOK: Dictionary[String, Dictionary] = {
	"pearl_shell": {"brightness": 1.35, "painted": 0.85},
	"treasure": {"brightness": 1.6},
	"anchor": {"brightness": 2.6},
	"conch": {"brightness": 1.2},
	"giant_clam": {"brightness": 1.2},
}

const OCTOPUS_BRIGHT: Dictionary[String, float] = {"octopus": 3.2, "giant_octopus": 4.6, "blue_octopus": 1.5}

static var _meshes: Dictionary[String, Mesh] = {}

## Where everything stands, by kind, for the tests.
var placed: Dictionary[String, Array] = {}
var schools: Array[MultiMeshInstance3D] = []

var _squares: Dictionary[String, Dictionary] = {}  # the places in `placed`, by kind and square of the ground
var _view: TrackView
var _part: TrackSection
var _random := RandomNumberGenerator.new()
var _volcano := 0.0                  # m from the origin, nothing is placed on it
var _patches := FastNoiseLite.new()
var _tones := FastNoiseLite.new()
var _ranks := PackedFloat32Array()  # values of the noise from low to high
var _groups: Dictionary[String, Array] = {}  # places and colors by "kind chunk"
var _spaces: Array[Vector3] = []     # around the SeaPlaces: x and z of the middle, and the radius
var _cleared: Array[Vector3] = []    # those of the decorations on the seabed


func build(track: TrackData, view: TrackView, part: TrackSection) -> void:
	_view = view
	_part = part
	_random.seed = hash(track.id + " sea" + part.key)
	if track.volcano_height > 0.0:
		_volcano = 1.06 * track.volcano_radius
	_patches.seed = hash(track.id + " reef") & 0xffff
	_patches.noise_type = FastNoiseLite.TYPE_PERLIN
	_patches.frequency = 1.0 / PATCH
	_patches.fractal_octaves = 3
	_tones.noise_type = FastNoiseLite.TYPE_PERLIN
	_tones.seed = _patches.seed + 1
	_tones.frequency = 1.0 / COLOR_PATCH
	_tones.fractal_octaves = 1
	for i in 900:
		_ranks.append(_patches.get_noise_2d(i * 7.31, (i * 389) % 900 * 6.17))
	_ranks.sort()
	var area := Rect2(view.road.plan_at(part.from_sample, 0.0), Vector2.ZERO)
	for i in range(part.from_sample, part.to_sample + 1):
		area = area.expand(view.road.plan_at(i, 0.0))
	area = area.grow(WIDEST)
	for place in track.sea_places:
		var middle := view.road.plan_at(place.at * view.samples, place.offset)
		if not area.has_point(middle):
			continue
		_spaces.append(Vector3(middle.x, SeaProps.KINDS[place.kind]["space"] * place.size, middle.y))
		if place.kind in SeaProps.DECORATIONS:
			_cleared.append(_spaces[-1])
	for zone in track.sea_zones:
		var from := maxf(zone.from * track.length, part.from_s)
		var to := minf(zone.to * track.length, part.to_s)
		if to > from:
			_fill(zone, from, to)
			view.done("reefs", (to - from) / part.length())
	for place in track.sea_places:
		var s := place.at * track.length
		if s >= part.from_s and s < part.to_s:
			_add_place(place, s / track.length * view.samples)
	for animal in track.sea_animals:
		var s := animal.at * track.length
		if s >= part.from_s and s < part.to_s:
			_add_animal(animal, s / track.length * view.samples)
	view.done("animals")
	# Last, and with random numbers of their own, so they move nothing else.
	_random.seed = hash(track.id + " crabs" + part.key)
	for zone in track.sea_zones:
		var from := maxf(zone.from * track.length, part.from_s)
		var to := minf(zone.to * track.length, part.to_s)
		if to > from:
			_place_crabs(from, to, roundi(zone.crabs * (to - from) / 100.0))
			_place_shells(from, to, roundi(zone.shells * (to - from) / 100.0))
	view.done("crabs")
	_show()


func _fill(zone: SeaZone, from: float, to: float) -> void:
	var hundreds := (to - from) / 100.0
	for i in roundi(zone.rocks * hundreds):
		_place_rock(zone, from, to)
	for i in roundi(zone.corals * hundreds):
		_place_coral(zone, from, to)
	for i in roundi(zone.seagrass * hundreds):
		var at := _find(from, to, 4.9, 20.0, 1.3, zone.cover, true)
		if at.is_finite() and at.y < -0.8:
			var size := _random.randf_range(0.55, 1.25)
			var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size * 1.1, minf(size, -at.y - 0.2), size * 1.1))
			var color := _pick(GRASS_COLORS)
			if _is_clear(at, 0.2):
				_keep("seagrass", Transform3D(turn, at), color)
	for i in roundi(zone.kelp * hundreds):
		_place_kelp(zone, from, to)
	for i in roundi(zone.starfish * hundreds):
		var at := _find(from, to, 4.9, 9.0, 1.2)
		if at.is_finite() and at.y < -0.3:
			_keep("starfish", _on_slope(at, _random.randf_range(0.7, 1.4), 0.03), _pick(STARFISH_COLORS))
	for i in roundi(zone.palms * hundreds):
		var at := _find(from, to, 7.5, 60.0, 1.5)
		if at.is_finite() and at.y > 0.9 and _is_free("palm", at, 3.2) and _has_space(at, 0.8):
			var lean := Basis(Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU), _random.randf_range(0.02, 0.16))
			var size := _random.randf_range(0.75, 1.25)
			_keep("palm", Transform3D(lean * Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at - Vector3(0, 0.15, 0)), Color.WHITE)
	_place_leaning_palms(from, to, roundi(zone.leaning_palms * hundreds))
	_place_plants(zone, from, to, roundi(zone.plants * hundreds))
	if zone.torch_every > 0.0:
		_place_torches(zone, from, to)
	for i in roundi(zone.beach_rocks * hundreds):
		var at := _find(from, to, 6.5, 45.0, 1.3)
		if at.is_finite() and at.y > -0.8 and _has_space(at, 0.5):
			_keep_rock(at, _random.randf_range(0.25, 1.0))
	for i in roundi(zone.shafts * hundreds):
		var at := _find(from, to, 8.0, 40.0, 1.0)
		if at.is_finite() and at.y < -3.0:
			_keep("shaft", Transform3D(Basis(), at), Color.WHITE)
	for i in roundi(zone.bubbles * hundreds):
		var at := _find(from, to, 5.3, 8.0, 1.0)
		if at.is_finite() and at.y < -3.0:
			for k in 26:
				_keep("bubble", Transform3D(Basis(), at), Color(_random.randf(), _random.randf(), _random.randf(), _random.randf()))


## A free place on the ground, INF if none was found. closer: more than 1 puts more near the road.
## cover: only in the clusters that take this share of the seabed, or between them if `outside`.
func _find(from: float, to: float, nearest: float, furthest: float, closer: float, cover := 1.0, outside := false) -> Vector3:
	for attempt in 6 if cover >= 1.0 else 16:
		var sample := _random.randf_range(from, to) / _view.sample_length()
		var side := -1.0 if _random.randf() < 0.5 else 1.0
		var offset := side * lerpf(nearest, furthest, _random.randf() ** closer)
		var at := _view.ground_at(sample, offset)
		if cover < 1.0:
			var good := _inside(at, cover)
			# Seagrass grows in clusters of its own, on the sand between the reefs.
			if outside:
				good = (1.0 - good) * _inside(at + Vector3(370, 0, 0), 0.6)
			if _random.randf() >= good:
				continue
		if _view.road_distance(at) >= nearest - 0.05 and _part.owns(_view, at) and Vector2(at.x, at.z).length() >= _volcano:
			return at
	return Vector3.INF


## 0 outside the clusters that take this share of the ground, 1 in the middle of one.
func _inside(at: Vector3, cover: float) -> float:
	var rank := float(_ranks.bsearch(_patches.get_noise_2d(at.x, at.z))) / _ranks.size()
	return smoothstep(1.0 - cover - SOFT_EDGE / 2.0, 1.0 - cover + SOFT_EDGE / 2.0, rank)


func _place_coral(zone: SeaZone, from: float, to: float) -> void:
	var at := _find(from, to, NEAREST + 0.7, CORALS_TO, 2.0, zone.cover)
	if not at.is_finite() or zone.kinds.is_empty():
		return
	# One reef has mostly one kind.
	var here := 1.6 * _tones.get_noise_2d(at.x * 0.45 + 900.0, at.z * 0.45) + _random.randf_range(-0.16, 0.16)
	var kind := zone.kinds[clampi(int((here * 0.9 + 0.5) * zone.kinds.size()), 0, zone.kinds.size() - 1)]
	_keep_coral(zone, kind, at, _inside(at, 0.55 * zone.cover))


## middle: 0 at the edge of a reef to 1 in its middle, where corals grow larger. base: m, of the rock below.
func _keep_coral(zone: SeaZone, kind: String, at: Vector3, middle: float, base := 0.0) -> void:
	var range_of: Vector2 = CORALS[kind]["size"]
	var size := lerpf(range_of.x, range_of.y, _random.randf() ** 1.4) * lerpf(0.72, 1.12, middle)
	var height := mesh_of(kind).get_aabb().end.y
	size = minf(size, (-at.y - 0.35) / height)
	size = minf(size, (_view.road_distance(at) - CLEAR) / _reach(kind))
	if size < 0.5 * range_of.x or not _is_free("coral", at, 0.55 * size):
		return
	var colors: Array = COLORS if zone.colors.is_empty() else Array(zone.colors)
	var place := _on_slope(at, size, CORALS[kind].get("sunk", 0.06))
	# Neighbours mostly have the same color.
	var color := _pick(colors)
	if _random.randf() < 0.72:
		color = colors[clampi(int((1.5 * _tones.get_noise_2d(at.x, at.z) + 0.5) * colors.size()), 0, colors.size() - 1)]
	color = color.lightened(_random.randf_range(0.0, 0.12))
	if not _is_clear(at, maxf(0.6 * size * _reach(kind), base)):
		return
	_keep(kind, place, color)
	_remember("coral", place)


## From the seabed up towards the light.
func _place_kelp(zone: SeaZone, from: float, to: float) -> void:
	var at := _find(from, to, 6.4, 34.0, 1.5, zone.cover)
	if not at.is_finite():
		return
	var size := _random.randf_range(KELP_SIZE.x, KELP_SIZE.y)
	size = minf(size, (-at.y - 0.6) / mesh_of("kelp").get_aabb().end.y)
	size = minf(size, (_view.road_distance(at) - CLEAR - 0.5) / _reach("kelp"))
	if size >= KELP_SIZE.x and _is_free("kelp", at, 1.3):
		var turn := Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3(size, size, size))
		if _is_clear(at, 0.5):
			_keep("kelp", Transform3D(turn, at), GRASS_COLORS[1])


## They stand where the sand meets the sea and lean to where the ground falls most, never over the road.
func _place_leaning_palms(from: float, to: float, wanted: int) -> void:
	var count := 0
	for attempt in 8 * wanted:
		if count >= wanted:
			return
		var side := -1.0 if _random.randf() < 0.5 else 1.0
		var at := _edge_of_water(from, to, side * _random.randf_range(9.0, 44.0), _random.randf() < 0.5)
		if not at.is_finite() or not _part.owns(_view, at) or _view.road_distance(at) < 7.5:
			continue
		var lowest := at.y
		var to_sea := 0.0
		for i in 16:
			var ground := _view.on_ground(at + Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0) * 8.0).y
			if ground < lowest:
				lowest = ground
				to_sea = TAU * i / 16.0
		var size := _random.randf_range(0.85, 1.25)
		var place := Transform3D(Basis(Vector3.UP, to_sea + _random.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * size), at - Vector3(0, 0.12, 0))
		if lowest > 0.1 or _view.road_distance(place * Vector3(4.5, 0, 0)) < 8.0 or not _is_free("leaning_palm", at, 4.5) \
				or not _is_free("palm", at, 3.0) or not _has_space(at, 1.5) or not _has_space(place * Vector3(3.5, 0, 0), 2.0):
			continue
		_keep("leaning_palm", place, Color.WHITE)
		count += 1


## The first dry place beside a stretch of road, coming from one of its ends. INF if it has none.
func _edge_of_water(from: float, to: float, offset: float, backward: bool) -> Vector3:
	var was_wet := false
	var step := -2.0 if backward else 2.0
	for i in range(0, ceili((to - from) / 2.0), 4):  # large steps, then small ones back to the water
		var s := (to if backward else from) + i * step
		var at := _beside(s, offset)
		if at.y > DRY and was_wet:
			for k in 3:
				var nearer := _beside(s - (k + 1) * step, offset)
				if nearer.y <= DRY:
					break
				at = nearer
			return at
		was_wet = at.y <= DRY
	return Vector3.INF


func _beside(s: float, offset: float) -> Vector3:
	return _view.ground_at(minf(s / _view.sample_length(), _view.samples - 1.0), offset)


## Groups of one kind on dry land.
func _place_plants(zone: SeaZone, from: float, to: float, wanted: int) -> void:
	if zone.plant_kinds.is_empty():
		return
	var count := 0
	for attempt in 4 * wanted:
		if count >= wanted:
			return
		var kind := zone.plant_kinds[_random.randi() % zone.plant_kinds.size()]
		var plant: Dictionary = PLANTS[kind]
		var is_tall: bool = plant.get("is_tall", false)
		var middle := _find(from, to, 5.6 if not is_tall else 8.0, 17.0 if not is_tall else 34.0, 1.7)
		if not middle.is_finite():
			continue
		for i in _random.randi_range(1, plant["group"]):
			var around: float = plant["apart"] * _random.randf_range(0.9, 1.9)
			var turn := _random.randf() * TAU
			var at := middle if i == 0 else _view.on_ground(middle + Vector3(cos(turn), 0, sin(turn)) * around)
			var size := lerpf(plant["size"].x, plant["size"].y, _random.randf())
			var reach := size * _reach(kind)
			if at.y < 0.75 or _view.road_distance(at) - reach < PLANT_CLEAR or not _part.owns(_view, at) \
					or not _is_free("plant", at, plant["apart"]) or not _is_free("palm", at, 1.0) or not _has_space(at, 0.6 * reach):
				continue
			var place := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at - Vector3(0, 0.03, 0))
			_keep(kind, place, Color.WHITE)
			_remember("plant", place)
			count += 1


## In pairs along both sides, where there is no tube. Half a step away from the marker posts.
func _place_torches(zone: SeaZone, from: float, to: float) -> void:
	for i in range(ceili(from / zone.torch_every - 0.5), ceili(to / zone.torch_every - 0.5)):
		var sample := (i + 0.5) * zone.torch_every / _view.sample_length()
		if _view.is_in_tube(sample) or _view.is_in_tube(sample + 3.0) or _view.is_in_tube(maxf(sample - 3.0, 0.0)):
			continue
		for side: float in [-1.0, 1.0]:
			_add_torch(_view.ground_at(sample, side * TORCH_AT))


func _add_torch(at: Vector3) -> void:
	var lean := Basis(Vector3.RIGHT.rotated(Vector3.UP, _random.randf() * TAU), _random.randf_range(0.0, 0.05))
	var place := Transform3D(lean * Basis(Vector3.UP, _random.randf() * TAU), at - Vector3(0, 0.12, 0))
	_keep("torch", place, Color.WHITE)
	_keep("flame", Transform3D(Basis(), place * Vector3(0, mesh_of("torch").get_aabb().end.y - 0.06, 0)), Color.WHITE)


## Its front is towards the road, unless it is turned.
func _add_place(place: SeaPlace, sample: float) -> void:
	var prop: Dictionary = SeaProps.KINDS[place.kind]
	var at := _view.ground_at(sample, place.offset)
	if place.kind == "torch":
		_add_torch(at)
		return
	var turn := _view.facing(sample) * Basis(Vector3.UP, -signf(place.offset) * PI / 2.0 + deg_to_rad(place.turn))
	if "floats" in prop and at.y < -0.3:
		at.y = -float(prop["floats"])
	else:
		if place.kind in SeaProps.HUTS:  # on the lowest ground below it
			var box := mesh_of(place.kind).get_aabb()
			for x: float in [box.position.x, box.end.x]:
				for z: float in [box.position.z, box.end.z]:
					at.y = minf(at.y, _view.on_ground(at + turn * (0.7 * place.size * Vector3(x, 0, z))).y + 0.25)
		at.y -= prop.get("sunk", 0.0) * place.size
		turn *= Basis(Vector3.BACK, deg_to_rad(prop.get("tilt", 0.0)))
	var where := Transform3D(turn.scaled(Vector3.ONE * place.size), at)
	_keep(place.kind, where, prop.get("color", Color.WHITE))
	if place.kind == "water_bungalow":
		_keep("poles", where, Color.WHITE)
	if place.kind == "pearl_shell":
		_add_pearl(where)
	if place.kind == "sign_crab":
		_keep("crab_sign", where, Color.WHITE)
	if place.kind in SeaProps.OCTOPUSES and place.den:
		_add_den(place.kind, where)


## Two rocks beside and behind an octopus, and a slab across them, so it looks out from below.
func _add_den(kind: String, where: Transform3D) -> void:
	var size := where.basis.get_scale().x
	var upright := where.orthonormalized()
	var arm := size * _reach(kind)
	var top := size * (mesh_of(kind).get_aabb().end.y - float(SeaProps.KINDS[kind]["sunk"]))
	var ground := size * float(SeaProps.KINDS[kind]["sunk"])  # above the origin, which is in the sand
	for rock in SeaProps.DEN:
		var large := maxf(1.15 * top / float(rock["height"]), 0.55 * arm)
		var turn := Basis(Vector3.UP, deg_to_rad(rock["turn"])).scaled(Vector3.ONE * large)
		var place := upright * Transform3D(turn, Vector3(rock["aside"] * arm, ground - 0.2 * top, -rock["back"] * arm))
		_keep("boulder_%d" % rock["shape"], place, Color.WHITE)
		_list("den").append(place)
	var slab := Basis(Vector3.RIGHT, deg_to_rad(9.0)) * Basis(Vector3.UP, PI / 2.0 + 0.15).scaled(Vector3(1.5, 0.8, 1.3) * arm)
	var on_top := upright * Transform3D(slab, Vector3(0, ground + 0.90 * top, -1.35 * arm))
	_keep("boulder_%d" % SeaProps.SLAB, on_top, Color.WHITE)
	_list("den").append(on_top)


## It lights the inside of its shell, and nothing else, which saves up to 0.7 ms.
func _add_pearl(shell: Transform3D) -> void:
	var at := Vector3(SeaProps.PEARL.x, SeaProps.PEARL.y, SeaProps.PEARL.z)
	_keep("pearl", shell * Transform3D(Basis(), at), Color.WHITE)
	var light := OmniLight3D.new()
	light.position = shell * (at + Vector3(0, 0.45, 0.35))
	light.light_color = Color(1.0, 0.86, 0.80)
	light.light_energy = 1.6
	light.omni_range = 4.0
	light.light_cull_mask = PEARL_LAYER
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	add_child(light)


## In groups of two to four. They face the rider who comes, so they run sideways, away from the road.
func _place_crabs(from: float, to: float, wanted: int) -> void:
	var count := 0
	for attempt in 12 * wanted:
		if count >= wanted:
			return
		var middle := _random.randf_range(from, to) / _view.sample_length()
		var side := -1.0 if _random.randf() < 0.5 else 1.0
		var out := _random.randf_range(CRABS_AT.x, CRABS_AT.y)
		for i in _random.randi_range(2, 4):
			var sample := clampf(middle + _random.randf_range(-2.2, 2.2) / _view.sample_length(), 0.0, _view.samples - 1.0)
			var offset := clampf(out + _random.randf_range(-1.0, 1.0), CRABS_AT.x, CRABS_AT.y)
			var at := _view.ground_at(sample, side * offset)
			var end := _view.ground_at(clampf(sample + _random.randf_range(-0.5, 0.5) / _view.sample_length(), 0.0, _view.samples - 1.0), side * (offset + CRAB_RUNS))
			var size := _random.randf_range(1.35, 1.8)
			var custom := Color(_random.randf(), side * at.distance_to(end) / size, _random.randf(), float(_random.randf() < 0.45))
			if _view.is_in_tube(sample) or not _part.owns(_view, at) or not _is_free("crab", at, 1.0) or not _is_beach(at) \
					or not _is_beach(at.lerp(end, 0.5)) or not _is_beach(end):
				continue
			var right := (end - at).normalized() * side
			var back := right.cross(Vector3.UP).normalized()
			_keep("crab", Transform3D(Basis(right, back.cross(right), back) * size, at), custom)
			count += 1


func _place_shells(from: float, to: float, wanted: int) -> void:
	for i in wanted:
		var at := _find(from, to, 4.2, 8.0, 1.2)
		if at.is_finite() and _is_beach(at):
			_keep("shell", _on_slope(at, _random.randf_range(0.10, 0.19), 0.25), Color.WHITE)


## Dry sand with nothing on it.
func _is_beach(at: Vector3) -> bool:
	return at.y > 0.35 and _view.road_distance(at) > PLANT_CLEAR and _has_space(at, 0.3) \
			and _is_free("plant", at, 0.8) and _is_free("palm", at, 0.8) and _is_free("leaning_palm", at, 1.5) and _is_free("rock", at, 1.0) and _is_free("torch", at, 0.6)


## False where a decoration stands on the seabed.
func _is_clear(at: Vector3, needed: float) -> bool:
	return not _cleared.any(func(other: Vector3) -> bool: return Vector2(at.x - other.x, at.z - other.z).length() < other.y + needed)


## False beside a hut or another SeaPlace.
func _has_space(at: Vector3, needed: float) -> bool:
	return not _spaces.any(func(other: Vector3) -> bool: return Vector2(at.x - other.x, at.z - other.z).length() < other.y + needed)


## Large ones carry corals.
func _place_rock(zone: SeaZone, from: float, to: float) -> void:
	var size := _random.randf_range(0.7, 3.4)
	var at := _find(from, to, NEAREST + BoulderMesh.REACH * size, CORALS_TO + 6.0, 1.3, minf(1.0, 1.2 * zone.cover))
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
				Vector3(at.x + cos(turn) * out, top.end.y - 0.22 * top.size.y, at.z + sin(turn) * out), 0.8, (0.8 * BoulderMesh.REACH + 0.35) * size)


## Returns the space it takes.
func _keep_rock(at: Vector3, size: float) -> AABB:
	var upright := Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)
	var shape: int = BOULDERS[_random.randi() % BOULDERS.size()]
	var tilt := Basis(Vector3.RIGHT, _random.randf_range(-0.2, 0.2)) * Basis(Vector3.BACK, _random.randf_range(-0.2, 0.2))
	var stretch := Vector3(_random.randf_range(0.85, 1.2), _random.randf_range(0.8, 1.4), _random.randf_range(0.85, 1.2))
	var sunk := -_random.randf_range(0.15, 0.35) * stretch.y * BoulderMesh.create(shape).get_aabb().size.y
	var place := Transform3D(Basis(Quaternion(Vector3.UP, _up(at))) * upright.basis, at) \
			* Transform3D(tilt * Basis.from_scale(stretch), Vector3(0, sunk, 0))
	if not _is_clear(at, 0.8 * BoulderMesh.REACH * size):
		return place * BoulderMesh.create(shape).get_aabb()
	_keep("boulder_%d" % shape, place, Color.WHITE)
	_remember("rock", upright)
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
	_list(kind)
	if kind not in _squares:
		return true
	var squares := _squares[kind]
	var from := Vector2i(floori((at.x - space) / SQUARE), floori((at.z - space) / SQUARE))
	var to := Vector2i(floori((at.x + space) / SQUARE), floori((at.z + space) / SQUARE))
	for x in range(from.x, to.x + 1):
		for z in range(from.y, to.y + 1):
			for other: Vector3 in squares.get(Vector2i(x, z), []):
				if other.distance_to(at) < space:
					return false
	return true


func _remember(kind: String, place: Transform3D) -> void:
	_list(kind).append(place)
	if kind not in _squares:
		_squares[kind] = {}
	var square := Vector2i(floori(place.origin.x / SQUARE), floori(place.origin.z / SQUARE))
	if square not in _squares[kind]:
		_squares[kind][square] = []
	_squares[kind][square].append(place.origin)


func _list(kind: String) -> Array:
	if kind not in placed:
		placed[kind] = []
	return placed[kind]


func _pick(colors: Array) -> Color:
	return colors[_random.randi() % colors.size()]


## They stand close together and fill the view, see shaders/sea/sea_coral.gdshader.
static func is_dense(kind: String) -> bool:
	return kind in CORALS or kind == "kelp"


static func has_versions(kind: String) -> bool:
	return kind in CORALS or kind in PLANTS or kind in ["kelp", "palm", "leaning_palm"]


## m, where the light version begins and ends.
static func levels_of(kind: String) -> Vector2:
	if kind in PLANTS:
		return TALL_LEVELS if PLANTS[kind].get("is_tall", false) else PLANT_LEVELS
	return LEVELS


func _keep(kind: String, place: Transform3D, color: Color) -> void:
	var chunk := int(_view.along_road(place.origin).x * _view.sample_length() / CHUNK)
	var key := "%s %d" % [kind, chunk]
	if has_versions(kind):
		key = "%s %d %d" % [kind, floori(place.origin.x / SMALL_CHUNK), floori(place.origin.z / SMALL_CHUNK)]
	if key not in _groups:
		_groups[key] = [[] as Array[Transform3D], [] as Array[Color]]
	_groups[key][0].append(place)
	_groups[key][1].append(color)
	if kind not in ["bubble"] and not kind.begins_with("boulder"):
		_remember(kind, place)


func _show() -> void:
	for key in _groups:
		_view.done("meshes", 1.0 / _groups.size())
		var kind := key.get_slice(" ", 0)
		var places: Array[Transform3D] = _groups[key][0]
		var colors: Array[Color] = _groups[key][1]
		if kind in ["palm", "leaning_palm"]:
			_show_palms(kind, places)
			continue
		if has_versions(kind):
			var levels := levels_of(kind)
			_add_version(_many(mesh_of(kind), places, colors, false), material_of(kind), Vector2(0.0, levels.x), places, true)
			var far := Vector2(levels.x, 0.0)  # its own end is hidden by the water, or too small to see
			_add_version(_many(mesh_of(kind + "_far"), places, colors, false), far_material(kind, far), far, places, levels == TALL_LEVELS, levels.y * Detail.reach)
			continue
		var group := MultiMeshInstance3D.new()
		group.multimesh = _many(mesh_of(kind), places, colors, kind in ["bubble", "crab", "sign_crab"])
		group.material_override = material_of(kind)
		group.visibility_range_end = (GRASS_VISIBLE if kind in ["seagrass", "bubble", "starfish"] else CORAL_VISIBLE) * Detail.reach
		if kind in SeaProps.KINDS or kind in ["flame", "poles"]:
			group.visibility_range_end = 700.0 if kind in SeaProps.HUTS or kind == "poles" else 260.0
		if kind in ["crab", "shell"]:
			group.visibility_range_end = 75.0
		if kind in ["sign_crab", "crab_sign"]:
			group.visibility_range_end = 160.0
			group.custom_aabb = group.multimesh.get_aabb().grow(0.5)
		if kind in SeaProps.FLAMINGOS:
			group.custom_aabb = group.multimesh.get_aabb().grow(0.6)  # they turn their heads
		if kind == "pearl_shell":
			group.layers |= PEARL_LAYER
		if kind == "crab":
			group.custom_aabb = group.multimesh.get_aabb().grow(CRAB_RUNS + 0.5)
		if kind in ["shaft", "bubble"]:
			group.custom_aabb = AABB(places[0].origin, Vector3.ZERO).merge(group.multimesh.get_aabb()).grow(24.0)
		if kind in ["seagrass", "shaft", "bubble", "starfish", "flame", "poles", "pearl", "shell"]:
			group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_groups.clear()


## what: a MultiMesh, or the mesh of a single plant. visible_to: m, for a version without an end of its own.
func _add_version(what: Resource, material: ShaderMaterial, shown: Vector2, places: Array[Transform3D], shadows: bool, visible_to := 0.0) -> void:
	var mesh: Mesh = what.mesh if what is MultiMesh else what
	var apart := Detail.apart_of(Detail.box_of(mesh, places), places)
	for part in Detail.parts_of(shown, apart, material.shader == SeaLook.PLANT and shown != PALM_VERSIONS["_furthest"]):
		var instance: GeometryInstance3D
		if what is MultiMesh:
			instance = MultiMeshInstance3D.new()
			instance.multimesh = what
		else:
			instance = MeshInstance3D.new()
			instance.mesh = mesh
			instance.transform = places[0]
		instance.material_override = material if part["is_changing"] else SeaLook.calm(material)
		instance.visibility_range_begin = part["range"].x
		instance.visibility_range_end = part["range"].y if part["range"].y > 0.0 else visible_to
		if not shadows:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)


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
func _show_palms(kind: String, places: Array[Transform3D]) -> void:
	for place in places:
		for level in PALM_VERSIONS:
			_add_version(mesh_of(kind + level), material_of("palm") if level == "" else far_material("palm", PALM_VERSIONS[level]),
					PALM_VERSIONS[level], [place], level != "_furthest")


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
			"flame":
				_meshes[kind] = SeaProps.flame()
			"umbrella":
				_meshes[kind] = SeaProps.umbrella()
			"sign_crab":
				_meshes[kind] = mesh_of("crab")
			"crab_sign":
				_meshes[kind] = SeaProps.crab_sign()
			"poles":
				_meshes[kind] = SeaProps.poles()
			"pearl":
				_meshes[kind] = SeaProps.pearl()
			"shell":
				_meshes[kind] = mesh_of("conch")
			_:
				_meshes[kind] = load("res://models/sea/%s.res" % kind)
	return _meshes[kind]


## shown: from where to where, see shaders/detail.gdshaderinc; zero for plants that are always simple.
static func far_material(kind: String, shown := Vector2.ZERO) -> ShaderMaterial:
	var settings: Dictionary = {"is_far": true, "shown": shown}
	if kind in CORALS:
		settings["painted"] = CORALS[kind]["painted"]
	elif kind == "palm":
		settings.merge({"sway": 0.012, "brightness": 1.2})
	else:
		settings.merge(_plant_look(kind))
	return SeaLook.shared("%s far %.0f" % [kind, shown.x], SeaLook.OBJECT if shown == Vector2.ZERO else SeaLook.CORAL if is_dense(kind) else SeaLook.PLANT, settings)


static func _plant_look(kind: String) -> Dictionary:
	return {"sway": 0.05, "brightness": 1.5, "grows": 0.12} if kind == "kelp" else {"sway": 0.012, "brightness": 1.15}


static func material_of(kind: String) -> ShaderMaterial:
	if kind.begins_with("boulder"):
		var picture := "res://textures/boulders/set_0%d_" % (1 if int(kind.get_slice("_", 1)) < BoulderMesh.FIRST_SET else 2)
		return SeaLook.shared(picture, SeaLook.OBJECT, {"color_map": load(picture + "color.jpg"),
				"normal_map": load(picture + "normal.jpg"), "brightness": 1.35})
	if kind.ends_with("_swimming"):
		return SeaLook.shared(kind, SeaLook.SWIM, ANIMALS[kind].merged({"color_map": load("res://textures/sea/%s_color.jpg" % kind.trim_suffix("_swimming"))}))
	if kind in ANIMALS:
		return SeaLook.model(kind, SeaLook.SWIM, ANIMALS[kind])
	if kind in CORALS:
		return SeaLook.model(kind, SeaLook.CORAL, {"painted": CORALS[kind]["painted"], "sway": CORALS[kind]["sway"], "shown": Vector2(0.0, LEVELS.x)})
	if kind in PLANTS or kind == "kelp":
		return SeaLook.model(kind, SeaLook.CORAL if is_dense(kind) else SeaLook.PLANT, _plant_look(kind).merged({"shown": Vector2(0.0, levels_of(kind).x)}))
	if kind == "sign_crab":
		return SeaLook.shared(kind, SeaLook.CRAB, {"color_map": load("res://textures/sea/crab_color.jpg"), "holds_sign": 1.0})
	if kind == "crab_sign":
		return SeaLook.shared(kind, SeaLook.CRAB_SIGN, {"color_map": load("res://textures/sea/crab_sign.png")})
	if kind in ["umbrella", "poles"]:
		return SeaLook.shared("built", SeaLook.OBJECT, {"is_far": true})
	if kind in SeaProps.FLAMINGOS:
		var is_feeding := kind == "flamingo_feeding"
		return SeaLook.shared(kind, SeaLook.FLAMINGO, {"color_map": load("res://textures/sea/flamingo_color.jpg"),
				"normal_map": load("res://textures/sea/flamingo_normal.jpg"), "feeds": is_feeding, "neck_at": 0.35 if is_feeding else 0.25})
	if kind in SeaProps.OCTOPUSES:
		var box := mesh_of(kind).get_aabb()
		return SeaLook.model(kind, SeaLook.OCTOPUS, {"reach": _reach(kind), "body_from": 0.45 * box.end.y, "brightness": OCTOPUS_BRIGHT[kind]})
	if kind in SeaProps.KINDS:
		return SeaLook.model(kind, SeaLook.OBJECT, DECORATION_LOOK.get(kind, {}))
	match kind:
		"crab":
			return SeaLook.model(kind, SeaLook.CRAB)
		"shell":
			return material_of("conch")
		"pearl":
			return SeaLook.shared(kind, SeaLook.PEARL)
		"flame":
			return SeaLook.shared(kind, SeaLook.FLAME)
		"seagrass":
			return SeaLook.shared(kind, SeaLook.SEAGRASS, {"tuft_map": preload("res://textures/grass/tuft.png"), "visible_to": GRASS_VISIBLE})
		"shaft":
			return SeaLook.shared(kind, SeaLook.SHAFTS)
		"bubble":
			return SeaLook.shared(kind, SeaLook.BUBBLES)
		"starfish":
			return SeaLook.model(kind, SeaLook.OBJECT, {"painted": 0.5})
	return SeaLook.model(kind, SeaLook.PLANT, {"sway": 0.012, "brightness": 1.2, "shown": Vector2(0.0, PALM_DETAILS.x)})
