extends SceneTree
## Headless test of lap timing, averages, saved files, settings and units.
## godot --headless --path <project> --script res://tests/test_ride_stats.gd
## Writes only to a temporary folder, never to real ride history.

const DT := 1.0 / 120.0
const FOLDER := "user://test_ride_stats"

var _failures := 0


func _initialize() -> void:
	_clean_up()
	_test_laps()
	_test_clock_and_averages()
	_test_storage()
	_test_settings()
	_test_units()
	_test_power_history()
	_clean_up()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _near(value: float, expected: float, tolerance: float, text: String) -> void:
	_check(absf(value - expected) <= tolerance, "%s: %.4f (expected %.4f)" % [text, value, expected])


func _clean_up() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)


## 200 W from rest until the given number of laps is complete.
func _ride_laps(laps: int) -> RideStats:
	var track: TrackData = load("res://tracks/rolling_mile.tres")
	var bike := BikePhysics.new(track)
	var stats := RideStats.new(track.length)
	for tick in 120 * 300 * laps:
		var before := bike.s
		bike.step(200.0, 0.0, DT)
		stats.add_tick(before, bike.s, 200.0, DT)
		if stats.lap_times.size() == laps:
			break
	return stats


func _test_laps() -> void:
	print("Lap timing at 200 W from rest")
	var stats := _ride_laps(3)
	_check(stats.lap_times.size() == 3, "3 laps recorded")
	for i in stats.lap_times.size():
		_near(stats.lap_times[i], [194.55, 190.62, 190.62][i], 0.1, "lap %d (s)" % (i + 1))
	_near(stats.duration - stats.current_lap_time(),
			stats.lap_times[0] + stats.lap_times[1] + stats.lap_times[2], 1e-6, "laps add up (s)")
	_near(stats.average_speed(), stats.distance / stats.duration, 1e-9, "average speed (m/s)")

	# 10 m lap at a steady 3 m/s with 1 s ticks: lines are crossed inside ticks.
	var steady := RideStats.new(10.0)
	for i in 8:
		steady.add_tick(i * 3.0, (i + 1) * 3.0, 100.0, 1.0)
	_check(steady.lap_times.size() == 2, "2 short laps recorded")
	_near(steady.lap_times[0], 10.0 / 3.0, 1e-9, "interpolated lap 1 (s)")
	_near(steady.lap_times[1], 10.0 / 3.0, 1e-9, "interpolated lap 2 (s)")

	_check(RideStats.best_lap([9.0, 5.0, 8.0]) == 5.0 and RideStats.best_lap([5.0, 9.0, 8.0]) == 5.0, "best lap is the fastest one, also if it is lap 1")
	_check(RideStats.best_standing_lap([5.0, 9.0]) == 5.0, "lap 1 has its own best")
	_check(RideStats.best_lap([5.0]) == 5.0 and RideStats.best_lap([]) == INF, "one lap is enough for a best lap")


func _test_clock_and_averages() -> void:
	print("Clock and averages")
	var stats := RideStats.new(1000.0)
	for i in 10:
		stats.add_tick(0.0, 0.0, 0.0, 1.0)
	stats.add_tick(0.0, 0.0, 0.005, 1.0)
	_check(stats.duration == 0.0, "clock waits for non-zero power")
	for i in 10:
		stats.add_tick(i * 4.0, (i + 1) * 4.0, 200.0, 1.0)
	for i in 30:
		stats.add_tick(40.0, 40.0, 0.0, 1.0)
	_near(stats.duration, 40.0, 1e-9, "clock keeps running at 0 W (s)")
	_near(stats.average_power(false), 50.0, 1e-9, "average power with zeros (W)")
	_near(stats.average_power(true), 200.0, 1e-9, "average power without zeros (W)")
	_near(stats.average_speed(), 1.0, 1e-9, "average speed (m/s)")
	_check("average_heart_rate_bpm" not in stats.to_dictionary(), "no heart rate without a strap")
	stats.add_tick(40.0, 40.0, 0.0, 3.0, 120)
	stats.add_tick(40.0, 40.0, 0.0, 1.0, 160)
	stats.add_tick(40.0, 40.0, 0.0, 5.0)
	_near(stats.average_heart_rate(), 130.0, 1e-9, "average heart rate, without the time it was unknown (bpm)")
	_check(stats.to_dictionary()["max_heart_rate_bpm"] == 160, "highest heart rate is saved")


