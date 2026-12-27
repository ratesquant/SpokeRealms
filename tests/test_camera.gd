extends SceneTree
## Headless test of where the rider and horizon appear in each camera view.
## godot --headless --path <project> --script res://tests/test_camera.gd

var _failures := 0
var _camera := FollowCamera.new()


func _initialize() -> void:
	root.add_child(_camera)
	_run.call_deferred()


func _run() -> void:
	print("Rider framing (0 = top of screen, 1 = bottom)")
	for view: FollowCamera.View in [FollowCamera.View.CHASE, FollowCamera.View.CLOSE]:
		_camera.view = view
		for grade: float in [0.0, 0.05, -0.05, 0.196, -0.196]:
			_camera.follow(_rider(grade))
			var top := 1.0
			var bottom := 0.0
			for x: float in [-0.225, 0.225]:
				for y: float in [0.05, 1.55]:
					for z: float in [-0.85, 0.85]:
						var at := _screen_y(_rider(grade) * Vector3(x, y, z))
						top = minf(top, at)
						bottom = maxf(bottom, at)
			_check(top >= 0.5 and bottom <= 0.97, "view %d at %+.0f%%: rider from %.2f to %.2f" % [
					view + 1, grade * 100.0, top, bottom])

	print("Level horizon")
	_check(FollowCamera.tilt_for_slope(0.05) == 0.0 and FollowCamera.tilt_for_slope(-0.05) == 0.0,
			"no tilt on 5% grades")
	var up := rad_to_deg(FollowCamera.tilt_for_slope(0.15))
	var down := rad_to_deg(FollowCamera.tilt_for_slope(-0.15))
	_check(up > 1.0 and up < rad_to_deg(asin(0.15)) and is_equal_approx(up, -down),
			"15%% grade (%.1f deg) tilts the camera %.1f deg" % [rad_to_deg(asin(0.15)), up])
	for view: FollowCamera.View in FollowCamera.VIEWS:
		_camera.view = view
		_camera.follow(_rider(0.15))
		_check(absf(_camera.global_basis.x.y) < 1e-5, "view %d never leans sideways" % (view + 1))

	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _rider(sin_slope: float) -> Transform3D:
	var forward := Vector3(0.6, 0.0, -0.8) * sqrt(1.0 - sin_slope * sin_slope)
	forward.y = sin_slope
	return Transform3D(Basis.looking_at(forward), Vector3(100, 5, 20))


func _screen_y(point: Vector3) -> float:
	var local := _camera.global_transform.affine_inverse() * point
	return 0.5 - 0.5 * local.y / -local.z / tan(deg_to_rad(_camera.fov) / 2.0)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1
