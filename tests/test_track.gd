extends SceneTree
## Headless test: the visible rail matches the physics, and keyboard power works.
## godot --headless --path <project> --script res://tests/test_track.gd

var _failures := 0


func _initialize() -> void:
	_test_rail()
	_test_keyboard_power()
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_rail() -> void:
	print("Rail curve")
	var track: TrackData = load("res://tracks/rolling_mile.tres")
	var view := TrackView.new()
	view.build(track)
	var rail := view.curve
	var baked := rail.get_baked_length()
	_check(absf(baked - track.length) < 0.1, "length %.3f m (expected %.3f)" % [baked, track.length])
	_check(rail.get_point_position(0).distance_to(
			rail.get_point_position(rail.point_count - 1)) < 0.001, "loop is closed")
	var height_error := 0.0
	var slope_error := 0.0
	for i in 1000:
		var s := (i + 0.5) / 1000.0 * track.length
		var at := rail.sample_baked(s / track.length * baked, true)
		var ahead := rail.sample_baked((s + 0.5) / track.length * baked, true)
		var behind := rail.sample_baked((s - 0.5) / track.length * baked, true)
		height_error = maxf(height_error, absf(at.y - track.height(s)))
		slope_error = maxf(slope_error,
				absf((ahead.y - behind.y) / ahead.distance_to(behind) - track.sin_slope(s)))
	_check(height_error < 0.01, "largest height error %.4f m" % height_error)
	_check(slope_error < 0.001, "largest slope error %.5f" % slope_error)
	print("        radius %.2f m" % view.radius)
	view.free()


func _test_keyboard_power() -> void:
	print("Keyboard power")
	var source := KeyboardPowerSource.new()
	_check(source.get_power() == 0.0, "starts at 0 W")
	_press(source, KEY_DOWN, 1)
	_check(source.get_power() == 0.0, "does not go below 0 W")
	_press(source, KEY_UP, 3)
	_press(source, KEY_DOWN, 1)
	_check(source.get_power() == 20.0, "changes in 10 W steps")
	_press(source, KEY_UP, 200)
	_check(source.get_power() == 1000.0, "does not go above 1000 W")
	source.free()


func _press(source: KeyboardPowerSource, key: Key, times: int) -> void:
	for i in times:
		var event := InputEventKey.new()
		event.keycode = key
		event.pressed = true
		source._unhandled_key_input(event)
