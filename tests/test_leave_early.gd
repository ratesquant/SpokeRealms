extends SceneTree
## Headless test of leaving a ride, and closing the game, while a section of a long track is
## being built by another processor core, or the whole track, behind the loading screen. This used to
## freeze the game.
## godot --headless --path <project> --script res://tests/test_leave_early.gd [-- <track id>]
## Writes only to a temporary folder, never to real ride history.

const TRACK := "university_loop"  # or the track after --; not one so short that it is built at once
const TIME_LIMIT := 40.0     # s from one check to the next, which take up to 10 s

var _track_id := TRACK
var _folder: String           # one per track, so tracks can be tested at the same time
var _failures := 0
var _main: Control
var _watchdog := Thread.new()
var _is_done := false
var _last_check := Time.get_ticks_msec()


func _initialize() -> void:
	_watchdog.start(_watch)
	_run.call_deferred()


## Called after all nodes are gone, so the watchdog also covers closing the game.
func _finalize() -> void:
	_is_done = true
	_watchdog.wait_to_finish()


## A frozen game cannot stop itself, so another thread ends it, with an exit code other than 0.
func _watch() -> void:
	while not _is_done:
		if Time.get_ticks_msec() - _last_check > TIME_LIMIT * 1000.0:
			print("FAIL: frozen for %.0f s" % TIME_LIMIT)
			OS.crash("frozen")  # OS.kill would end with exit code 0, which means pass
			return
		OS.delay_msec(50)


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_track_id = OS.get_cmdline_user_args()[0]
	_folder = "user://test_leave_early_" + _track_id
	_clean_up()
	_open()
	await process_frame

	print("Leaving while the whole track is built, for the loading screen")
	for i in 2:
		await _load_for(8 + 40 * i)
		_check(_main._builder != null and _main._builder.is_alive(), "the track is being built")
		_main.show_selection()
		while _main._screen is not TrackSelectionScreen:
			await process_frame
		_check(_main._builder == null and _main._cover == null, "another screen, and nothing goes on")
	await _load_for(20)
	_main.queue_free()  # as when the game is closed
	await process_frame
	await process_frame
	_check(not is_instance_valid(_main), "closed while the track was being built")
	_open()
	await process_frame

	print("Leaving while a section is built")
	for i in 3:
		var ride := await _ride_until_building()
		_check(ride._track_view._loader._building != null, "a section is being built")
		ride.end_ride()
		while _main._screen is not RideSummaryScreen:
			await process_frame
		_check(_main.storage.load_rides(_track_id).size() == i + 1, "left the ride, and it is saved")

	print("Closing the game while a section is built")
	var last := await _ride_until_building()
	_check(last._track_view._loader._building != null, "a section is being built")
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _open() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	_main.debug_mode = true  # power from the keyboard
	_main.storage = RideStorage.new(_folder)
	_main.settings = GameSettings.new(_folder.path_join("settings.json"))
	_main.sensors.path = _folder.path_join("sensors.json")
	_main.sensors.manager = MadeUpSensors.new()
	root.add_child(_main)


## Starts a ride and waits only for some frames.
func _load_for(frames: int) -> void:
	_main.start_ride(_track())
	for i in frames:
		await process_frame


func _track() -> TrackData:
	for track in TrackLibrary.load_all(false):
		if track.id == _track_id:
			return track
	return null


func _ride_until_building() -> Node:
	_main.start_ride(_track())
	while _main._screen == null or _main._screen.get("physics") == null:
		await process_frame
	var ride: Node = _main._screen
	ride._power._power = 250.0
	while ride.stats.distance <= 0.0 or ride._track_view._loader._task < 0 \
			or ride._track_view._loader._building == null:
		await process_frame
	return ride


func _check(ok: bool, text: String) -> void:
	_last_check = Time.get_ticks_msec()
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _clean_up() -> void:
	if not DirAccess.dir_exists_absolute(_folder):
		return
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	DirAccess.remove_absolute(_folder)
