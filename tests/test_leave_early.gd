extends SceneTree
## Headless test of leaving a ride, and closing the game, while a section of a long track is
## being built by another processor core. This used to freeze the game.
## godot --headless --path <project> --script res://tests/test_leave_early.gd
## Writes only to a temporary folder, never to real ride history.

const FOLDER := "user://test_leave_early"
const TRACK := "university_loop"
const TIME_LIMIT := 40.0     # s for the whole test, which takes a few seconds

var _failures := 0
var _main: Control
var _watchdog := Thread.new()
var _is_done := false


func _initialize() -> void:
	_watchdog.start(_watch)
	_run.call_deferred()


## Called after all nodes are gone, so the watchdog also covers closing the game.
func _finalize() -> void:
	_is_done = true
	_watchdog.wait_to_finish()


## A frozen game cannot stop itself, so another thread ends it, with an exit code other than 0.
func _watch() -> void:
	var end := Time.get_ticks_msec() + int(TIME_LIMIT * 1000)
	while not _is_done:
		if Time.get_ticks_msec() > end:
			print("FAIL: frozen for %.0f s" % TIME_LIMIT)
			OS.kill(OS.get_process_id())
			return
		OS.delay_msec(50)


func _run() -> void:
	_clean_up()
	_main = load("res://scenes/main.tscn").instantiate()
	_main.debug_mode = true  # power from the keyboard
	_main.storage = RideStorage.new(FOLDER)
	_main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	_main.sensors.path = FOLDER.path_join("sensors.json")
	_main.sensors.manager = MadeUpSensors.new()
	root.add_child(_main)
	await process_frame

	print("Leaving while a section is built")
	for i in 3:
		var ride := await _ride_until_building()
		_check(ride._track_view._loader._building != null, "a section is being built")
		ride.end_ride()
		while _main._screen is not RideSummaryScreen:
			await process_frame
		_check(_main.storage.load_rides(TRACK).size() == i + 1, "left the ride, and it is saved")

	print("Closing the game while a section is built")
	var last := await _ride_until_building()
	_check(last._track_view._loader._building != null, "a section is being built")
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _ride_until_building() -> Node:
	for track in TrackLibrary.load_all(false):
		if track.id == TRACK:
			_main.start_ride(track)
	while _main._screen == null or _main._screen.get("physics") == null:
		await process_frame
	var ride: Node = _main._screen
	ride._power._power = 250.0
	while ride.stats.distance <= 0.0 or ride._track_view._loader._task < 0 \
			or ride._track_view._loader._building == null:
		await process_frame
	return ride


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _clean_up() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
