class_name TrackView
extends Path3D
## Builds the visible track from a TrackData: the rail curve, road and ground.
## Long tracks are built in sections while riding, unless `everywhere` is true.
## Purely visual; physics only ever uses distance along the rail.

signal birds_flew(at: Vector3)

const ROAD_HALF_WIDTH := 3.0 # m, asphalt
const ROAD_EDGE := 0.6       # m beyond the asphalt, where gravel fades into grass
const GROUND_DROP := Terrain.DROP
const DASH_EVERY := 6.3      # m, about
const POST_EVERY := 50.0     # m, about
const CHUNK := 100.0         # m of road drawn as one piece

const BRIDGE_SPACE := 20.0   # m along the road without trees or houses, from the bridge
const SAIL_SPEED := 0.55     # rad/s, of windmills
const POST_COLOR := Color("e6e6e1")
## Drawn after all other solid objects, so pixels hidden behind those cost nothing.
const DRAW_LAST := 10

var samples := 0             # points along the lap
var road: RoadLine
var terrain: Terrain
var fog: RoadFog
var balloons: Balloons
var rainbow: Rainbow
var fireworks: Fireworks
var sea: Sea                 # null on land
var message_at := -1.0       # sample where a chalk message can be, -1 without a free place

var progress: BuildProgress  # null except while the loading screen shows it

var _bridge_sample := -1     # -1 without a bridge
var _track: TrackData
var _leaves: FallingLeaves
var _fireflies: Fireflies    # null if the track has none
var _leaf_amount := 0.0
var _road_material: ShaderMaterial
var _ground_material: ShaderMaterial
var _water_material: ShaderMaterial  # null on land
var _loader: SectionLoader
var _junctions: Array[MeshInstance3D] = []  # in the order of road.junctions


func build(track: TrackData, fog_color := Daylight.DAY_FOG, everywhere := false) -> void:
	_track = track
	road = RoadLine.new(track)
	samples = road.samples
	_build_curve()
	done("line")
	_make_road_material(track)
	# Other processor cores work on the junctions meanwhile. They make no meshes, so waiting is safe.
	var spacing := _dash_spacing(track)
	var junctions := WorkerThreadPool.add_group_task(func(i: int) -> void:
		road.junctions[i].prepare(spacing), road.junctions.size()) if not road.junctions.is_empty() else -1
	_add_ground(track)
	done("land")
	_add_bridge()
	_add_gate(0)
	if not track.is_loop and _rail_point(0).distance_to(_rail_point(samples)) > 5.0:
		_add_gate(samples)
	if track.has_falling_leaves():
		_leaves = FallingLeaves.new()
		_leaves.build()
		_leaf_amount = track.falling_leaves
		add_child(_leaves)
	if track.fireflies > 0.0 or track.zones.any(func(zone: TrackZone) -> bool: return zone.fireflies > 0.0):
		_fireflies = Fireflies.new()
		_fireflies.build()
		add_child(_fireflies)
	message_at = ChalkMessage.find_place(track, self)
	_loader = SectionLoader.new(track, self, everywhere)
	if junctions >= 0:
		WorkerThreadPool.wait_for_group_task_completion(junctions)
		_add_junctions(track)
	done("junctions")
	fog = RoadFog.new()
	add_child(fog)
	fog.build(track, self, fog_color)
	fireworks = Fireworks.new()  # before the balloons, which leave its sky free
	add_child(fireworks)
	fireworks.build(track, self)
	balloons = Balloons.new()
	add_child(balloons)
	balloons.build(track, self)
	rainbow = Rainbow.new()
	add_child(rainbow)
	rainbow.build(track, self)
	if sea != null:
		sea.sky = [balloons, rainbow]
		sea.boats = Boats.new()
		sea.add_child(sea.boats)
		sea.boats.build(track)
		if track.volcano_height > 0.0:
			var volcano := Volcano.new()
			add_child(volcano)
			volcano.build(track, terrain.height(Vector2.RIGHT * track.volcano_radius))
			sea.sky.append(volcano)
	done("sky")


