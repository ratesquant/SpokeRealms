extends SceneTree
## Headless test of the ghost rider: laps from recorded seconds, the time gap, and a ride against it.
## godot --headless --path <project> --script res://tests/test_ghost.gd
## Writes only to a temporary folder, never to real ride history.

const FOLDER := "user://test_ghost"
const DT := 1.0 / 120.0

var _failures := 0
var _track: TrackData = load("res://tracks/rolling_mile.tres")
var _truth := PackedFloat64Array()  # m, after each tick of the made-up ride


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_clear()
	_clear(FOLDER + "_once")
	var storage := RideStorage.new(FOLDER)
	storage.with_keyboard_rides = true
	print("Laps from a recording")
	var stats := _make_ride(storage, 200.0, 3)
	var ride: Dictionary = storage.load_rides(_track.id)[0]
	var recorded := RideRecorder.read(storage.seconds_path(ride["seconds_file"]))
	_check(recorded["distance_m"].size() == floori(stats.duration), "%d seconds read from the file" % recorded["distance_m"].size())
	var first := GhostLap.best_of([ride], storage, true, _track.length)
	var best := GhostLap.best_of([ride], storage, false, _track.length)
	_check(first != null and is_equal_approx(first.seconds, stats.lap_times[0]), "first lap %.2f s" % first.seconds)
	_check(best != null and absf(best.seconds - RideStats.best_lap(stats.lap_times)) < 1e-6, "best lap %.2f s" % best.seconds)
	_check_lap(first, 0.0, 0)
	var number := stats.lap_times.find(best.seconds)
	if number < 0:
		number = 1 if absf(stats.lap_times[1] - best.seconds) < 1e-6 else 2
	var start := 0.0
	for i in number:
		start += stats.lap_times[i]
	_check_lap(best, start, number)
	_check(first.distance_at(0.0) == 0.0 and absf(first.distance_at(first.seconds) - _track.length) < 0.01, "from the start to the finish line")
	_check(first.distance_at(first.seconds + 1.0) > _track.length + 3.0, "it rides on after the finish")
	_check(absf(best.power_at(60.0) - 200.0) < 2.0 and best.cadence_at(60.0) == 88.0, "power and cadence of the recording")

	print("Which lap")
	_make_ride(storage, 260.0, 2)
	_make_ride(storage, 230.0, 2)
	var rides := storage.load_rides(_track.id)
	var fastest := GhostLap.best_of(rides, storage, false, _track.length)
	_check(absf(fastest.seconds - RideStorage.best_lap(rides)) < 1e-6, "the best of three rides, %.2f s" % fastest.seconds)
	rides[1]["seconds_file"] = "lost.csv"
	var next := GhostLap.best_of(rides, storage, false, _track.length)
	_check(absf(next.seconds - RideStats.best_lap(rides[2]["lap_times_s"])) < 1e-6, "the next best if its recording is lost, %.2f s" % next.seconds)
	rides[1].erase("seconds_file")
	_check(GhostLap.best_of([rides[1]], storage, false, _track.length) == null, "none without a recording")
	_check(GhostLap.best_of(rides, storage, false, _track.length * 1.03) == null, "none if the track has become longer")
	storage.with_keyboard_rides = false
	_check(storage.load_rides(_track.id).is_empty(), "keyboard rides give no ghost outside debug mode")
	storage.with_keyboard_rides = true

	print("After a single lap")
	var once := RideStorage.new(FOLDER + "_once")
	once.with_keyboard_rides = true
	_make_ride(once, 210.0, 1)
	var only := GhostLap.best_of(once.load_rides(_track.id), once, false, _track.length)
	_check(only != null and absf(only.seconds - RideStorage.best_lap(once.load_rides(_track.id))) < 1e-6 and is_finite(only.seconds),
			"a first lap is the best lap, and its ghost is there for lap 2 (%.2f s)" % only.seconds)

	print("A ride against it")
	var settings := GameSettings.new(FOLDER.path_join("settings.json"))
	_check(settings.ghost == GameSettings.GHOST_OFF, "off by default")
	var plain := _open_ride(storage, settings)
	_check(plain._ghost == null and "gap" not in plain._hud._cells, "nothing on the road or on the screen when it is off")
	plain.free()
	settings.ghost = GameSettings.GHOST_WITH_WATTS
	settings.save()
	_check(GameSettings.new(FOLDER.path_join("settings.json")).ghost == GameSettings.GHOST_WITH_WATTS, "the choice is saved")
	var game := _open_ride(storage, settings)
	var ghost: GhostRider = game._ghost
	_check(ghost._model._parts.all(func(part: MeshInstance3D) -> bool:
			return part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "it has no shadow")
	var old_best: GhostLap = game._best_ghost
	var was_first: bool = ghost.lap != null and absf(ghost.lap.seconds - RideStorage.best_standing_lap(storage.load_rides(_track.id))) < 1e-6
	_check(was_first, "lap 1 is against the best first lap")
	# Slower than the ghost, then faster, then another lap against the new best one.
	var worst_jump := 0.0
	var last_gap := 0.0
	var seen_ahead := false
	var ok_gap := true
	var gaps := [0.0, 0.0]
	for lap in 3:
		game._power._power = [180.0, 330.0, 330.0][lap]
		var tick := 0
		while game.stats.lap_times.size() == lap:
			game._physics_process(DT)
			tick += 1
			if tick % 4 == 0 and game.stats.lap_times.size() == lap:
				game._bike.progress_ratio = fmod(game.physics.s, _track.length) / _track.length
				game._camera.follow(game._rider.global_transform)
				game._follow_ghost(game.physics.s, DT * 4.0)
				var gap: float = game.stats.current_lap_time() - ghost.lap.time_at(game.physics.s - lap * _track.length)
				if tick > 240:
					worst_jump = maxf(worst_jump, absf(gap - last_gap))
				last_gap = gap
				seen_ahead = seen_ahead or (lap == 0 and ghost.visible and ghost.strength > 0.9)
		if lap < 2:
			gaps[lap] = last_gap
			ok_gap = ok_gap and absf(last_gap - (game.stats.last_lap() - (old_best.seconds if lap == 1 else _best_first(storage)))) < 0.1
	_check(seen_ahead, "it is seen ahead of a slower rider")
	_check(ok_gap, "at the finish the gap is the difference of the lap times (%+.1f and %+.1f s)" % gaps)
	_check(gaps[0] > 1.0 and gaps[1] < -1.0, "above 0 behind it, below 0 ahead of it")
	var cell: HudCell = game._hud._cells["gap"]
	game._hud.show_gap(-5.04)
	_check(cell._number.text == "5.0" and cell._unit.text == "s behind" and cell._number.get_theme_color("font_color") == HexTheme.YELLOW,
			"faster than the ghost: 5.0 s behind, in yellow")
	game._hud.show_gap(5.04)
	_check(cell._number.text == "5.0" and cell._unit.text == "s ahead" and cell._number.get_theme_color("font_color") == HexTheme.LIGHT_GRAY,
			"slower than the ghost: 5.0 s ahead, in white")
	_check(worst_jump < 0.05, "the gap changes smoothly, at most %.3f s per frame" % worst_jump)
	_check(game._best_ghost != old_best and absf(ghost.lap.seconds - RideStats.best_lap(game.stats.lap_times)) < 1e-6,
			"a new best lap is the ghost of the next one, %.2f s" % ghost.lap.seconds)
	ghost.follow(ghost.lap.seconds + GhostRider.GOES_ON + 0.1, 0.5, Vector3.ZERO, DT)
	_check(not ghost.visible, "gone soon after its finish")
	game._saved = true
	game.free()
	_clear()
	_clear(FOLDER + "_once")
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _best_first(storage: RideStorage) -> float:
	return RideStorage.best_standing_lap(storage.load_rides(_track.id))


## The ghost must be where the bike really was at each tick.
func _check_lap(lap: GhostLap, start: float, number: int) -> void:
	var worst := 0.0
	var worst_time := 0.0
	for i in range(ceili(start / DT) + 1, floori((start + lap.seconds) / DT), 7):
		var time := (i + 1) * DT - start
		if time >= lap.seconds:
			break
		var real := _truth[i] - number * _track.length
		worst = maxf(worst, absf(lap.distance_at(time) - real))
		if real > 0.5:
			worst_time = maxf(worst_time, absf(lap.time_at(real) - time))
	_check(worst < 0.1 and worst_time < 0.05, "lap %d: within %.3f m and %.3f s of the real ride" % [number + 1, worst, worst_time])


func _make_ride(storage: RideStorage, watts: float, laps: int) -> RideStats:
	var recorder := storage.new_recorder(_track.id)
	var stats := RideStats.new(_track.length)
	var physics := BikePhysics.new(_track)
	if _truth.is_empty() or laps == 3:
		_truth.clear()
	while stats.lap_times.size() < laps or fmod(stats.duration, 1.0) < 0.5:
		var before := physics.s
		physics.step(watts, 0.0, DT)
		stats.add_tick(before, physics.s, watts, DT)
		if laps == 3:
			_truth.append(physics.s)
		recorder.add_tick(watts, DT, func() -> Dictionary: return {"distance_m": stats.distance, "speed_mps": physics.v,
				"heart_rate_bpm": NAN, "cadence_rpm": 88.0, "grade_percent": 0.0, "fps": 60.0})
	recorder.finish()
	var ride := stats.to_dictionary()
	ride["power_source"] = PowerCurve.KEYBOARD
	ride["seconds_file"] = recorder.path.get_file()
	storage.add_ride(_track.id, ride)
	return stats


func _open_ride(storage: RideStorage, settings: GameSettings) -> Node:
	var ride: Node = load("res://scenes/ride.tscn").instantiate()
	ride.track = _track
	ride.storage = storage
	ride.settings = settings
	ride.keyboard_power = true
	root.add_child(ride)
	ride.set_physics_process(false)
	ride.set_process(false)
	return ride


func _clear(folder := FOLDER) -> void:
	if DirAccess.dir_exists_absolute(folder):
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1
