class_name AutumnLeaves
extends Node3D
## Leaves that drift down near trees, and leaves lying under them, also on the road.

const FALLING := 900         # around the camera, when under trees
const PATCHES := 5000        # of fallen leaves along the whole lap, for an amount of 1
const PER_PATCH := 6
const FALLEN_VISIBLE := 45.0 # m
const CHUNKS := 32
const REACH := 6.5           # m from the trunk
const LIFT := 0.015          # m above the road or ground

## Every patch of fallen leaves, for the tests.
var fallen: Array[Transform3D] = []

var _falling: ShaderMaterial
var _near_trees := PackedFloat32Array()  # for each sample of the track, 0 to 1
var _amount := 0.0


func build(track: TrackData, view: TrackView, trees: Trees) -> void:
	_amount = track.falling_leaves
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " leaves")
	var by_road: Array[Vector2] = []  # sample and offset of each trunk
	_near_trees.resize(TrackView.SAMPLES)
	for i in trees.placed.size():
		var place := view.along_road(trees.placed[i].origin)
		if absf(place.y) > 13.0 or trees.species[i] == "fir":
			continue
		by_road.append(place)
		for k in range(-5, 6):
			var sample := posmod(int(place.x) + k, TrackView.SAMPLES)
			_near_trees[sample] = maxf(_near_trees[sample], 1.0 - absf(k) / 6.0)
	_add_falling()
	if not by_road.is_empty():
		_add_fallen(view, by_road, random)


## Call every frame with the rider's place on the lap.
func follow(sample: float, delta: float) -> void:
	var wanted := _amount * lerpf(0.12, 1.0, _near_trees[int(sample) % TrackView.SAMPLES])
	var now: float = _falling.get_shader_parameter("amount")
	_falling.set_shader_parameter("amount", move_toward(now, wanted, 0.5 * delta))


func _add_falling() -> void:
	_falling = ShaderMaterial.new()
	_falling.shader = preload("res://shaders/falling_leaves.gdshader")
	_falling.set_shader_parameter("leaf_map", preload("res://textures/leaves/oak.png"))
	_falling.set_shader_parameter("amount", 0.0)
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _leaf_mesh(_falling)
	multimesh.instance_count = FALLING
	for i in FALLING:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	# The shader moves them to the camera, so never hide them for being off screen.
	instance.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _add_fallen(view: TrackView, by_road: Array[Vector2], random: RandomNumberGenerator) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fallen_leaves.gdshader")
	material.set_shader_parameter("leaf_map", preload("res://textures/leaves/oak.png"))
	material.set_shader_parameter("visible_to", FALLEN_VISIBLE)
	var chunks: Array = []
	for chunk in CHUNKS:
		chunks.append([] as Array[Transform3D])
	for i in int(PATCHES * _amount):
		var trunk := by_road[random.randi() % by_road.size()]
		var away := Vector2.from_angle(random.randf() * TAU) * REACH * sqrt(random.randf())
		var offset := trunk.y + away.y
		# Traffic blows most leaves off the road.
		if absf(offset) < TrackView.ROAD_HALF_WIDTH - 0.4 and random.randf() < 0.6:
			continue
		var sample := fposmod(trunk.x + away.x / view.sample_length(), TrackView.SAMPLES)
		var up := view.surface_normal(sample, offset)
		var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, random.randf() * TAU)
		var place := Transform3D(turn, view.surface_at(sample, offset) + Vector3.UP * LIFT)
		fallen.append(place)
		chunks[int(sample * CHUNKS / TrackView.SAMPLES) % CHUNKS].append(place)
	var mesh := _patch_mesh(material)
	for places: Array[Transform3D] in chunks:
		view.add_group(self, mesh, places, FALLEN_VISIBLE + 35.0, false)


## A few leaves lying flat, spread over about 1.5 m. The vertex color holds the number of
## the leaf, for its picture.
static func _patch_mesh(material: Material) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in PER_PATCH:
		var middle := Vector3(random.randf_range(-0.8, 0.8), 0.0, random.randf_range(-0.8, 0.8))
		var turn := Basis(Vector3.UP, random.randf() * TAU) \
				* Basis(Vector3.RIGHT, random.randf_range(-0.1, 0.1))
		var size := random.randf_range(0.17, 0.27)
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0),
				Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(Color(float(leaf) / PER_PATCH, 0, 0))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(corner.x, 1.0 - corner.y))
			st.add_vertex(middle + turn * Vector3(corner.x - 0.5, 0, 0.5 - corner.y) * size)
	st.set_material(material)
	return st.commit()


static func _leaf_mesh(material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1),
			Vector2(0, 1)]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(corner.x, 1.0 - corner.y))
		st.add_vertex(Vector3.RIGHT * (corner.x - 0.5) + Vector3.UP * (corner.y - 0.5))
	st.set_material(material)
	return st.commit()
