extends SceneTree
## Headless test of the fireworks, on every track that has them.
## godot --headless --path <project> --script res://tests/test_fireworks.gd

const DT := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var stream: AudioStreamWAV = load(Fireworks.SOUND)
	_check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and not stream.stereo, "the bang is mono and plays once, %.1f s" % stream.get_length())
	var shows := 0
	for file in DirAccess.get_files_at("res://tracks"):
		if not file.ends_with(".tres"):
			continue
		var track: TrackData = load("res://tracks/" + file)
		if track.fireworks_at >= 0.0:
			shows += 1
			_test_track(track)
	_check(shows > 0, "%d track(s) with fireworks" % shows)
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_track(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track)
	var show := view.fireworks
	var step := view.sample_length()

	var nearest := INF
	var lowest := INF
	for i in Fireworks.SHELLS.size():
		var at := show._shells[i].global_position
		nearest = minf(nearest, view.road_distance(at) - Fireworks.SHELLS[i].w)
		lowest = minf(lowest, at.y - Fireworks.SHELLS[i].w - view.terrain.height(Vector2(at.x, at.z)))
	_check(nearest > 50.0, "no spark comes nearer to the road than %.0f m" % nearest)
	_check(lowest > -30.0, "the lowest spark is at %.0f m, when it has gone out" % lowest)
	var is_free := true
	for balloon in view.balloons.placed:
		is_free = is_free and not show.is_near(Vector2(balloon.x, balloon.z), view)
	_check(is_free and not view.balloons.placed.is_empty(), "none of the %d balloons is in front of or beside it" % view.balloons.placed.size())
	_check(view.rainbow.strength_at(show.start_s / step) < 0.1, "the rainbow is gone when it begins")

	var heard: Array[Array] = []  # kind, seconds, lap
	var now := [0.0, 0]
	show.played.connect(func(kind: String) -> void: heard.append([kind, now[0], now[1]]))
	for i in Fireworks.FRAMES_TO_PREPARE + 1:
		show.follow(0.0, Vector3.ZERO, DT)
	_check(heard.is_empty() and not _is_seen(show) and show.dusk == 0.0, "nothing happens at the start of a ride")

	for power: float in [100.0, 220.0, 500.0]:
		var lap: int = now[1] + 1
		now[1] = lap
		now[0] = 0.0
		heard.clear()
		var s: float = (lap - 1) * track.length + show.start_s - 200.0
		show.follow(s, Vector3.ZERO, 100.0)
		var physics := BikePhysics.new(track)
		physics.s = s
		var at_start := 0.0
		var is_early := false
		var is_ahead := true
		var darkest_at_start := 0.0
		var widest := 0.0
		while s < (lap - 1) * track.length + show.start_s + 60.0 or now[0] < 60.0:
			physics.step(power, 0.0, DT / 2.0)
			physics.step(power, 0.0, DT / 2.0)
			s = physics.s
			var here := view.wrap_sample(s / step)
			var eye := view.road.plan_at(here, 0.0)
			show.follow(s, Vector3(eye.x, view.road.height_at(here) + 2.0, eye.y), DT)
			if s < (lap - 1) * track.length + show.start_s:
				is_early = is_early or show.is_flying()
				darkest_at_start = show.dusk
				at_start = physics.v
			else:
				now[0] += DT
			var forward := view.road.forward(here)
			for i in Fireworks.SHELLS.size():
				if absf(show._since - Fireworks.SHELLS[i].x - Fireworks.RISE - 0.5) < DT / 2.0:
					var at := show._shells[i].global_position
					var angle := absf(Vector2(forward.x, forward.z).angle_to(Vector2(at.x, at.z) - eye))
					widest = maxf(widest, angle)
					is_ahead = is_ahead and angle < deg_to_rad(45.0)
		var launches := heard.filter(func(sound: Array) -> bool: return sound[0] == "launch")
		var bangs := heard.filter(func(sound: Array) -> bool: return sound[0] == "bang")
		_check(launches.size() == Fireworks.SHELLS.size() and bangs.size() == launches.size() and not is_early,
				"%.0f W, %.1f m/s at the top: %d shells and bangs, once in the lap" % [power, at_start, bangs.size()])
		_check(is_ahead, "all burst ahead of the rider, at most %.0f° to the side" % rad_to_deg(widest))
		var late: float = bangs[0][1] - launches[0][1] - Fireworks.RISE
		_check(late > 0.7 and late < 2.5, "the first bang comes %.1f s after its light" % late)
		_check(darkest_at_start > 0.25, "it is dusk when it begins (%.2f)" % darkest_at_start)
		_check(not _is_seen(show) and show.dusk == 0.0, "all gone a minute later, and light again")
	view.free()


func _is_seen(show: Fireworks) -> bool:
	return show._dome.visible or show._shells.any(func(shell: MultiMeshInstance3D) -> bool: return shell.visible)