## Tells the loading screen that a part is there.
## amount: 1 for the whole part, or less for a piece of it.
func done(part: String, amount := 1.0) -> void:
	if progress != null:
		progress.done(part, amount)


## Moves everything that reacts to the rider. share: part of the lap, 0 to 1.
func animate(share: float, rider: Vector3, delta: float) -> void:
	var here := _loader.section_at(share * samples)
	var zone := _track.zone_at(share)
	if _fireflies != null:
		var ahead := road.forward(roundi(share * samples) % samples)
		var flat := Vector2(ahead.x, ahead.z)
		_fireflies.follow(maxf(_track.fireflies, zone.fireflies if zone != null else 0.0),
				flat * ahead.y / flat.length_squared(), delta)
	if _leaves != null:
		var under_trees := here.leaves.under_trees(share * samples) \
				if here != null and here.leaves != null else 0.0
		_leaves.follow(zone.falling_leaves if zone != null and zone.falling_leaves >= 0.0 else _leaf_amount, under_trees, delta)
	for section in sections():
		if section == here or section.count == 1:
			section.lamps.follow(rider)
		for sails in section.scenery.sails:
			sails.rotate_object_local(Vector3.BACK, SAIL_SPEED * delta)
		for at in section.birds.follow(rider, delta):
			birds_flew.emit(at)
	_loader.follow(rider, delta)
	for i in _junctions.size():
		var junction := road.junctions[i]
		_junctions[i].visible = sections().any(func(section: TrackSection) -> bool:
				return junction.is_on(section.from_sample, section.to_sample))


## The parts of the track that exist now.
func sections() -> Array[TrackSection]:
	return _loader.loaded.values()


func _exit_tree() -> void:
	if _loader != null:
		_loader.finish()


func _add_ground(track: TrackData) -> void:
	if track.bridge_at >= 0.0:
		_bridge_sample = roundi(track.bridge_at * samples) % samples
	if track.is_sea:
		_ground_material = SeaLook.sandy(SeaLook.GROUND)
		_ground_material.set_shader_parameter("grass_map", preload("res://textures/grass/color.jpg"))
		_water_material = SeaLook.water()
		_water_material.render_priority = DRAW_LAST - 1  # it hides the ground
		sea = Sea.new()
		add_child(sea)
	else:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = preload("res://shaders/ground.gdshader")
	_ground_material.render_priority = DRAW_LAST
	RoadSurface.set_grass(_ground_material, track.autumn)
	terrain = Terrain.new()
	add_child(terrain)
	terrain.build(track, road, _bridge_sample, _ground_material, track.length > TrackSection.ONE_UP_TO, _water_material)


## The road and the ground right beside it.
func build_road(section: TrackSection) -> void:
	var from := road.first() if section.number == 0 else section.from_sample
	var to := road.last() if section.number == section.count - 1 else section.to_sample
	var edge := ROAD_HALF_WIDTH + ROAD_EDGE
	_add_strip(section, from, to, [-edge, 0.0, edge],
			func(i: int, _offset: float) -> float: return road.height_at(i), _road_material, road.is_joined)
	for side: float in [-1.0, 1.0]:
		var rows: Array[float] = []
		for offset in Terrain.VERGE:
			rows.append(side * offset)
		rows.sort()
		_add_strip(section, from, to, rows, _verge_height, _ground_material)
	_add_posts(section)
	if sea != null:
		Sea.add_surface(section, self, _water_material)
		SeaTube.build(section, self)


