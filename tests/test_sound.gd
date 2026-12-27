extends SceneTree
## Headless test of the bike sounds: files, volume and pitch by speed, freewheel, pause.
## godot --headless --path <project> --script res://tests/test_sound.gd

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_files()
	_test_speed()
	_test_freewheel()
	await _test_playing()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_files() -> void:
	print("Files")
	_check(AudioServer.get_bus_index(GameSound.EFFECTS) > 0, "sound effects have their own bus")
	var names: Array[String] = ["tires", "wind"]
	for level in BikeSound.CLICK_LEVELS:
		names.append("freewheel_%d" % level)
	for sound in names:
		var stream: AudioStreamWAV = load(BikeSound.FOLDER + sound + ".wav")
		_check(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.get_length() > 1.0,
				"%s repeats" % sound)


func _test_speed() -> void:
	print("Speed")
	_check(BikeSound.volumes(0.0, true).values().all(func(v: float) -> bool: return v == 0.0),
			"silent when stopped")
	var slow := BikeSound.volumes(4.0, false)
	var fast := BikeSound.volumes(8.0, false)
	_check(is_equal_approx(fast["tires"], 2.0 * slow["tires"]), "tires: twice the speed, twice the volume")
	_check(is_equal_approx(fast["wind"], 4.0 * slow["wind"]), "wind: twice the speed, four times the volume")
	var loudest := BikeSound.volumes(40.0, false)
	_check(loudest["tires"] == 1.0 and loudest["wind"] == BikeSound.WIND_VOLUME, "volume has a limit")
	_check(BikeSound.pitch("tires", 10.0) > BikeSound.pitch("tires", 3.0), "tires sound higher when faster")


func _test_freewheel() -> void:
	print("Freewheel")
	_check(BikeSound.volumes(8.0, false).size() == 2, "quiet while pedaling")
	_check(BikeSound.volumes(8.0, true).size() == 3, "clicks while coasting")
	var worst := 0.0
	var speed := 0.6
	while speed < 25.0:
		var level := BikeSound.click_level(speed)
		var pitch := BikeSound.pitch("freewheel_%d" % level, speed)
		var clicks := BikeSound.SLOWEST_CLICKS * pow(2.0, level) * pitch
		worst = maxf(worst, absf(clicks / (speed * BikeSound.CLICKS_PER_M) - 1.0))
		speed *= 1.05
	_check(worst < 1e-6, "click rate follows the wheel from 0.6 to 25 m/s")


func _test_playing() -> void:
	print("Playing")
	var sound := BikeSound.new()
	root.add_child(sound)
	sound.speed = 8.0
	sound.coasting = true
	await create_timer(0.4).timeout
	_check(_playing(sound) == ["tires", "wind", "freewheel_%d" % BikeSound.click_level(8.0)],
			"three sounds while coasting")
	sound.coasting = false
	await create_timer(0.4).timeout
	_check(_playing(sound) == ["tires", "wind"], "freewheel stops when pedaling")
	paused = true
	await create_timer(0.4).timeout
	_check(_playing(sound).is_empty(), "silent while paused")
	paused = false
	await create_timer(0.4).timeout
	_check(_playing(sound) == ["tires", "wind"], "sound returns after the pause")
	sound.free()
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds


func _playing(sound: BikeSound) -> Array:
	return sound._players.keys().filter(func(key: String) -> bool: return sound._players[key].playing)
