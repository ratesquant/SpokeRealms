extends SceneTree
## Makes a track from a GPS file. Easiest with convert_gpx.bat in the project folder:
##   convert_gpx.bat <file.gpx> "<track name>" [options]
## Options:
##   --mood summer|autumn|evening    look of the scenery (summer)
##   --loop yes|no                   default: a loop if finish and start are within 300 m
##   --smooth <m>                    smoothing of positions (8)
##   --smooth-height <m>             smoothing of heights (40)
## The track is saved in tracks/local/, which Git ignores, and appears in the game at the next start.


func _initialize() -> void:
	quit(_run(OS.get_cmdline_user_args()))


func _run(arguments: PackedStringArray) -> int:
	var converter := GpxConverter.new()
	var mood := "summer"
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
			_:
				plain.append(arguments[i])
				i -= 1
		i += 2
	if plain.size() != 2 or mood not in GpxConverter.MOODS or converter.loop not in ["auto", "yes", "no"] \
			or converter.smooth_height_m < 4.0:
		print("Use: convert_gpx.bat <file.gpx> \"<track name>\" [--mood summer|autumn|evening]"
				+ " [--loop yes|no] [--smooth <m>] [--smooth-height <m>]")
		return 1
	var points := GpxConverter.read_points(plain[0])
	if points.is_empty():
		print("No GPS points found in %s" % plain[0])
		return 1
	var track := converter.convert(points, plain[1], mood)
	for line in converter.report:
		print("  " + line)
	if track == null:
		print("No track made. " + converter.error)
		return 1
	var path := "%s/%s.tres" % [TrackLibrary.LOCAL_FOLDER, track.id]
	DirAccess.make_dir_recursive_absolute(TrackLibrary.LOCAL_FOLDER)
	if ResourceLoader.exists("%s/%s.tres" % [TrackLibrary.FOLDER, track.id]):
		print("No track made. There is already another track with this name.")
		return 1
	var result := ResourceSaver.save(track, path)
	print("Saved %s" % path if result == OK else "Could not save %s" % path)
	return 0 if result == OK else 1