## All of them are made at the start, but shown only together with the road around them.
func _add_junctions(track: TrackData) -> void:
	var one_road := _make_material(track, RoadSurface.JUNCTION)
	var both := _make_material(track, RoadSurface.JUNCTION_MIX)
	for junction in road.junctions:
		_junctions.append(_add_mesh(self, junction.mesh(one_road, both, _ground_material), null))
		_junctions[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The strip of ground that joins the asphalt.
func _verge_height(i: int, offset: float) -> float:
	var y := road.height_at(i)
	if road.is_narrow(i):
		var at := road.plan_at(i, offset)
		var away := road.visible_distance(at)
		if away < ROAD_HALF_WIDTH + ROAD_EDGE - 0.1:
			return terrain.height(at) - 0.3  # under another part of the road
		y = terrain.height(at) + GROUND_DROP
	return y - GROUND_DROP - (Terrain.VERGE_END if absf(offset) >= Terrain.VERGE[-1] else 0.0)


func _add_bridge() -> void:
	if _bridge_sample < 0:
		return
	var bridge := Bridge.new()
	bridge.build()
	bridge.transform = Transform3D(facing(_bridge_sample), _rail_point(_bridge_sample))
	add_child(bridge)


## Metres along the road from the bridge, INF if there is none.
func distance_to_bridge(sample: float) -> float:
	if _bridge_sample < 0:
		return INF
	var apart := absf(sample - _bridge_sample)
	if road.is_loop:
		apart = minf(apart, samples - apart)
	return apart * road.spacing


## On the ground, `right` m to the right of the middle of the bridge and `before` m before it.
func at_bridge(right: float, before: float) -> Vector3:
	return on_ground(Transform3D(facing(_bridge_sample), _rail_point(_bridge_sample)) * Vector3(right, 0, before))


func is_under_bridge(sample: float) -> bool:
	return distance_to_bridge(sample) < Bridge.HALF_DEPTH + 0.5


func is_in_tube(sample: float) -> bool:
	return sea != null and SeaTube.is_needed(road.height_at(sample))


## Point on the ground beside a sample. Negative offsets are to the rider's left.
func ground_at(sample: float, offset: float) -> Vector3:
	var at := road.plan_at(sample, offset)
	var y := road.height_at(sample) - GROUND_DROP
	if absf(offset) > Terrain.LEVEL_BESIDE or road.is_narrow(sample):
		y = terrain.drawn_height(at)
	return Vector3(at.x, y, at.y)


## The same place, at the height of the ground.
func on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, terrain.drawn_height(Vector2(at.x, at.z)), at.z)


## Metres to the centre line of the nearest road.
func road_distance(at: Vector3) -> float:
	return road.distance(Vector2(at.x, at.z))


## False if a place `offset` m beside a sample is nearer to another part of the road,
## for example inside a tight bend. False on a repeated road, whose sides are already full.
func is_free(sample: float, offset: float) -> bool:
	if road.is_repeated(sample):
		return false
	# A little nearer to another part is fine, but not on its edge.
	var least := maxf(absf(offset) - 0.4, minf(absf(offset) - 0.05, ROAD_HALF_WIDTH + ROAD_EDGE + 0.25))
	return not road.is_narrow(sample) or road.visible_distance(road.plan_at(sample, offset)) > least


## Like ground_at, but on top of the road where there is road.
func surface_at(sample: float, offset: float) -> Vector3:
	var at := ground_at(sample, offset)
	if absf(offset) <= ROAD_HALF_WIDTH + ROAD_EDGE:
		at.y += GROUND_DROP
	return at


func surface_normal(sample: float, offset: float) -> Vector3:
	var along := surface_at(sample + 0.2, offset) - surface_at(sample, offset)
	var across := surface_at(sample, offset + 0.3) - surface_at(sample, offset)
	return across.cross(along).normalized()


## Upright, with -Z in the riding direction and +X to the rider's right.
func facing(sample: float) -> Basis:
	return Basis(Vector3.UP, road.yaw_at(sample))


## Metres between two samples.
func sample_length() -> float:
	return road.spacing


## Brings a sample beyond the start or the end back to the track.
func wrap_sample(sample: float) -> float:
	return road.wrap_sample(sample)


## Sample (x) and offset (y) of a place in the world.
func along_road(at: Vector3) -> Vector2:
	var place := road.nearest(Vector2(at.x, at.z))
	return Vector2(clampf(place.x, 0.0, samples - 0.001), place.y)


