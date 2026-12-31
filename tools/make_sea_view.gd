extends SceneTree
## Makes the picture behind the track cards of Reefhaven: the rider in the tube, seen from the reef of
## the track Starfish, with more animals than on the ride.
## godot --path <project> --script res://tools/make_sea_view.gd -- images/realms/reefhaven.jpg

const FOLDER := "user://make_sea_view"
const SIZE := Vector2i(3840, 1560)  # as in make_realm_view.gd; the lower 45% is behind the cards
const FIELD_OF_VIEW := 36.0
const RIDER_AT := 555.5             # m
const CAMERA_AT := 541.0
const CAMERA_ASIDE := 15.5          # m to the right of the road
const CAMERA_HEIGHT := 2.3          # m above the road
const LOOK_AT := Vector3(3.6, -1.6, 575.0)  # aside, above the road, m of the lap
const DETAILS_WITHIN := 90.0        # m; 24 in the game

## Kind, m of the lap, aside, above the road, length of the way around, how many, spread, size
const ANIMALS := [["turtle", 556, 10.5, 3.3, 3, 1, 0, 1.25], ["blue_tang", 566, 11.0, 2.6, 4, 24, 3.4, 1.5],
		["butterflyfish", 558, 16.0, 1.9, 4, 20, 3.0, 1.7], ["sardine", 600, 14, 5.0, 11, 230, 7.0, 1.5],
		["manta", 612, -6, 7.4, 10, 1, 0, 1.0], ["reef_shark", 590, 21, 3.6, 7, 2, 3, 1.1]]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	var picture := SubViewport.new()
	picture.size = SIZE
	picture.msaa_3d = Viewport.MSAA_4X
	picture.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(picture)
	var track: TrackData = load("res://tracks/starfish.tres").duplicate()
	var animals: Array[SeaAnimal] = []
	for row: Array in ANIMALS:
		var animal := SeaAnimal.new()
		animal.kind = row[0]
		animal.at = row[1] / track.length
		animal.offset = row[2]
		animal.above = row[3]
		animal.radius = Vector2(0.6, 1.4) * row[4]
		animal.count = row[5]
		animal.spread = row[6]
		animal.size = row[7]
		animal.ring = row[5] > 3
		animals.append(animal)
	track.sea_animals = animals
	track.chalk_spacing = 0.0
	var ride: Node = load("res://scenes/ride.tscn").instantiate()
	ride.track = track
	ride.storage = RideStorage.new(FOLDER)
	ride.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	picture.add_child(ride)
	ride._saved = true  # nothing to save
	ride.set_physics_process(false)
	ride._hud.visible = false
	ride.physics.s = RIDER_AT
	ride._previous_s = RIDER_AT
	await create_timer(4.0).timeout  # the sections ahead
	ride.set_process(false)
	for life: SeaLife in ride.find_children("*", "SeaLife", true, false):
		for group in life.get_children():
			if group is MultiMeshInstance3D and group.visibility_range_end > 0.0:
				if group.visibility_range_end == SeaLife.DETAILS_WITHIN:
					group.visibility_range_end = DETAILS_WITHIN
				elif group.visibility_range_begin > 0.0:
					group.visibility_range_begin = DETAILS_WITHIN
	var view: TrackView = ride._track_view
	var camera := Camera3D.new()
	picture.add_child(camera)
	camera.fov = FIELD_OF_VIEW
	camera.far = 4000.0
	camera.position = _place(view, CAMERA_AT, CAMERA_ASIDE, CAMERA_HEIGHT)
	camera.look_at(_place(view, LOOK_AT.z, LOOK_AT.x, LOOK_AT.y))
	camera.make_current()
	var sun: DirectionalLight3D = ride.get_node("Sun")
	sun.directional_shadow_max_distance = 80.0
	view.sea.follow(camera.position)
	ride._daylight.set_sea(camera.position.y)
	await create_timer(1.5).timeout
	var image := picture.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var error := image.save_jpg(OS.get_cmdline_user_args()[0], 0.93)
	quit(0 if error == OK else 1)


func _place(view: TrackView, s: float, aside: float, above: float) -> Vector3:
	var sample := s / view.sample_length()
	var at := view.road.plan_at(sample, aside)
	return Vector3(at.x, view.road.height_at(sample) + above, at.y)
