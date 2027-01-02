extends SceneTree
## Measures how fast each part of a track is drawn, to see where there is time for more details
## and where there is too much:
## godot --path <project> --audio-driver Dummy --script res://tools/fps_profile.gd -- <track file> <result.csv> [places] [level of detail]
## Needs a real window, 2560x1440 (the screen of the slowest PC we support), and nothing else
## running. Compare two versions in turns, because a PC gets slower after heavy work.

const SCREEN := Vector2i(2560, 1440)
const FRAMES := 10        # measured at each place
const SETTLE := 6         # frames drawn before that
const VIEWS := 3


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	var data := "user://fps_profile"  # never the real ride history
	Detail.level = int(arguments[3]) if arguments.size() > 3 else 0
	var ride: Node = load("res://scenes/ride.tscn").instantiate()
	ride.track = load(arguments[0])
	ride.storage = RideStorage.new(data)
	ride.settings = GameSettings.new(data.path_join("settings.json"))
	root.add_child(ride)
	ride._saved = true  # nothing to save
	ride.set_physics_process(false)
	root.borderless = true
	root.position = Vector2i.ZERO
	root.size = SCREEN
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var length: float = ride.track.length
	var count := int(arguments[2]) if arguments.size() > 2 else clampi(int(length / 25.0), 64, 200)
	var lines: PackedStringArray = ["share,ms_view_1,ms_view_2,ms_view_3"]
	var totals := [0.0, 0.0, 0.0]
	var slowest := [0.0, 0.0, 0.0]
	await create_timer(1.5).timeout
	for i in count:
		var share := (i + 0.5) / count
		ride.physics.s = length * share
		ride._previous_s = ride.physics.s
		await process_frame
		await process_frame
		while _is_loading(ride._track_view, share):
			await process_frame
		var line := "%.4f" % share
		for view in VIEWS:
			ride._set_view(view)
			for k in SETTLE:
				await process_frame
			var from := Time.get_ticks_usec()
			for k in FRAMES:
				await process_frame
			var time := (Time.get_ticks_usec() - from) / 1000.0 / FRAMES
			totals[view] += time / count
			slowest[view] = maxf(slowest[view], time)
			line += ",%.2f" % time
		lines.append(line)
	FileAccess.open(arguments[1], FileAccess.WRITE).store_string("\n".join(lines) + "\n")
	for view in VIEWS:
		print("PROFILE %s level %d view %d: %.1f ms on average (%d fps), slowest place %.1f ms (%d fps)" % [ride.track.id, Detail.level, view + 1,
				totals[view], roundi(1000.0 / totals[view]), slowest[view], roundi(1000.0 / slowest[view])])
	quit()


## True while a part of a long track near this place is still being built.
func _is_loading(view: TrackView, share: float) -> bool:
	var loader := view._loader
	if loader._count == 1:
		return false
	if loader._task >= 0 or loader._building != null or not loader._to_add.is_empty():
		return true
	var at := view.road.plan_at(share * view.samples, 0.0)
	for i in loader._count:
		if i not in loader.loaded and loader._distance(i, at) < SectionLoader.LOAD_WITHIN - 5.0:
			return true
	return false
