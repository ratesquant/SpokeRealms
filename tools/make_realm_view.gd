extends SceneTree
## Makes the picture behind the track cards of a realm: Meadowvale with its trees, flowers and
## buildings, arranged by hand on a road that exists only here.
## Everything is placed by its distance in front of the camera (m) and its place across the
## picture, from -1 (left edge) to 1 (right edge).
## godot --path <project> --script res://tools/make_realm_view.gd -- images/realms/meadowvale.jpg

const FOLDER := "user://make_realm_view"
const SIZE := Vector2i(3840, 1560)  # the space below the tabs of a 16:9 screen
const FIELD_OF_VIEW := 30.0
const CAMERA_AT := 60.0             # m after the start of the road
const CAMERA_HEIGHT := 6.6
const LOOK_DOWN := 2.9              # degrees
const RIDER_AHEAD := 80.0           # m
const TUFTS_VISIBLE := 260.0        # m; 60 in the game

const MAGNOLIAS := [[27, -0.88, 1.15, "natural"], [40, -0.66, 1.1, "white"], [56, -0.86, 1.1, "light_pink"], [60, -0.46, 1.0, "natural"]]
const CRAPE_MYRTLES := [[28, 0.9, 1.1, "red"], [38, 0.66, 1.1, "purple"], [52, 0.8, 1.05, "white"], [62, 0.64, 1.0, "pink"]]
const GINKGOS := [[84, 0.60], [100, 0.52], [104, 0.72], [118, 0.56], [92, -0.62], [110, -0.52], [128, -0.62], [140, 0.42]]
const HOLLIES := [[44, 0.2, 0.95], [78, -0.36, 1.1]]
const OLD_TREES := [[76, 0.95, 1.1], [82, -0.98, 1.15], [135, -0.38, 1.1]]
const FIRS := 26
## Kind, distance, place, degrees turned
const HOUSES := [["rose_cottage", 74, 0.27, 205], ["church", 128, -0.13, 155], ["windmill", 175, 0.36, 200],
		["red_barn", 120, -0.82, 150], ["manor", 165, -0.42, 170], ["yellow_house", 150, 0.72, 200]]
## Kind, distance, place, number, spread in m
const SHRUBS := [["white", 30, -0.56, 6, 3], ["pink", 36, -0.42, 6, 3], ["purple", 44, -0.3, 5, 3], ["pink", 32, 0.62, 6, 3],
		["white", 42, 0.44, 6, 3], ["golden", 60, 0.7, 5, 4], ["green", 50, -0.95, 5, 3]]
## Breed, distance, place, degrees turned
const ANIMALS := [["holstein", 118, 0.17, 70], ["holstein", 124, 0.22, 200], ["simmental", 112, 0.24, 120], ["simmental", 128, 0.14, 250],
		["white", 50, -0.2, 80], ["white", 54, -0.13, 200], ["white", 47, -0.1, 130], ["white", 57, -0.24, 10], ["white", 60, -0.17, 100]]
## Distance, place, height above the camera, number in Balloons.PALETTES
const BALLOONS := [[300, -0.72, 30, 0], [330, 0.18, 38, 2], [300, 0.86, 35, 3], [420, -0.2, 46, 6], [480, 0.5, 42, 7]]
## Flowers along the road: from, to (share of its length), kinds, number, reach in m, planted in rows
const FLOWERS := [[0.0, 0.124, ["daisy", "buttercup", "poppy"], 3800, 20.0, false], [0.124, 0.199, ["lavender"], 5200, 24.0, true],
		[0.199, 0.269, ["cosmos", "poppy", "daisy"], 1800, 14.0, false], [0.269, 0.339, ["sunflower"], 2400, 24.0, true],
		[0.339, 0.48, ["buttercup"], 1500, 14.0, false]]

