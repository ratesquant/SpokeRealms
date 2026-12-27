extends SceneTree
## Headless physics test. Exit code 0 = pass, 1 = fail.
## godot --headless --path <project> --script res://tests/test_physics.gd

const TrackDataScript := preload("res://scripts/sine_track.gd")
const BikePhysicsScript := preload("res://scripts/bike_physics.gd")

const DT := 1.0 / 120.0
const TOLERANCE := 0.1       # s
const EXPECTED_LAPS: Array[float] = [200.83, 197.08, 197.08]
const MAX_TICKS := 120 * 1200

var _failures := 0


func _initialize() -> void:
	_test_lap_times()
	_test_never_rolls_backwards()
	_test_brake_stops_bike()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_lap_times() -> void:
	print("Lap times at 200 W from rest")
	var track := TrackDataScript.new()
	var bike := BikePhysicsScript.new(track)
	var laps: Array[float] = []
	var lap_start := 0.0
	for tick in MAX_TICKS:
		var s_before := bike.s
		bike.step(200.0, 0.0, DT)
		var line := track.length * (laps.size() + 1)
		if bike.s >= line:
			var crossed := (tick + (line - s_before) / (bike.s - s_before)) * DT
			laps.append(crossed - lap_start)
			lap_start = crossed
			if laps.size() == EXPECTED_LAPS.size():
				break
	_check(laps.size() == EXPECTED_LAPS.size(), "completed %d laps" % laps.size())
	for i in laps.size():
		_check(absf(laps[i] - EXPECTED_LAPS[i]) <= TOLERANCE,
				"lap %d: %.4f s (expected %.2f)" % [i + 1, laps[i], EXPECTED_LAPS[i]])


func _test_never_rolls_backwards() -> void:
	print("No power on the 5% climb")
	var bike := BikePhysicsScript.new(TrackDataScript.new())
	bike.v = 5.0
	var ok := true
	for tick in 120 * 60:
		var s_before := bike.s
		bike.step(0.0, 0.0, DT)
		ok = ok and bike.v >= 0.0 and bike.s >= s_before
	_check(ok, "speed and distance never go backwards")
	_check(bike.v == 0.0, "bike coasts to a stop at %.2f m" % bike.s)


func _test_brake_stops_bike() -> void:
	print("200 N brake on the steepest descent")
	var track := TrackDataScript.new()
	var bike := BikePhysicsScript.new(track)
	bike.s = 0.5 * track.length
	bike.v = 10.0
	for tick in 120 * 30:
		bike.step(0.0, 200.0, DT)
	_check(bike.v == 0.0, "bike stops and holds, %.2f m travelled" % (bike.s - 0.5 * track.length))
