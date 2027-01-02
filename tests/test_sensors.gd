extends SceneTree
## Headless test of Bluetooth sensors with made-up ones: values, pairing, reconnecting.
## godot --headless --path <project> --script res://tests/test_sensors.gd

const FILE := "user://test_sensors.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _run() -> void:
	_test_values()
	await _test_connection()
	await _test_remembered()
	await _test_several_straps()
	DirAccess.remove_absolute(FILE)
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _test_values() -> void:
	print("Bytes")
	var hex := func(text: String) -> PackedByteArray: return text.replace(" ", "").hex_decode()
	_check(SensorData.read_power(hex.call("0000 FA00"))["power_w"] == 250.0, "250 W, nothing else")
	_check(SensorData.read_power(hex.call("0000 F6FF"))["power_w"] == -10.0, "-10 W")
	# Balance, torque, wheel (6 bytes) and crank: 0x01 + 0x04 + 0x10 + 0x20.
	var full := SensorData.read_power(hex.call("3500 2C01 64 1027 01000000 0004 0500 0008"))
	_check(full["power_w"] == 300.0 and full["crank_turns"] == 5 and full["crank_time_s"] == 2.0,
			"300 W with every extra value")
	_check(SensorData.read_power(hex.call("0000 FA")).is_empty()
			and SensorData.read_power(hex.call("2000 FA00 05")).is_empty()
			and SensorData.read_power(PackedByteArray()).is_empty(), "damaged power values are refused")
	_check(SensorData.read_heart_rate(hex.call("00 48"))["heart_rate_bpm"] == 72, "72 bpm")
	_check(SensorData.read_heart_rate(hex.call("01 2C01"))["heart_rate_bpm"] == 300, "two-byte heart rate")
	var worn := SensorData.read_heart_rate(hex.call("16 91 0004"))
	_check(worn["heart_rate_bpm"] == 145 and worn["has_contact"], "145 bpm with time between beats, worn")
	_check(not SensorData.read_heart_rate(hex.call("04 00"))["has_contact"], "strap not worn")
	_check(SensorData.read_heart_rate(hex.call("01 2C")).is_empty(), "damaged heart rate is refused")
	_check(is_equal_approx(SensorData.cadence_rpm({"crank_turns": 65535, "crank_time_s": 63.5},
			{"crank_turns": 1, "crank_time_s": 0.8333333}), 90.0), "90 rpm when both counters start again")
	_check(is_nan(SensorData.cadence_rpm(full, full)), "no cadence without a new turn")


func _test_connection() -> void:
	print("Connection")
	var made_up := MadeUpSensors.new()
	var sensors := BleSensors.new()
	sensors.manager = made_up
	sensors.path = FILE
	DirAccess.remove_absolute(FILE)
	root.add_child(sensors)
	await _wait(0.3)
	_check(not made_up.is_inside_tree(), "Bluetooth is not used before something is paired")
	sensors.scan()
	await _wait(0.3)
	_check(sensors.sensors.size() == 3, "finds the meter and the straps, not the television")
	_check(not sensors.is_connected_to_sensor() and made_up.connects == 0, "connects to nothing by itself")
	sensors.pair(BleSensors.POWER, MadeUpSensors.METER)
	sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP)
	await _wait(6.0)
	_check(sensors.get_power() == 200.0 and sensors.get_heart_rate() == 130, "200 W and 130 bpm at the same time")
	_check(absf(sensors.get_cadence() - 90.0) < 2.0, "cadence %.1f rpm" % sensors.get_cadence())
	made_up.rpm = 0.0
	made_up.watts = 0.0
	await _wait(3.5)
	_check(sensors.get_cadence() == 0.0 and sensors.get_power() == 0.0 and sensors.is_connected_to_sensor(),
			"no pedalling: 0 W and 0 rpm, still connected")
	made_up.watts = 150.0
	made_up.rpm = 80.0
	await _wait(3.0)
	_check(sensors.get_power() == 150.0 and absf(sensors.get_cadence() - 80.0) < 2.0,
			"pedalling again, %.1f rpm" % sensors.get_cadence())

	made_up.drop()
	await _wait(0.2)
	_check(sensors.get_power() == 0.0 and not sensors.is_connected_to_sensor(), "power is 0 at once when the connection is lost")
	await _wait(4.0)
	_check(sensors.sensors[MadeUpSensors.METER].tries >= 2, "keeps trying")
	made_up.is_reachable = true
	await _wait(6.5)
	_check(sensors.get_power() == 150.0 and sensors.get_heart_rate() == 130, "both come back by themselves")

	made_up.is_silent = true
	await _wait(3.5)
	_check(sensors.get_power() == 0.0, "power is 0 when no values come")
	var before := made_up.connects
	await _wait(14.0)
	_check(made_up.connects >= before + 2, "connects again after a long silence")
	made_up.is_silent = false
	await _wait(1.5)
	sensors.unpair(BleSensors.POWER)
	await _wait(2.0)
	_check(not sensors.is_connected_to_sensor() and sensors.get_heart_rate() == 130, "one can be disconnected, the other stays")
	sensors.free()


