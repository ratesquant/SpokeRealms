extends SceneTree
## Makes the picture of a ride for the README, with made-up sensors after 20 made-up minutes.
## Opens a window of 1920x1080. Real rides, settings and sensors are not touched.
## godot --path <project> --script res://tools/make_screenshot.gd -- <file.jpg> <track id> <share of the lap>
## Those in the README: docs/screenshot.jpg flat_mile 0.893 and docs/screenshot_sea.jpg starfish 0.9

const FOLDER := "user://make_screenshot"
const TICK := 1.0 / 120.0
const RIDDEN := 1210.0  # s, so the graphs of 10 minutes are full

var _sensors := MadeUpSensors.new()
var _time := 0.0
var _heart := 95.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var options := OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.storage = RideStorage.new(FOLDER)
	main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	main.sensors.path = FOLDER.path_join("sensors.json")
	main.sensors.manager = _sensors
	main.log_folder = FOLDER
	root.add_child(main)
	await create_timer(0.5).timeout
	main.sensors.scan()
	await create_timer(0.5).timeout
	main.sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP)
	main.sensors.pair(BleSensors.POWER, MadeUpSensors.METER)
	main.start_ride(load("res://tracks/%s.tres" % options[1]))
	while main._screen.get("physics") == null or main._screen.is_covered:
		await process_frame

	var ride: Node = main._screen
	ride._saved = true  # nothing to save
	ride.set_physics_process(false)
	var goal: float = float(options[2]) * ride.track.length
	while _time < RIDDEN or not _is_just_before(goal, ride):
		_ride_a_tick(ride)
	ride._previous_s = ride.physics.s
	_sensors.watts = _power()
	_sensors.bpm = _heart
	ride.set_physics_process(true)
	while fposmod(goal - ride.physics.s, ride.track.length) < 100.0:  # a few seconds for real
		await process_frame
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	picture.save_jpg(options[0], 0.9)
	main.free()
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
	quit()


func _is_just_before(goal: float, ride: Node) -> bool:
	var left := fposmod(goal - ride.physics.s, ride.track.length)
	return left > 40.0 and left < 45.0


func _ride_a_tick(ride: Node) -> void:
	var before: float = ride.physics.s
	ride.physics.step(_power(), 0.0, TICK)
	_heart += (92.0 + _power() * 0.262 + minf(_time / 150.0, 7.0) - _heart) * TICK / 28.0
	ride.stats.add_tick(before, ride.physics.s, _power(), TICK, roundi(_heart))
	ride.power_history.add_tick(_power(), TICK)
	ride.heart_history.add_tick(_heart, TICK)
	_time += TICK


## About 200 W, with a harder minute every four minutes.
func _power() -> float:
	var steady := 195.0 + 18.0 * sin(_time / 47.0) + 9.0 * sin(_time / 11.3) + 6.0 * sin(_time / 3.1)
	var in_block := fmod(_time, 240.0)
	var harder := smoothstep(60.0, 66.0, in_block) * (1.0 - smoothstep(118.0, 126.0, in_block))
	return (steady + 95.0 * harder) * smoothstep(0.0, 20.0, _time)
