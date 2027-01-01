extends SceneTree
## Headless test of the file with a line per second and of the power curve.
## godot --headless --path <project> --script res://tests/test_power_curve.gd
## Writes only to a temporary folder, never to real ride history.

const FOLDER := "user://test_power_curve"
const DT := 1.0 / 120.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clean_up()
	_test_curve()
	_test_best()
	_test_ftp()
	_test_recorder()
	await _test_ride()
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_curve() -> void:
	print("Curve")
	var powers := PackedFloat64Array()
	for i in 100:
		powers.append(500.0 if i >= 40 and i < 45 else 100.0)  # a sprint of 5 s
	var curve := PowerCurve.from_powers(powers)
	_near(curve[1], 500.0, "1 s")
	_near(curve[5], 500.0, "5 s")
	_near(curve[10], 300.0, "10 s, half of it sprinting")
	_near(curve[60], (5 * 500.0 + 55 * 100.0) / 60.0, "1 min")
	_check(90 in curve and 120 not in curve, "nothing longer than the ride")
	_check(PowerCurve.from_powers(PackedFloat64Array()).is_empty(), "no curve without a full second")
	var long := PackedFloat64Array()
	long.resize(4 * 3600)
	long.fill(200.0)
	var start := Time.get_ticks_msec()
	_near(PowerCurve.from_powers(long)[14400], 200.0, "4 h")
	print("  4 h ride calculated in %d ms" % (Time.get_ticks_msec() - start))
	_check(PowerCurve.length_text(5) == "5 s" and PowerCurve.length_text(90) == "1.5 min"
			and PowerCurve.length_text(1200) == "20 min" and PowerCurve.length_text(5400) == "1.5 h", "names of lengths")
	for top: float in [50.0, 130.0, 324.0, 1080.0, 2000.0]:
		_check(top / PowerCurveGraph.grid_step(top) <= 5.0 and top / PowerCurveGraph.grid_step(top) >= 2.0,
				"grid up to %.0f W" % top)


func _test_best() -> void:
	print("Best of rides")
	var rides: Array[Dictionary] = [
		{"power_source": "power_meter", "power_curve_w": {"1": 300.0, "5": 250.0}},
		{"power_source": "power_meter", "power_curve_w": {"1": 280.0, "5": 260.0, "60": 200.0}},
		{"power_source": "keyboard", "power_curve_w": {"1": 1000.0}},
		{"average_power_w": 144.0},  # from before there were power curves
		{"power_source": "power_meter", "power_curve_w": "damaged"}]
	var best := PowerCurve.best_of(rides, PowerCurve.METER)
	_check(best == ({1: 300.0, 5: 260.0, 60: 200.0} as Dictionary[int, float]), "best of each length, only from the meter")
	_check(PowerCurve.best_of(rides, PowerCurve.KEYBOARD)[1] == 1000.0, "keyboard rides have their own")


func _test_ftp() -> void:
	print("FTP estimate")
	var powers := PackedFloat64Array()
	for i in 3000:  # 20 minutes at 250 W inside an easier ride, with a sprint outside of them
		powers.append(250.0 if i >= 900 and i < 2100 else 900.0 if i < 5 else 150.0)
	var curve := PowerCurve.from_powers(powers)
	_near(PowerCurve.ftp(curve), 237.5, "95% of the best 20 minutes")
	_near(PowerCurve.ftp(PowerCurve.from_saved({"power_curve_w": PowerCurve.to_saved(curve)})), 237.5, "same from a saved ride")
	powers.resize(1199)
	_near(PowerCurve.ftp(PowerCurve.from_powers(powers)), 0.0, "none for less than 20 minutes")


func _test_recorder() -> void:
	print("File")
	var recorder := RideStorage.new(FOLDER).new_recorder("t")
	var values := {"distance_m": 12.345, "speed_mps": 7.5, "heart_rate_bpm": NAN, "cadence_rpm": 90.0,
			"grade_percent": -1.254, "fps": 60.0, "has_power": true}
	for tick in 120 * 3 + 60:
		if tick == 240:
			values["has_power"] = false
		recorder.add_tick(200.0 if tick < 60 else 100.0, DT, func() -> Dictionary: return values)
	recorder.finish()
	var lines := FileAccess.get_file_as_string(recorder.path).strip_edges().split("\n")
	_check(lines[0] == "time_s,distance_m,speed_mps,power_w,heart_rate_bpm,cadence_rpm,grade_percent,fps", "headings")
	_check(lines.size() == 4, "a line for each of 3 s, not for the rest")
	_check(lines[1] in ["1,12.35,7.5,150.0,,90,-1.25,60", "1,12.34,7.5,150.0,,90,-1.25,60"],
			"average power, unknown heart rate is empty: " + lines[1])
	_check(lines[3].split(",")[3] == "", "power without a signal is empty")
	for tick in 120:
		recorder.add_tick(100.0, DT, func() -> Dictionary: return values)
	_check(FileAccess.get_file_as_string(recorder.path).strip_edges().split("\n") == lines, "nothing changes after the end")
	_check(recorder.powers.size() == 3, "also not the power curve")
	_check(RideStorage.new(FOLDER).new_recorder("t").path != recorder.path, "never writes over a file")


func _test_ride() -> void:
	print("Ride")
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.debug_mode = true  # power from the keyboard
	main.storage = RideStorage.new(FOLDER)
	main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	main.sensors.path = FOLDER.path_join("sensors.json")
	root.add_child(main)
	await create_timer(0.2).timeout
	for power: float in [200.0, 300.0]:
		main.start_ride(load("res://tracks/flat_mile.tres"))
		while main._screen.get("physics") == null or main._cover != null:
			await process_frame
		main._screen._power._power = power
		await create_timer(6.5).timeout
		main._screen.end_ride()
		await create_timer(0.3).timeout
	_check(main._screen is RideSummaryScreen and main._screen.is_new_best(5), "second ride has a new best for 5 s")
	_check(not main._screen.is_new_best(60), "but not for 1 min")
	var rides: Array[Dictionary] = main.storage.load_rides("flat_mile")
	_check(rides.size() == 2 and rides[1]["power_source"] == "keyboard", "both are saved")
	_near(rides[1]["power_curve_w"]["5"], 300.0, "saved curve, 5 s")
	var path := FOLDER.path_join(rides[1]["seconds_file"])
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	_check(lines.size() >= 6, "%d lines in its file" % lines.size())
	print("  " + lines[-1])
	main.free()
	await create_timer(0.2).timeout


func _near(value: float, expected: float, text: String) -> void:
	_check(absf(value - expected) < 1e-6, "%s: %.2f W" % [text, value])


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