func _test_remembered() -> void:
	print("Remembered")
	var made_up := MadeUpSensors.new()
	made_up.is_visible = false
	var sensors := BleSensors.new()
	sensors.manager = made_up
	sensors.path = FILE
	root.add_child(sensors)
	await _wait(1.0)
	_check(sensors.paired.keys() == [BleSensors.HEART] and sensors.paired_sensor(BleSensors.HEART) == null,
			"the strap is remembered, the unpaired meter is not")
	_check(sensors.paired[BleSensors.HEART]["name"] == "Heart rate strap", "its name is known before it is found")
	made_up.is_visible = true  # the strap is put on after the start
	await _wait(12.0)
	_check(sensors.get_heart_rate() == 130, "connected by itself once it is there")
	_check(sensors.found(BleSensors.HEART).size() == 2, "the other strap can be chosen")
	sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP_2)
	await _wait(1.5)
	_check(sensors.get_heart_rate() == 131 and not made_up.devices[MadeUpSensors.STRAP].is_subscribed,
			"changed to the other strap, the first is let go")
	sensors.free()
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	file.store_string("{ damaged")
	file.close()
	var fresh := BleSensors.new()
	fresh.manager = MadeUpSensors.new()
	fresh.path = FILE
	print("  (a warning about a .bad file is expected here)")
	root.add_child(fresh)
	_check(fresh.paired.is_empty(), "a damaged file does no harm")
	fresh.manager.free()
	fresh.free()
	DirAccess.remove_absolute(FILE + ".bad")


## The user has two straps and wears one or the other.
func _test_several_straps() -> void:
	print("Several straps")
	var made_up := MadeUpSensors.new()
	made_up.absent = [MadeUpSensors.STRAP]
	# A file from before several straps were remembered.
	JsonFile.write(FILE, {"heart_rate": {"address": MadeUpSensors.STRAP, "name": "Old strap"}})
	var sensors := _with_file(made_up)
	await _wait(5.0)
	_check(sensors.straps.size() == 1 and sensors.get_heart_rate() == 0 and made_up.connects == 0,
			"old file is read; a strap that is not paired is left alone, also if the paired one is not there")
	sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP_2)
	await _wait(1.0)
	_check(sensors.straps.size() == 2 and sensors.get_heart_rate() == 131, "the second strap is paired, the first is kept")
	sensors.free()

	made_up = MadeUpSensors.new()
	sensors = _with_file(made_up)
	await _wait(5.0)
	_check(sensors.straps.size() == 2 and sensors.get_heart_rate() == 131 and made_up.connects == 1,
			"both are there: the one used last, and only that one")
	sensors.free()

	made_up = MadeUpSensors.new()
	made_up.absent = [MadeUpSensors.STRAP_2]
	sensors = _with_file(made_up)
	await _wait(5.0)
	_check(sensors.get_heart_rate() == 130, "only the other one is there: used by itself")
	_check(JsonFile.read(FILE)["heart_rate"]["address"] == MadeUpSensors.STRAP, "and it is now the one used last")
	made_up.drop()
	await _wait(0.5)
	made_up.is_reachable = true
	await _wait(2.5)
	_check(sensors.get_heart_rate() == 130 and sensors.paired_sensor(BleSensors.HEART).tries == 0,
			"a short loss does not change the strap")
	made_up.absent.clear()
	made_up.switch_off(MadeUpSensors.STRAP)
	await _wait(20.0)
	_check(sensors.get_heart_rate() == 131, "straps are changed while the game runs")
	made_up.absent.clear()
	made_up.switch_off(MadeUpSensors.STRAP_2)
	await _wait(8.0)
	_check(sensors.get_heart_rate() == 130, "and back")

	sensors.unpair(BleSensors.HEART, MadeUpSensors.STRAP_2)
	await _wait(1.5)
	_check(sensors.straps.size() == 1 and sensors.get_heart_rate() == 130, "the strap not in use is unpaired alone")
	made_up.absent.clear()
	sensors.pair(BleSensors.HEART, MadeUpSensors.STRAP_2)
	sensors.unpair(BleSensors.HEART)
	await _wait(1.5)
	_check(sensors.straps.size() == 1 and sensors.get_heart_rate() == 130, "the one in use is unpaired: the other takes over")
	sensors.unpair(BleSensors.HEART)
	await _wait(0.5)
	_check(sensors.paired.is_empty() and sensors.get_heart_rate() == 0 and JsonFile.read(FILE).is_empty(),
			"none is left")
	sensors.free()


func _with_file(made_up: MadeUpSensors) -> BleSensors:
	var sensors := BleSensors.new()
	sensors.manager = made_up
	sensors.path = FILE
	root.add_child(sensors)
	return sensors


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
