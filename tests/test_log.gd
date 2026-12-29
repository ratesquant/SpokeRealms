extends SceneTree
## Headless test of the log file: details, screens, a ride, sensors, errors, a freeze.
## godot --headless --path <project> --script res://tests/test_log.gd
## Writes only to a temporary folder, never to the real log files.

const FOLDER := "user://test_log"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean_up()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for i in 14:
		FileAccess.open(FOLDER.path_join("game_2020-01-%02d_00-00-00.log" % (i + 1)), FileAccess.WRITE).store_line("old")
	FileAccess.open(FOLDER.path_join("other.log"), FileAccess.WRITE).store_line("not ours")

	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.debug_mode = true  # power from the keyboard
	main.storage = RideStorage.new(FOLDER)
	main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	main.sensors.path = FOLDER.path_join("sensors.json")
	var made_up := MadeUpSensors.new()
	main.sensors.manager = made_up
	main.log_folder = FOLDER
	root.add_child(main)
	await create_timer(0.2).timeout
	main.sensors.scan()
	await create_timer(0.3).timeout
	main.sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP_2)
	main.sensors.pair(BleSensors.POWER, MadeUpSensors.METER)
	for track in TrackLibrary.load_all(false):
		if track.id == "flat_mile":
			main.start_ride(track)
	while main._screen.get("physics") == null:
		await process_frame
	push_warning("made-up warning")
	await create_timer(LogMonitor.REPORT_EVERY + 1.0).timeout
	OS.delay_msec(LogMonitor.FROZEN_AFTER + 1000)  # a freeze that ends
	await create_timer(0.5).timeout
	made_up.drop()
	await create_timer(0.5).timeout
	main._screen.end_ride()
	await create_timer(0.3).timeout
	main.free()

	var files := Array(DirAccess.get_files_at(FOLDER)).filter(func(file: String) -> bool:
		return file.begins_with("game_"))
	files.sort()
	_check(files.size() == GameLog.KEEP, "keeps the newest %d files" % GameLog.KEEP)
	_check(FileAccess.file_exists(FOLDER.path_join("other.log")), "leaves other files alone")
	var text := FileAccess.get_file_as_string(FOLDER.path_join(files[-1]))
	for part: String in ["computer: ", "graphics: ", "window ", "screen: ride on flat_mile ready after", "screen: ride is smooth after",
			"found Made-up power meter, signal -60 dBm, power", "paired Made-up strap 2 as heart_rate",
			"Made-up power meter: subscribe succeeded", "first value", "WARNING: made-up warning",
			"speed: ", "power from the power meter", "200 W used", "200 W, 90 rpm", "131 bpm", "NOT RESPONDING", "responding again after",
			"disconnect received", "lost, next try in", "ride: saved: ", "closed normally"]:
		_check(part in text, "has \"%s\"" % part)
	_check("Television" not in text, "leaves out other Bluetooth devices")
	_check(not GameLog.is_on(), "stops with the game")
	if _failures > 0:
		print(text)
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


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
