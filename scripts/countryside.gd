class_name Countryside
extends Node3D
## Things in the fields beside the road: hay bales, sheep and cows.

const HAY := Color(2.7, 2.05, 1.05)
## Nearest and furthest from the centre line (m), and the smallest space between two.
const HERDS: Dictionary[String, Vector3] = {
	"bale": Vector3(13.0, 38.0, 2.0), "sheep": Vector3(13.0, 38.0, 2.0), "cow": Vector3(12.0, 24.0, 3.2),
}
## Every herd is of one breed, but every third herd of cows has a bull.
const BREEDS: Dictionary[String, Array] = {
	"sheep": ["black_faced", "white"], "cow": ["simmental", "holstein"],
}
const BULL := "charolais"
const GRAZING := 0.65        # share of the animals
const SINK := 0.03           # m, so no hoof is above uneven ground
const VISIBLE := 330.0       # m, for animals
## Off-white, or they are too bright in the sun.
const COAT_TINT := Color(0.86, 0.84, 0.80)

static var _animals: Dictionary[String, Mesh] = {}

## Everything placed, by kind, for the tests.
var placed: Dictionary[String, Array] = {"bale": [], "sheep": [], "cow": []}
## The breed of each animal, in the same order as in `placed`.
var breeds: Dictionary[String, Array] = {"sheep": [], "cow": []}

var _part: TrackSection
var _random := RandomNumberGenerator.new()


func build(track: TrackData, view: TrackView, trees: Trees, scenery: Scenery,
		part: TrackSection) -> void:
	_random.seed = hash(track.id + " countryside" + part.key)
	_part = part
	_place_groups(track, "bale", part.share(track.hay_bale_count), view, trees, scenery)
	_place_groups(track, "sheep", part.share(track.sheep_count), view, trees, scenery)
	_place_groups(track, "cow", part.share(track.cow_count), view, trees, scenery)
	var bale := PropMesh.new(1.3).post(Vector3(-0.62, 0.68, 0), Vector3(0.62, 0.68, 0), 0.74, 0.74, 18) \
			.commit("hay", HAY)
	_show("bale", bale)
	for kind in breeds:
		for i in placed[kind].size():
			_add_animal(breeds[kind][i], placed[kind][i])


func _add_animal(breed: String, place: Transform3D) -> void:
	var animal := MeshInstance3D.new()
	animal.mesh = _animal_mesh(breed, "grazing" if _random.randf() < GRAZING else "standing")
	animal.transform = place.translated_local(Vector3(0, -SINK, 0)) \
			.scaled_local(Vector3.ONE * _random.randf_range(0.92, 1.05))
	animal.visibility_range_end = VISIBLE
	add_child(animal)


## Made by tools/convert_animals.gd. Godot picks the level of detail.
static func _animal_mesh(breed: String, pose: String) -> Mesh:
	var key := "%s_%s" % [breed, pose]
	if key not in _animals:
		var mesh: ArrayMesh = load("res://models/animals/%s.res" % key)
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://textures/animals/%s_color.jpg" % breed)
		material.albedo_color = COAT_TINT
		material.normal_enabled = true
		material.normal_texture = load("res://textures/animals/%s_normal.jpg" % breed)
		material.roughness = 0.95
		material.metallic_specular = 0.2
		mesh.surface_set_material(0, material)
		_animals[key] = mesh
	return _animals[key]


func _show(kind: String, mesh: Mesh) -> void:
	var places: Array[Transform3D] = []
	places.assign(placed[kind])
	TrackView.add_group(self, mesh, places, 0.0, true)


func _place_groups(track: TrackData, kind: String, count: int, view: TrackView, trees: Trees, scenery: Scenery) -> void:
	var herd := HERDS[kind]
	var herds := _part.number
	for attempt in 60:
		if placed[kind].size() >= count:
			return
		var sample := _part.from_sample + _random.randf() * (_part.to_sample - _part.from_sample)
		var middle := (1.0 if _random.randf() < 0.5 else -1.0) * _random.randf_range(herd.x, herd.y)
		var before: int = placed[kind].size()
		for i in _random.randi_range(3, 6):
			var offset := middle + _random.randf_range(-5.0, 5.0)
			var beside := sample + _random.randf_range(-9.4, 9.4) / view.sample_length()
			if absf(offset) < 9.5 or view.distance_to_bridge(beside) < 45.0 \
					or Scenery.is_in_field(track, view, view.wrap_sample(beside), offset):
				continue
			var at := view.surface_at(view.wrap_sample(beside), offset)
			if view.road_distance(at) < 9.0 or not _part.owns(view, at) or scenery.is_near_house(at) or scenery.is_at_boulder(at, 1.6) or (trees != null and trees.nearest_trunk(at) < 2.5) \
					or placed[kind].any(func(other: Transform3D) -> bool:
						return other.origin.distance_to(at) < herd.z):
				continue
			var up := view.surface_normal(view.wrap_sample(beside), offset)
			if up.y < 0.93:
				continue  # bales roll away
			placed[kind].append(Transform3D(Basis(Quaternion(Vector3.UP, up))
					* Basis(Vector3.UP, _random.randf() * TAU), at))
			if kind in BREEDS:
				var is_bull: bool = kind == "cow" and herds % 3 == 0 and placed[kind].size() == before + 1
				breeds[kind].append(BULL if is_bull else BREEDS[kind][herds % BREEDS[kind].size()])
		if placed[kind].size() > before:
			herds += 1