## Draws one mesh in many places. visible_to: m from the middle of the group, 0 = always.
static func add_group(parent: Node3D, mesh: Mesh, places: Array[Transform3D], visible_to: float,
		shadows: bool) -> MultiMeshInstance3D:
	if places.is_empty():
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = places.size()
	for i in places.size():
		multimesh.set_instance_transform(i, places[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.visibility_range_end = visible_to
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


func _rail_point(i: int) -> Vector3:
	var at := road.plan_at(i, 0.0)
	return Vector3(at.x, road.height_at(i), at.y)


func _build_curve() -> void:
	var rail := Curve3D.new()
	for i in samples + 1:
		var handle := road.forward(i) * road.spacing / 3.0
		rail.add_point(_rail_point(i), -handle, handle)
	curve = rail


## Strip along the road, in pieces, with one row of points per offset. The UVs are in
## metres, for the road texture. Nothing is drawn where `is_hidden` is true.
func _add_strip(section: TrackSection, from: int, to: int, offsets: Array[float], height_at: Callable,
		material: Material, is_hidden := func(_i: float) -> bool: return false) -> void:
	var step := maxi(8, roundi(CHUNK / road.spacing))
	var rows := offsets.size()
	for start in range(from, to, step):
		var end := mini(start + step, to)
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var tangents := PackedFloat32Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for i in range(start, end + 1):
			var right := road.right(i)
			var normal := Vector3(right.x, 0, right.y).cross(road.forward(i))
			for offset in offsets:
				var at := road.plan_at(i, offset)
				points.append(Vector3(at.x, height_at.call(i, offset), at.y))
				normals.append(normal)
				tangents.append_array([right.x, 0.0, right.y, 1.0])
				uvs.append(Vector2(offset, i * road.spacing))
		for i in end - start:
			if (road.is_repeated(start + i) and road.is_repeated(start + i + 1)) or is_hidden.call(start + i):
				continue
			for k in rows - 1:
				var a := i * rows + k
				var b := a + rows
				indices.append_array([a, b, b + 1, a, b + 1, a + 1])
		if indices.is_empty():
			continue
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_add_mesh(section, mesh, material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	parent.add_child(instance)
	return instance


## The lines are part of the road material.
func _make_road_material(track: TrackData) -> void:
	_road_material = _make_material(track, SeaLook.ROAD if track.is_sea else RoadSurface.SHADER)
	if track.is_sea:
		SeaLook.set_sand(_road_material)


## A whole number of dashes per lap.
func _dash_spacing(track: TrackData) -> float:
	return track.length / roundf(track.length / DASH_EVERY)


func _make_material(track: TrackData, shader: Shader) -> ShaderMaterial:
	var material := RoadSurface.create(track.road_texture, track.length,
			_dash_spacing(track), ROAD_HALF_WIDTH, track.autumn, shader)
	material.render_priority = DRAW_LAST
	return material


func _add_posts(section: TrackSection) -> void:
	var poses: Array[Transform3D] = []
	var step := roundi(POST_EVERY / road.spacing)
	for i in range(step, samples - step / 2, step):  # the gate is at 0
		if i < section.from_sample or i >= section.to_sample:
			continue
		for side: float in [-1.0, 1.0]:
			var offset := side * (ROAD_HALF_WIDTH + 0.9)
			if is_free(i, offset) and not is_in_tube(i):
				# Truly vertical, not square to the road: this helps show the grade.
				poses.append(Transform3D(facing(i), surface_at(i, offset)))
	var post := LowPoly.new() \
			.add_box(Vector3(0.11, 1.5, 0.07), Vector3(0, 0.25, 0), POST_COLOR) \
			.add_box(Vector3(0.115, 0.2, 0.075), Vector3(0, 0.78, 0), HexTheme.DARK_GRAY) \
			.add_box(Vector3(0.05, 0.13, 0.085), Vector3(0, 0.78, 0), HexTheme.ORANGE) \
			.commit()
	add_group(section, post, poses, 0.0, true)


## The start or finish line, visible from far away.
func _add_gate(sample: int) -> void:
	var marker := StartMarker.new()
	marker.position = _rail_point(sample)
	add_child(marker)