func _test_storage() -> void:
	print("Ride history")
	var storage := RideStorage.new(FOLDER)
	storage.with_keyboard_rides = true
	_check(storage.load_rides("t").is_empty(), "no history at first")
	var first := _ride_laps(2)
	var second := RideStats.new(10.0)
	second.add_tick(0.0, 5.0, 100.0, 1.0)
	_check(storage.add_ride("t", first.to_dictionary()) == OK, "first ride saved")
	_check(storage.add_ride("t", second.to_dictionary()) == OK, "second ride saved")
	var rides := storage.load_rides("t")
	_check(rides.size() == 2, "both rides load")
	_check(storage.load_rides("other").is_empty(), "tracks are separate")
	_check(rides[0]["lap_times_s"] == first.lap_times, "lap times are exact after loading")
	_near(rides[0]["distance_m"], first.distance, 1e-6, "distance (m)")
	_check((rides[1]["lap_times_s"] as Array).is_empty(), "unfinished lap is not a lap time")
	_check(RideStorage.best_lap(rides) == first.lap_times[1], "best lap from history")
	_check(RideStorage.best_standing_lap(rides) == first.lap_times[0], "best first lap from history")

	# Only power from a power meter counts, but nothing is ever lost from the file.
	var strict := RideStorage.new(FOLDER)
	_check(strict.load_rides("t").is_empty() and strict.load_all_rides().is_empty(), "keyboard rides do not count")
	var third := _ride_laps(2).to_dictionary()
	third["power_source"] = PowerCurve.METER
	strict.add_ride("t", third)
	_check(strict.load_rides("t").size() == 1, "a ride with a power meter counts")
	_check(storage.load_rides("t").size() == 3, "keyboard rides stay in the file")
	_check(strict.load_all_rides()[0]["track_id"] == "t", "rides of all tracks know their track")

	print("  (a warning about a .bad file is expected here)")
	var path := FOLDER.path_join("broken.json")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	_check(storage.load_rides("broken").is_empty(), "damaged file gives empty history")
	_check(FileAccess.file_exists(path + ".bad"), "damaged file is kept")


func _test_settings() -> void:
	print("Settings")
	var path := FOLDER.path_join("settings.json")
	var settings := GameSettings.new(path)
	_check(not settings.metric and not settings.exclude_zero_power, "defaults: miles, with zeros")
	settings.metric = true
	settings.exclude_zero_power = true
	_check(settings.power_history_s == 600.0, "power history is 10 minutes by default")
	settings.power_history_s = 300.0
	_check(settings.power_chart, "power is shown with a chart by default")
	settings.power_chart = false
	_check(settings.effects_volume == GameSound.NORMAL, "sound effects are on by default")
	settings.effects_volume = 0
	settings.music_volume = 3
	settings.save()
	settings = GameSettings.new(path)
	_check(settings.metric and settings.exclude_zero_power and not settings.power_chart and settings.power_history_s == 300.0
			and settings.effects_volume == 0 and settings.music_volume == 3,
			"options are remembered")
	var tips := LoadingTips.read()
	var longest := 0
	for tip in tips:
		longest = maxi(longest, tip.length())
	_check(tips.size() >= 5 and longest <= 70, "%d tips, the longest has %d characters" % [tips.size(), longest])
	settings.next_tip = tips.size() - 1
	var shown := [LoadingTips.next(settings), LoadingTips.next(GameSettings.new(path)), LoadingTips.next(GameSettings.new(path))]
	_check(shown == [tips[-1], tips[0], tips[1]], "tips take turns, also after a restart")
	_check(LoadingTips.next(settings, "res://no_such_file.txt") == "", "no tip without the file")


func _test_units() -> void:
	print("Display units")
	_near(Units.speed(10.0, false), 22.3694, 1e-4, "10 m/s in mph")
	_near(Units.speed(10.0, true), 36.0, 1e-9, "10 m/s in km/h")
	_near(Units.distance(1609.344, false), 1.0, 1e-9, "one mile")
	_near(Units.distance(1609.344, true), 1.609344, 1e-9, "one mile in km")
	_check(Units.lap_time(200.831) == "3:20.83", "lap time format")
	_check(Units.lap_time(59.999) == "1:00.00", "rounding carries into minutes")
	_check(Units.lap_time(INF) == "--", "missing time")
	_check(Units.lap_time(4148.2) == "1:09:08" and Units.lap_time(3599.999) == "1:00:00", "an hour or more")
	var rides: Array[Dictionary] = [{"lap_times_s": [200.0, 190.0]}, {"lap_times_s": [185.0]}, {}]
	_check(RideStorage.best_lap(rides) == 185.0, "best lap counts a first lap too")


func _test_power_history() -> void:
	print("Power history")
	var history := ValueHistory.new(600.0)
	_check(history.averages().is_empty(), "empty at first")
	for tick in 120 * 25:
		history.add_tick(200.0 if tick < 120 * 15 else 100.0, DT)
	var slots := history.averages()
	_check(slots.size() == 3, "25 s fills 3 slots of 10 s")
	_near(slots[0], 200.0, 1e-6, "first slot (W)")
	_near(slots[1], 150.0, 1e-6, "slot with a change is averaged (W)")
	_near(slots[2], 100.0, 1e-6, "current slot (W)")
	for tick in 120 * 700:
		history.add_tick(300.0, DT)
	slots = history.averages()
	_check(slots.size() <= ValueHistory.SLOTS and slots.size() >= ValueHistory.SLOTS - 1,
			"keeps only the last 10 minutes")
	_near(slots[0], 300.0, 1e-6, "older power is gone (W)")
