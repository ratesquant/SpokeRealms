extends SceneTree
## Level of detail: what the tuner chooses on made-up computers, what the speed meter counts, and that
## the versions of every tree, palm, plant and coral leave no distance without one.
## Godot --headless --path <project> --script res://tests/test_detail.gd

const FOLDER := "user://test_detail"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_levels()
	_test_tuner()
	_test_meter()
	_test_settings()
	_test_versions()
	_test_game()
	Detail.level = 0
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_levels() -> void:
	print("Levels")
	var reaches: Array[float] = []
	for level in Detail.HIGHEST + 1:
		Detail.level = level
		reaches.append(Detail.reach)
	var is_rising := true
	for i in Detail.HIGHEST:
		is_rising = is_rising and reaches[i + 1] > reaches[i] and reaches[i + 1] < 1.5 * reaches[i]
	_check(is_rising and reaches[0] == 1.0 and is_equal_approx(reaches[-1], Detail.MOST_REACH), "reach rises in even steps: %s" % str(reaches))
	Detail.level = -3
	_check(Detail.level == 0, "never below level 0")
	Detail.level = 99
	_check(Detail.level == Detail.HIGHEST, "never above the highest level")
	Detail.level = 0


## Rides on a computer that is smooth up to a level. Returns the level of each ride.
func _ride(tuner: DetailTuner, best: int, count: int) -> Array[int]:
	var levels: Array[int] = []
	for i in count:
		levels.append(tuner.level)
		tuner.learn(DetailTuner.SMOOTH if tuner.level <= best else DetailTuner.SLOW)
	return levels


func _test_tuner() -> void:
	print("Choosing a level")
	for best in Detail.HIGHEST + 1:
		var tuner := DetailTuner.new()
		var levels := _ride(tuner, best, 8)
		var is_careful := true
		for i in levels.size() - 1:
			is_careful = is_careful and levels[i + 1] - levels[i] <= 2
		var slow_rides := levels.filter(func(level: int) -> bool: return level > best).size()
		_check(tuner.level == best and is_careful and slow_rides <= 2,
				"smooth up to %d: found after %d rides, %d not smooth, %s" % [best, levels.find(best) + 1, slow_rides, str(levels)])
	var first := DetailTuner.new()
	first.learn(DetailTuner.FULL)
	_check(first.level == 0, "a full graphics card stays at its level")
	first.learn(DetailTuner.SLOW)
	_check(first.level == 0, "the lowest level stays, also if it is not smooth")
	var settled := DetailTuner.new()
	_ride(settled, 4, 8)
	settled.learn(DetailTuner.UNSURE)
	settled.learn(DetailTuner.TOO_SHORT)
	_check(settled.level == 4, "short or nearly smooth rides change nothing")
	settled.learn(DetailTuner.SLOW)
	_check(settled.level == 3, "a harder track brings it one level down")
	var held := DetailTuner.new()
	_ride(held, 5, 8)
	var later := _ride(held, 5, 20)
	_check(later.count(6) in [1, 2], "the next level is tried again only now and then: %s" % str(later))
	var now_faster := DetailTuner.new()
	_ride(now_faster, 3, 8)
	_ride(now_faster, Detail.HIGHEST, 50)
	_check(now_faster.level == Detail.HIGHEST, "one slow ride does not hold it down for ever")
	var copy := DetailTuner.new(JSON.parse_string(JSON.stringify(settled.to_dictionary())))
	_check(copy.to_dictionary() == settled.to_dictionary(), "saved and read again")
	for odd: Dictionary in [{}, {"level": "x"}, {"level": 99.0, "slow": -4.0, "smooth": 77.0}, {"level": null}]:
		var tuner := DetailTuner.new(odd)
		if tuner.level < 0 or tuner.level > Detail.HIGHEST or tuner.slow <= tuner.level or tuner.smooth > tuner.level:
			_check(false, "damaged file: %s" % str(odd))
	_check(DetailTuner.judge(60, 0.0, 0.5) == DetailTuner.TOO_SHORT and DetailTuner.judge(600, 0.0, 0.5) == DetailTuner.SMOOTH
			and DetailTuner.judge(600, 0.0, 0.95) == DetailTuner.FULL and DetailTuner.judge(600, 0.03, 0.5) == DetailTuner.UNSURE
			and DetailTuner.judge(600, 0.2, 0.5) == DetailTuner.SLOW, "rides are judged by slow seconds and the graphics card")


func _test_meter() -> void:
	print("Speed meter")
	var meter := SpeedMeter.new()
	for i in 60 * 65:
		meter.add_frame(1.0 / 60.0, 8.0)
	_check(meter.seconds in range(58, 61) and meter.slow_seconds == 0, "60 fps for 65 s: %d s measured, %d slow" % [meter.seconds, meter.slow_seconds])
	for i in 50 * 10:
		meter.add_frame(1.0 / 50.0, 17.0)
	_check(meter.slow_seconds in range(8, 12), "then 50 fps for 10 s: %d slow" % meter.slow_seconds)
	_check(is_equal_approx(meter.gpu_share(), 1.02), "the busiest part counts for the graphics card: %.2f" % meter.gpu_share())
	meter.free()