var _view: TrackView
var _camera := Camera3D.new()
var _stage := Node3D.new()
var _random := RandomNumberGenerator.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_random.seed = 11
	DirAccess.make_dir_recursive_absolute(FOLDER)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	var picture := SubViewport.new()
	picture.size = SIZE
	picture.msaa_3d = Viewport.MSAA_4X
	picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(picture)
	Detail.reach = 100.0  # only the most detailed trees are placed here
	var ride: Node = load("res://scenes/ride.tscn").instantiate()
	ride.track = _make_track()
	ride.storage = RideStorage.new(FOLDER)
	ride.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	picture.add_child(ride)
	ride._saved = true  # nothing to save
	ride.set_physics_process(false)
	ride._hud.visible = false
	ride._finish.visible = false
	ride.physics.s = CAMERA_AT + RIDER_AHEAD
	ride._previous_s = ride.physics.s
	var sun: DirectionalLight3D = ride.get_node("Sun")
	sun.directional_shadow_max_distance = 170.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	_view = ride._track_view
	_view.add_child(_stage)

	picture.add_child(_camera)
	_camera.fov = FIELD_OF_VIEW
	_camera.far = 4000.0
	_camera.position = _view.on_ground(Vector3(_road_x(CAMERA_AT) - 1.5, 0, -CAMERA_AT)) + Vector3(0, CAMERA_HEIGHT, 0)
	_camera.rotation_degrees.x = -LOOK_DOWN
	_plant()
	_build()
	_show_everything_far_away()
	for i in 40:
		await process_frame
	_camera.make_current()
	await create_timer(1.5).timeout
	var image := picture.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var error := image.save_jpg(OS.get_cmdline_user_args()[0], 0.93)
	quit(0 if error == OK else 1)


## East of the start, at a distance to the north.
func _road_x(north: float) -> float:
	return 24.0 * sin((north - 46.0) / 62.0) * smoothstep(46.0, 146.0, north) + 3.0


func _make_track() -> RouteTrack:
	var track := RouteTrack.new()
	track.id = "realm_view"
	track.is_loop = false
	var plan := PackedVector2Array([Vector2(_road_x(0.0), 0.0)])
	var north := 0.0
	while plan.size() <= 450:
		north += 0.05
		var at := Vector2(_road_x(north), -north)
		if at.distance_to(plan[-1]) >= 2.0:
			plan.append(at)
	track.plan_points = plan
	track.length = 2.0 * (plan.size() - 1)
	var heights := PackedFloat64Array()
	for at in plan:
		heights.append(15.0 * smoothstep(116.0, 356.0, -at.y) + 6.0 * smoothstep(356.0, 626.0, -at.y))
	track.height_points = heights
	track.hill_height = 20.0
	track.cloud_amount = 0.32
	track.balloon_spacing = 0.0  # placed by hand
	track.chalk_spacing = 0.0
	track.roadside_tree = "broad"
	track.roadside_tree_spacing = 17.0
	track.realistic_pines = true
	track.tree_count = 150
	track.pine_share = 0.45
	track.rock_count = 6
	track.house_count = 0
	track.roadside_house_count = 0
	track.flower_count = 500
	for part: Array in FLOWERS:
		var zone := TrackZone.new()
		zone.from = part[0]
		zone.to = part[1]
		zone.trees = 0.0
		zone.flowers = PackedStringArray(part[2])
		zone.flower_count = part[3]
		zone.flower_reach = part[4]
		zone.flower_rows = part[5]
		zone.grass = 1.6
		track.zones.append(zone)
	return track


func _spot(ahead: float, across: float) -> Vector3:
	var half := ahead * tan(deg_to_rad(FIELD_OF_VIEW / 2.0)) * Vector2(SIZE).aspect()
	return _view.on_ground(Vector3(_camera.position.x + across * half, 0.0, -(CAMERA_AT + ahead)))


