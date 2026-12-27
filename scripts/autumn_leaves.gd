class_name AutumnLeaves
extends Node3D
## Leaves that drift down near trees, and leaves lying under them, also on the road.

const PATCHES := 5000        # of fallen leaves per mile, for an amount of 1
const PER_PATCH := 6
const FALLEN_VISIBLE := 45.0 # m
const CHUNK := 50.0          # m of the lap drawn as one piece
const REACH := 6.5           # m from the trunk
const LIFT := 0.015          # m above the road or ground

## Every patch of fallen leaves, for the tests.
var fallen: Array[Transform3D] = []

var _near_trees: Dictionary[int, float] = {}  # by sample, 0 to 1
var _amount := 0.0


func build(track: TrackData, view: TrackView, trees: Trees, part: TrackSection) -> void:
	_amount = track.falling_leaves
	var random := RandomNumberGenerator.new()
	random.seed = hash(track.id + " leaves" + part.key)
	var by_road: Array[Vector2] = []  # sample and offset of each trunk
	for i in trees.placed.size():
		var place := view.along_road(trees.placed[i].origin)
		if absf(place.y) > 13.0 or trees.species[i] == "fir":
			continue
		by_road.append(place)
		var reach := roundi(18.0 / view.sample_length())
		for k in range(1 - reach, reach):
			var sample := int(view.wrap_sample(int(place.x) + k))
			_near_trees[sample] = maxf(_near_trees.get(sample, 0.0), 1.0 - absf(k) / reach)
	if not by_road.is_empty():
		_add_fallen(view, by_road, random, part)


## How close the trees are at a sample of the road, 0 to 1.
func under_trees(sample: float) -> float:
	return _near_trees.get(int(sample), 0.0)


func _add_fallen(view: TrackView, by_road: Array[Vector2], random: RandomNumberGenerator,
		part: TrackSection) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/fallen_leaves.gdshader")
	material.set_shader_parameter("leaf_map", preload("res://textures/leaves/oak.png"))
	material.set_shader_parameter("visible_to", FALLEN_VISIBLE)
	var chunks: Array = []
	var count := maxi(1, roundi(part.length() / CHUNK))
	for chunk in count:
		chunks.append([] as Array[Transform3D])
	for i in int(PATCHES * _amount * part.length() / Units.METERS_PER_MILE):
		var trunk := by_road[random.randi() % by_road.size()]
		var away := Vector2.from_angle(random.randf() * TAU) * REACH * sqrt(random.randf())
		var offset := trunk.y + away.y
		# Traffic blows most leaves off the road.
		if absf(offset) < TrackView.ROAD_HALF_WIDTH - 0.4 and random.randf() < 0.6:
			continue
		var sample := view.wrap_sample(trunk.x + away.x / view.sample_length())
		if not view.is_free(sample, offset):
			continue
		var up := view.surface_normal(sample, offset)
		var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, random.randf() * TAU)
		var place := Transform3D(turn, view.surface_at(sample, offset) + Vector3.UP * LIFT)
		fallen.append(place)
		chunks[clampi(int((sample - part.from_sample) * count / (part.to_sample - part.from_sample)), 0, count - 1)].append(place)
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
