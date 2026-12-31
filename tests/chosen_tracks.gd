extends RefCounted
## The tracks a test looks at: all tracks in tracks/, or only those named after "--", so
## that long tracks can be tested at the same time:
## godot --headless --path <project> --script res://tests/test_trees.gd -- skyuka_climb


static func load_all() -> Array[TrackData]:
	var names := OS.get_cmdline_user_args()
	return TrackLibrary.load_all(false).filter(func(track: TrackData) -> bool:
		return names.is_empty() or track.id in names)


## Without the undersea tracks, which have a test of their own (test_sea.gd).
static func load_on_land() -> Array[TrackData]:
	return load_all().filter(func(track: TrackData) -> bool: return not track.is_sea)
