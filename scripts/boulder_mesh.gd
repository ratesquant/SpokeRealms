class_name BoulderMesh
extends RefCounted
## Boulders: 13 scanned rocks with moss, 2 m long at size 1 (see models/boulders/SOURCE.txt).
## Each one is turned, stretched, tilted and sunk into the ground in its own way, so they never
## look the same. Godot picks lighter levels of detail by the size on the screen.

const SHAPES := 13
const FIRST_SET := 6         # shapes of the first set; the others use the pictures of the second
const REACH := 1.25          # m from the middle to the edge at size 1, stretched
const TINT := Color(1.12, 1.12, 1.12)

static var _meshes: Dictionary[int, ArrayMesh] = {}
static var _materials: Dictionary[int, StandardMaterial3D] = {}


static func create(shape: int) -> ArrayMesh:
	if shape not in _meshes:
		var mesh: ArrayMesh = load("res://models/boulders/boulder_%02d.res" % (shape + 1))
		mesh.surface_set_material(0, _material(1 if shape < FIRST_SET else 2))
		_meshes[shape] = mesh
	return _meshes[shape]


## The shape at a place, always the same for that place.
static func shape_at(place: Transform3D) -> int:
	return _random_at(place).randi() % SHAPES


## How it lies there. `place` is on the ground and turned upright, `up` is square to the ground.
static func lying(place: Transform3D, up: Vector3) -> Transform3D:
	var random := _random_at(place)
	var shape := random.randi() % SHAPES
	var stretch := Vector3(random.randf_range(0.85, 1.2), random.randf_range(0.85, 1.35), random.randf_range(0.85, 1.2))
	var tilt := Basis(Vector3.RIGHT, random.randf_range(-0.22, 0.22)) * Basis(Vector3.BACK, random.randf_range(-0.22, 0.22))
	var height := create(shape).get_aabb().size.y * stretch.y
	var sunk := Vector3(0, -height * random.randf_range(0.2, 0.45), 0)
	var level := Transform3D(Basis(Quaternion(Vector3.UP, up)) * place.basis, place.origin)
	return level * Transform3D(tilt * Basis.from_scale(stretch), sunk)


static func _random_at(place: Transform3D) -> RandomNumberGenerator:
	var random := RandomNumberGenerator.new()
	random.seed = hash(Vector2i((Vector2(place.origin.x, place.origin.z) * 50.0).round()))
	return random


static func _material(number: int) -> StandardMaterial3D:
	if number not in _materials:
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://textures/boulders/set_%02d_color.jpg" % number)
		material.albedo_color = TINT
		material.normal_enabled = true
		material.normal_texture = load("res://textures/boulders/set_%02d_normal.jpg" % number)
		material.roughness = 0.95
		material.metallic_specular = 0.2
		_materials[number] = material
	return _materials[number]
