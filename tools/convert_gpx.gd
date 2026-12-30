extends SceneTree
## Makes a track from a GPS file. Easiest with convert_gpx.bat in the project folder:
##   convert_gpx.bat <file.gpx> "<track name>" [options]
## Options:
##   --mood summer|autumn|evening    look of the scenery (summer)
##   --loop yes|no|turn              default: a loop if finish and start are within 300 m;
##                                   turn: the ride comes back to its start on the same road,
##                                   and gets a turning circle there
##   --start <min>                   where a lap of the loop starts, by time since the start
##   --with <file.gpx>               another recording of the same ride, to average the
##                                   positions (can be given more than once); heights come
##                                   from the first file
##   --smooth <m>                    smoothing of positions (8)
##   --smooth-height <m>             smoothing of heights (40)
##   --from <min> --to <min>         use only this part of the ride, by time since its start
##   --skip <min>-<min>              leave out a stop or detour (can be given more than once)
##   --laps average                  one lap from the average of all laps in the recording,
##                                   without the way to and from the loop
##   --turn clockwise|counterclockwise   direction of that lap (as ridden first)
##   --public yes                    save in tracks/, for a recording that may be passed on
## The track is saved in tracks/local/, which Git ignores, and appears in the game at the next start.


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(arguments: PackedStringArray) -> int:
	var converter := GpxConverter.new()
	var mood := "summer"
	var folder := TrackLibrary.LOCAL_FOLDER
	var laps := ""
	var is_public := ""
	var from := 0.0
	var to := INF
	var skip: Array[Vector2] = []
	var start := NAN
	var with := PackedStringArray()
	var plain := PackedStringArray()
	var i := 0
	while i < arguments.size():
		var value := arguments[i + 1] if i + 1 < arguments.size() else ""
		match arguments[i]:
			"--mood":
				mood = value
			"--loop":
				converter.loop = value
			"--smooth":
				converter.smooth_m = value.to_float()
			"--smooth-height":
				converter.smooth_height_m = value.to_float()
			"--from":
				from = value.to_float()
			"--to":
				to = value.to_float()
			"--skip":
				skip.append(Vector2(value.get_slice("-", 0).to_float(), value.get_slice("-", 1).to_float()))
			"--start":
				start = value.to_float()
			"--with":
				with.append(value)
			"--laps":
				laps = value
			"--turn":
				converter.turn = value
			"--public":
				is_public = value
			_:
				plain.append(arguments[i])
				i -= 1
		i += 2
	if plain.size() != 2 or mood not in GpxConverter.MOODS or converter.loop not in ["auto", "yes", "no", "turn"] \
			or converter.smooth_height_m < 4.0 or laps not in ["", "average"] or is_public not in ["", "yes"] \
			or converter.turn not in ["as_ridden", "clockwise", "counterclockwise"] \
			or (converter.turn != "as_ridden" and laps == ""):
		print("Use: convert_gpx.bat <file.gpx> \"<track name>\" [--mood summer|autumn|evening]"
				+ " [--loop yes|no|turn] [--smooth <m>] [--smooth-height <m>]"
				+ " [--from <min>] [--to <min>] [--skip <min>-<min>] [--start <min>]"
				+ " [--with <file.gpx>]"
				+ " [--laps average [--turn clockwise|counterclockwise]] [--public yes]")
		return 1
	converter.average_laps = laps == "average"
	var other_folder := TrackLibrary.FOLDER
	if is_public == "yes":
		other_folder = folder
		folder = TrackLibrary.FOLDER
	var points := GpxConverter.read_points(plain[0])
	if points.is_empty():
		print("No GPS points found in %s" % plain[0])
		return 1
	for path in with:
		var other := GpxConverter.read_points(path)
		if other.is_empty():
			print("No GPS points found in %s" % path)
			return 1
		converter.others.append(other)
	if not is_nan(start):
		var times := GpxConverter.cut(points, start, INF)
		if times.is_empty():
			print("No GPS point at the time of --start.")
			return 1
		converter.start_at = times[0]
	if from > 0.0 or to < INF or not skip.is_empty():
		points = GpxConverter.cut(points, from, to, skip)
		if points.is_empty():
			print("No GPS points between these times. Does the file have times?")
			return 1
	var track := converter.convert(points, plain[1], mood)
	for line in converter.report:
		print("  " + line)
	if track == null:
		print("No track made. " + converter.error)
		return 1
	print("  adding trees, flowers and buildings, which can take a few minutes on a long track")
	var planner := RealmPlanner.new()
	planner.plan(track, mood)
	print("  scenery: " + planner.report)
	var path := "%s/%s.tres" % [folder, track.id]
	DirAccess.make_dir_recursive_absolute(folder)
	if ResourceLoader.exists("%s/%s.tres" % [other_folder, track.id]):
		print("No track made. There is already another track with this name.")
		return 1
	var result := ResourceSaver.save(track, path)
	print("Saved %s" % path if result == OK else "Could not save %s" % path)
	return 0 if result == OK else 1
