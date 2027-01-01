class_name Volcano
extends MeshInstance3D
## A volcano in the middle of an island (the origin): a cone with gullies, which gets steeper towards
## the crater, with a jungle on its slopes. One mesh and one draw call, and one for each kind of tree. The ground below it is level (see OctopusTrack.land).

const RINGS := 48
const SPOKES := 112
const CRATER := 0.17         # of the radius
const CRATER_DEPTH := 18.0   # m
const GULLIES := 9.0         # m, height of the ridges between them
const BELOW := 3.0           # m, the edge goes into the ground
## Trees on the slopes: how many, smallest and largest size. They are always far away, so these are the
## lightest versions of the plants on the beaches.
const TREES: Dictionary[String, Vector3] = {
	"palm_furthest": Vector3(230, 0.9, 1.5),
	"banana_far": Vector3(150, 1.2, 2.2),
	"windmill_palm_far": Vector3(150, 0.9, 1.6),
}
const TREES_FROM := 0.40     # of the radius; rock above it

var _height := 0.0
var _radius := 0.0
var _foot := 0.0
var _noise := FastNoiseLite.new()


## foot: height of the ground around it.
func build(track: TrackData, foot: float) -> void:
	_height = track.volcano_height
	_radius = track.volcano_radius
	_foot = foot
	_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	_noise.seed = hash(track.id + " volcano") & 0xffff
	_noise.frequency = 1.0
	_noise.fractal_octaves = 3
	mesh = _make_mesh()
	var material := SeaLook.sandy(SeaLook.VOLCANO)
	material.set_shader_parameter("grass_map", preload("res://textures/grass/color.jpg"))
	material.set_shader_parameter("rock_map", preload("res://textures/rock/color.jpg"))
	material.set_shader_parameter("foot", _foot)
	material.set_shader_parameter("top", _foot + _height)
	material.set_shader_parameter("crater", CRATER * _radius)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plant(track)


## More of them lower down, and in clusters.
func _plant(track: TrackData) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " jungle")
	for kind in TREES:
		var places: Array[Transform3D] = []
		while places.size() < int(TREES[kind].x):
			var out := lerpf(1.0, TREES_FROM, random.randf() ** 1.5)
			var at := Vector2.from_angle(random.randf() * TAU) * out * _radius
			if random.randf() > 0.55 + 1.6 * _noise.get_noise_2d(at.x / 31.0 + 50.0, at.y / 31.0):
				continue
			var lean := Basis(Vector3.RIGHT.rotated(Vector3.UP, random.randf() * TAU), random.randf_range(0.0, 0.14))
			places.append(Transform3D(lean * Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * random.randf_range(TREES[kind].y, TREES[kind].z)),
					Vector3(at.x, height_at(at) - 0.3, at.y)))
		var trees := MultiMeshInstance3D.new()
		trees.multimesh = MultiMesh.new()
		trees.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		trees.multimesh.use_colors = true
		trees.multimesh.mesh = SeaLife.mesh_of(kind)
		trees.multimesh.instance_count = places.size()
		for i in places.size():
			trees.multimesh.set_instance_transform(i, places[i])
			trees.multimesh.set_instance_color(i, Color.WHITE)
		trees.material_override = SeaLife.far_material(kind.trim_suffix("_furthest").trim_suffix("_far"))
		trees.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trees)


## Height above the sea at a place, also outside the volcano, where it goes into the ground.
func height_at(at: Vector2) -> float:
	var out := at.length() / _radius
	var toward := at.normalized()
	out *= 1.0 + 0.14 * _noise.get_noise_2d(toward.x * 1.1 + 7.0, toward.y * 1.1) * smoothstep(0.0, 0.3, out)
	var share := ((1.0 - clampf(out, CRATER, 1.0)) / (1.0 - CRATER)) ** 1.6
	var y := _height * share
	var ridges := 1.0 - 2.0 * absf(_noise.get_noise_3d(toward.x * 3.4, toward.y * 3.4, out * 1.3)) * 2.2
	y += GULLIES * ridges * smoothstep(CRATER, 0.4, out) * (1.0 - smoothstep(0.55, 0.95, out))
	y += 7.0 * _noise.get_noise_2d(toward.x * 1.7, toward.y * 1.7 + 3.0) * smoothstep(0.05, CRATER, out) * (1.0 - smoothstep(CRATER, 0.4, out))
	if out < CRATER:
		y -= CRATER_DEPTH * (1.0 - smoothstep(0.25, 1.0, out / CRATER))
	return _foot + y - BELOW * smoothstep(0.93, 1.04, out)


func _make_mesh() -> ArrayMesh:
	var points := PackedVector3Array([Vector3(0, height_at(Vector2(0.01, 0)), 0)])
	var normals := PackedVector3Array([Vector3.UP])
	var indices := PackedInt32Array()
	for ring in range(1, RINGS + 1):
		for spoke in SPOKES:
			var at := Vector2.from_angle(TAU * (spoke + 0.5 * (ring % 2)) / SPOKES) * 1.1 * _radius * ring / RINGS
			points.append(Vector3(at.x, height_at(at), at.y))
			normals.append(Vector3(height_at(at - Vector2(1.5, 0)) - height_at(at + Vector2(1.5, 0)), 3.0,
					height_at(at - Vector2(0, 1.5)) - height_at(at + Vector2(0, 1.5))).normalized())
	for spoke in SPOKES:
		indices.append_array([0, 1 + spoke, 1 + (spoke + 1) % SPOKES])
	for ring in RINGS - 1:
		for spoke in SPOKES:
			var a := 1 + ring * SPOKES + spoke
			var b := 1 + ring * SPOKES + (spoke + 1) % SPOKES
			if ring % 2 == 1:  # the inner ring is not turned, the outer one is half a step ahead
				indices.append_array([a, a + SPOKES, b, b, a + SPOKES, b + SPOKES])
			else:
				indices.append_array([a, b + SPOKES, b, a, a + SPOKES, b + SPOKES])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made
