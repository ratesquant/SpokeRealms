extends SceneTree
## Headless test of the finish: bell, fanfare and confetti cannons, on every track or one.
## godot --headless --path <project> --script res://tests/test_finish.gd [-- <track id>]

const SPEED := 8.94          # m/s, 20 mph
const DT := 1.0 / 60.0

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_files()
	var only := OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://tracks"):
		if file.ends_with(".tres") and (only.is_empty() or file.get_basename() == only[0]):
			_test_track(load("res://tracks/" + file))
	await create_timer(0.2).timeout  # lets the audio thread let go of the sounds
	print("PASS" if _failures == 0 else "FAIL: %d check(s)" % _failures)
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, text: String) -> void:
	print(("  ok    " if ok else "  FAIL  ") + text)
	if not ok:
		_failures += 1


func _test_files() -> void:
	print("Files")
	for sound: String in ["bell", "cannon", "fanfare"]:
		var stream: AudioStreamWAV = load(FinishShow.FOLDER + sound + ".wav")
		_check(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and stream.stereo == (sound == "fanfare"),
				"%s plays once, %.1f s" % [sound, stream.get_length()])


func _test_track(track: TrackData) -> void:
	print(track.display_name)
	var view := TrackView.new()
	root.add_child(view)
	view.build(track)
	var show := FinishShow.new()
	view.add_child(show)
	show.build(track, view)
	_check(show.cannons.size() >= 4, "%d cannons" % show.cannons.size())
	var nearest := INF
	var highest := 0.0
	for cannon in show.cannons:
		nearest = minf(nearest, view.road_distance(cannon.global_position))
		var ground := view.on_ground(cannon.global_position)
		highest = maxf(highest, absf(ground.y - cannon.global_position.y))
	_check(nearest > TrackView.ROAD_HALF_WIDTH + 0.6, "they stand %.1f m from the centre line" % nearest)
	_check(highest < 0.3, "and on the ground (within %.2f m)" % highest)

	var heard: Array[Array] = []  # kind and total distance
	var ridden := [0.0]
	show.played.connect(func(kind: String) -> void: heard.append([kind, ridden[0]]))
	for i in FinishShow.FRAMES_TO_PREPARE + 1:
		show.follow(0.0, DT)
	_check(heard.is_empty() and not show.is_paper_visible(), "nothing happens at the start")
	# Only the road around the line matters, so the rest of each lap goes by in one jump.
	var seen_before := false
	var seen_at_pair := true
	var seconds := 0.0
	for lap in [1, 2]:
		var line: float = lap * track.length
		ridden[0] = line - 150.0
		while ridden[0] < line + 200.0:
			ridden[0] += SPEED * DT
			show.follow(ridden[0], DT)
			seconds += DT if show.is_paper_visible() else 0.0
			seen_before = seen_before or (ridden[0] < line and show.is_paper_visible())
			for pair in FinishShow.PAIRS:
				if absf(ridden[0] - line - pair.x) < 0.1:
					var age: float = pair.x / SPEED - pair.y
					seen_at_pair = seen_at_pair and age > 1.0 and age < 3.0 and show.is_paper_visible()
	_check(heard.map(func(sound: Array) -> String: return sound[0]) == ["bell", "finish", "bell", "finish"],
			"bell and finish once in each lap")
	var worst := 0.0
	for i in heard.size():
		var place: float = (i / 2 + 1) * track.length - (FinishShow.BELL_BEFORE if i % 2 == 0 else 0.0)
		worst = maxf(worst, absf(heard[i][1] - place))
	_check(worst < 0.2, "100 m before the line and at the line (within %.2f m)" % worst)
	_check(not seen_before, "no confetti before the line")
	_check(seen_at_pair, "the air is full of confetti when the rider gets to each pair")
	_check(not show.is_paper_visible() and seconds < 2.0 * (FinishShow.LASTS + 3.0),
			"gone after %.0f s" % (seconds / 2.0))
	view.free()