func _put(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.transform = at
	_stage.add_child(instance)
	return instance


func _tree(kind: String, ahead: float, across: float, size: float, color := "") -> void:
	var at := _spot(ahead, across)
	if _view.road_distance(at) < 5.0:
		push_error("%s at %.0f m stands on the road" % [kind, ahead])
	var shape: int = _random.randi() % int(Trees.SPECIES[kind]["shapes"])
	var tree := _put(Trees.tree_mesh(kind, shape, "near"), _turned(at, size))
	if color != "":
		tree.set_instance_shader_parameter("blossom", Trees.BLOSSOMS[color])


func _turned(at: Vector3, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), at)


func _plant() -> void:
	for tree: Array in MAGNOLIAS:
		_tree("magnolia", tree[0], tree[1], tree[2], tree[3])
	for tree: Array in CRAPE_MYRTLES:
		_tree("crape_myrtle", tree[0], tree[1], tree[2], tree[3])
	for tree: Array in GINKGOS:
		_tree("ginkgo", tree[0], tree[1], _random.randf_range(1.0, 1.2))
	for tree: Array in HOLLIES:
		_tree("holly", tree[0], tree[1], tree[2])
	for tree: Array in OLD_TREES:
		_tree("broad", tree[0], tree[1], tree[2])
	for i in FIRS:
		_tree("fir", _random.randf_range(170, 300), _random.randf_range(-1, 1), _random.randf_range(0.9, 1.4))
	for group: Array in SHRUBS:
		var mesh := Shrubs._mesh(TrackZone.SHRUBS.find(group[0]))
		for i: int in group[3]:
			var spread: float = group[4]
			var aside := Vector3(_random.randf_range(-spread, spread), 0, 0.6 * _random.randf_range(-spread, spread))
			var at := _view.on_ground(_spot(group[1], group[2]) + aside)
			if _view.road_distance(at) >= 4.6:
				_put(mesh, _turned(at, _random.randf_range(0.8, 1.25)))


func _build() -> void:
	for house: Array in HOUSES:
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(house[3])), _spot(house[1], house[2]) + Vector3(0, 0.1, 0))
		_put(HouseMesh.create(HouseMesh.KINDS.find(house[0])), at)
		if house[0] == "windmill":
			_put(HouseMesh.model("windmill_sails", "windmill"), at.translated_local(HouseMesh.SAILS_AT).rotated_local(Vector3.BACK, 0.45))
	for animal: Array in ANIMALS:
		var pose := "grazing" if _random.randf() < 0.6 else "standing"
		_put(Countryside._animal_mesh(animal[0], pose), Transform3D(Basis(Vector3.UP, deg_to_rad(animal[3])), _spot(animal[1], animal[2])))

	var balloons := Balloons.new()
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.use_custom_data = true
	group.mesh = Balloons._balloon_mesh()
	group.instance_count = BALLOONS.size()
	for i in BALLOONS.size():
		var at := _spot(BALLOONS[i][0], BALLOONS[i][1])
		at.y = _camera.position.y + BALLOONS[i][2]
		var colors: Array = Balloons.PALETTES[BALLOONS[i][3]]
		group.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		group.set_instance_color(i, Color(colors[0], (i % Balloons.PATTERNS) / float(Balloons.PATTERNS)))
		group.set_instance_custom_data(i, Color(colors[1], 0.0))
	balloons.multimesh = group
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/balloons.gdshader")
	balloons.material_override = material
	balloons.extra_cull_margin = 500.0
	_stage.add_child(balloons)


## In the game small things disappear at a distance, to save time.
func _show_everything_far_away() -> void:
	for group: MultiMeshInstance3D in _view.find_children("*", "MultiMeshInstance3D", true, false):
		group.visibility_range_end = 0.0
		if group.multimesh == null or group.multimesh.mesh == null:
			continue
		var material := group.multimesh.mesh.surface_get_material(0) as ShaderMaterial
		if material != null and material.shader.resource_path.ends_with("tufts.gdshader"):
			material.set_shader_parameter("visible_to", TUFTS_VISIBLE)