func _test_settings() -> void:
	print("Settings")
	var path := FOLDER.path_join("settings.json")
	DirAccess.remove_absolute(path)
	var settings := GameSettings.new(path)
	_check(settings.detail == GameSettings.DETAIL_AUTOMATIC and settings.detail_level("card 1x1") == 0, "automatic, and begins at level 0")
	var tuner := settings.detail_tuner("card 1x1")
	_ride(tuner, 8, 3)
	settings.detail_known["card 1x1"] = tuner.to_dictionary()
	settings.save()
	settings = GameSettings.new(path)
	_check(settings.detail_level("card 1x1") == tuner.level and tuner.level > 0, "remembered")
	_check(settings.detail_level("card 2x2") == 0, "another size of the picture begins again")
	settings.detail = GameSettings.DETAIL_BEST
	_check(settings.detail_level("card 1x1") == Detail.HIGHEST, "Best is the highest level")
	settings.detail = GameSettings.DETAIL_BASIC
	_check(settings.detail_level("card 1x1") == 0, "Basic is the lowest")
	DirAccess.remove_absolute(path)


## Every plant, from every distance: at least one version is complete.
func _test_versions() -> void:
	print("Versions")
	var chains: Dictionary[String, Array] = {"palm": SeaLife.PALM_VERSIONS.values()}
	for kind: String in SeaLife.CORALS.keys() + SeaLife.PLANTS.keys() + ["kelp"]:
		var levels := SeaLife.levels_of(kind)
		chains[kind] = [Vector2(0.0, levels.x), levels]
	var trees: Array = []
	for detail in Trees.DETAILS:
		trees.append(Trees._shown(detail))
	chains["tree"] = trees
	for level: int in [0, 4, Detail.HIGHEST]:
		Detail.level = level
		var gaps := 0
		var unseen := 0
		for kind in chains:
			var end: float = chains[kind][-1].y
			for apart: float in [0.0, 3.0, 9.0, 40.0]:
				var away := 0.25
				while away < (end * Detail.reach * (1.0 - 0.001) if end > 0.0 else 900.0):
					gaps += int(not chains[kind].any(func(shown: Vector2) -> bool: return _is_whole(shown, away)))
					# Godot may measure up to `apart` more or less; then the object must still be drawn.
					for measured: float in [maxf(away - apart, 0.0), away + apart]:
						for shown: Vector2 in chains[kind]:
							unseen += int(not _is_drawn_well(shown, apart, measured, away))
					away += 0.5
		_check(gaps == 0 and unseen == 0, "level %d: %d distances without a complete version, %d where it is not drawn" % [level, gaps, unseen])
	Detail.level = 0


## As in shaders/detail.gdshaderinc.
func _version_at(shown: Vector2, away: float) -> Vector2:
	var come := clampf((away / (shown.x * Detail.reach) - 1.0 + Detail.SOFT) / Detail.SOFT, 0.0, 1.0) if shown.x > 0.0 else 1.0
	var gone := clampf((away / (shown.y * Detail.reach) - 1.0) / Detail.SOFT, 0.0, 1.0) if shown.y > 0.0 else 0.0
	return Vector2(come, gone)


func _is_whole(shown: Vector2, away: float) -> bool:
	return _version_at(shown, away) == Vector2(1.0, 0.0)


func _is_seen(shown: Vector2, away: float) -> bool:
	var now := _version_at(shown, away)
	return now.x > 0.0 and now.y < 1.0


## Drawn if any of it is seen, and by the shader that can change it unless it is whole.
func _is_drawn_well(shown: Vector2, apart: float, measured: float, away: float) -> bool:
	for part in Detail.parts_of(shown, apart):
		if measured >= part["range"].x and (part["range"].y == 0.0 or measured <= part["range"].y):
			return part["is_changing"] or _is_whole(shown, away)
	return not _is_seen(shown, away)


func _test_game() -> void:
	print("After a ride")
	var main: Control = load("res://scenes/main.tscn").instantiate()
	main.storage = RideStorage.new(FOLDER)
	main.settings = GameSettings.new(FOLDER.path_join("settings.json"))
	main.sensors.path = FOLDER.path_join("sensors.json")
	root.add_child(main)
	var kind: String = main._screen_kind()
	main._meter_screen = kind
	main._meter = SpeedMeter.new()
	main._meter.seconds = 600
	main._adjust_detail()
	_check(main.settings.detail_level(kind) == 1, "a smooth ride gives one level more")
	main._meter.slow_seconds = 200
	main._adjust_detail()
	_check(main.settings.detail_level(kind) == 0, "a slow one takes it back")
	main._meter.slow_seconds = 0
	main.settings.detail = GameSettings.DETAIL_BASIC
	var before := str(main.settings.detail_known)
	main._adjust_detail()
	_check(str(main.settings.detail_known) == before, "nothing is learned when the level is fixed")
	main._meter.free()
	main.free()
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)
