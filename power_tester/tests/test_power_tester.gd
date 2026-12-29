extends SceneTree
## Headless test with made-up power meters. Exit code 0 means pass.
## Run: Godot --headless --path . --script res://tests/test_power_tester.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _run() -> void:
	_test_data()
	_test_recorder()
	await _test_program()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_data() -> void:
	# Fitness machine data by hand: 25.00 km/h, 86.5 rpm, 1000 m, resistance 30, 187 W.
	var bike := MeterData.read(MeterData.MACHINE_VALUE, "7400c409ad00e803001e00bb00".hex_decode())
	_check(bike == {"cadence_rpm": 86.5, "power_w": 187.0}, "fitness machine: %s" % bike)
	# With average speed, average cadence, average power and heart rate as well.
	var full := MeterData.read(MeterData.MACHINE_VALUE, "fe02c409c409ad00aa00e803001e00bb00b40078".hex_decode())
	_check(full == {"cadence_rpm": 86.5, "power_w": 187.0}, "fitness machine with averages: %s" % full)
	_check(MeterData.read(MeterData.MACHINE_VALUE, "7400c409ad".hex_decode()).is_empty(), "damaged data is left out")
	var pedals := MeterData.read(MeterData.POWER_VALUE, "2100c80064050000040".left(18).hex_decode())
	_check(pedals == {"power_w": 200.0, "crank_turns": 5, "crank_time_s": 1.0}, "pedals: %s" % pedals)
	var crank := MeterData.read(MeterData.CADENCE_VALUE, "03010000000200050000 04".replace(" ", "").hex_decode())
	_check(crank == {"crank_turns": 5, "crank_time_s": 1.0}, "cadence sensor: %s" % crank)


func _test_recorder() -> void:
	var a := PowerMeters.Meter.new()
	var b := PowerMeters.Meter.new()
	a.address = "a"
	a.name = "Bike, \"new\""
	b.address = "b"
	b.name = a.name
	a.power_age = 0.0
	a.cadence_age = 0.0
	a.cadence = 90.0
	var recorder := Recorder.new(OS.get_user_data_dir().path_join("test"))
	for i in 40:  # 4 s: 100 W for half of each second, then 200 W
		a.power = 100.0 if i % 10 < 5 else 200.0
		b.power = 300.0
		b.power_age = 0.0 if i >= 20 else INF
		recorder.add([a, b], 0.1)
	_check(recorder.rows.size() == 4 and is_equal_approx(recorder.rows[0]["a"].x, 150.0), "one line per second, averaged")
	_check(is_equal_approx(recorder.average("b").x, 300.0) and is_nan(recorder.average("b").y), "averages")
	recorder.add([a, b], 2.5)
	_check(recorder.rows.size() == 6, "no second is lost when the program stands still")
	recorder.save()
	var lines := FileAccess.get_file_as_string(recorder.path).strip_edges().split("\n")
	_check(lines[0] == "time_s,clock,\"Bike, 'new' power_w\",\"Bike, 'new' cadence_rpm\","
			+ "\"Bike, 'new' (2) power_w\",\"Bike, 'new' (2) cadence_rpm\"", lines[0])
	_check(lines.size() == 7 and lines[1].begins_with("1,2") and lines[1].ends_with(",150.0,90.0,,"), lines[1])
	DirAccess.remove_absolute(recorder.path)


func _test_program() -> void:
	var main: Control = load("res://main.tscn").instantiate()
	var fake := MadeUpMeters.new()
	fake.wobble = 0.0
	main.meters.manager = fake
	main.folder = OS.get_user_data_dir().path_join("test")
	root.add_child(main)
	_check(main._record.disabled or main.meters.meters.is_empty(), "no recording without power")
	await create_timer(3.0).timeout
	var found: Dictionary = main.meters.meters
	_check(found.size() == 3 and found.values()[2].state == PowerMeters.State.USELESS,
			"finds both meters, leaves out the television and a bike without power")
	var pedals: PowerMeters.Meter = found[MadeUpMeters.PEDALS]
	var bike: PowerMeters.Meter = found[MadeUpMeters.BIKE]
	_check(pedals.get_power() == 200.0 and absf(pedals.get_cadence() - 90.0) < 2.0,
			"pedals %.0f W, %.1f rpm" % [pedals.get_power(), pedals.get_cadence()])
	_check(bike.get_power() == 220.0 and bike.get_cadence() == 90.0,
			"bike %.0f W, %.1f rpm" % [bike.get_power(), bike.get_cadence()])
	main._record.pressed.emit()
	var path: String = main.recorder.path
	await create_timer(3.3).timeout
	_check(main._averages[MadeUpMeters.BIKE].x == 220.0, "averages on the screen")
	fake.drop(MadeUpMeters.PEDALS)
	await create_timer(1.5).timeout
	_check(is_nan(pedals.get_power()) and bike.get_power() == 220.0, "a lost meter shows no value, the other goes on")
	fake.out_of_range.clear()
	await create_timer(4.5).timeout
	_check(pedals.get_power() == 200.0, "connects again by itself")
	main._record.pressed.emit()
	var lines := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	_check(lines.size() in [10, 11] and lines[2].ends_with(",200.0,90.0,220.0,90.0"),
			"%d lines, for example %s" % [lines.size(), lines[2]])
	_check(Array(lines).any(func(line: String) -> bool: return line.contains(",,,220.0")), "the lost seconds are empty")
	DirAccess.remove_absolute(path)

	# Exit saves a recording that is still running. The program quits, so only its save is tested.
	main._record.pressed.emit()
	path = main.recorder.path
	await create_timer(1.3).timeout
	main._stop()
	_check(FileAccess.file_exists(path), "stopping saves")
	DirAccess.remove_absolute(path)
	main.recorder = Recorder.new(main.folder)
	main.recorder.path = "Z:/no/such/folder/x.csv"
	main._exit()  # must not quit
	_check(main._message.text.begins_with("Could not save"), "a failed save is shown: " + main._message.text)
	main.queue_free()
	await process_frame
