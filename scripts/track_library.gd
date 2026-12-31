class_name TrackLibrary
extends RefCounted
## Finds the tracks. Add a .tres file to res://tracks/ to add a track.
## Tracks steeper than TrackData.MAX_GRADE are refused.

const FOLDER := "res://tracks"
## Tracks made from GPS files. Git ignores this folder, because such files often may not be
## passed on. Move a track to FOLDER to include it in the game.
const LOCAL_FOLDER := "res://tracks/local"
## A realm is a world with its own look. Meadowvale is the rural countryside,
## Reefhaven a warm sea with islands.
const REALMS: Array[String] = ["Meadowvale", "Reefhaven"]


## From the least climbing to the most.
static func load_all(with_local := true) -> Array[TrackData]:
	var tracks: Array[TrackData] = []
	var climbs: Dictionary[TrackData, float] = {}
	for path in _files(FOLDER) + (_files(LOCAL_FOLDER) if with_local else PackedStringArray()):
		var track := load(path) as TrackData
		if track == null:
			continue
		if track.max_grade() > TrackData.MAX_GRADE + 1e-6:
			push_error("%s is steeper than the limit, skipping it" % path)
			continue
		if track.realm not in REALMS:
			push_error("%s is in an unknown realm, skipping it" % path)
			continue
		climbs[track] = track.total_climb()
		tracks.append(track)
	tracks.sort_custom(func(a: TrackData, b: TrackData) -> bool: return climbs[a] < climbs[b])
	return tracks


static func _files(folder: String) -> PackedStringArray:
	var paths := PackedStringArray()
	if DirAccess.dir_exists_absolute(folder):
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tres"):
				paths.append(folder.path_join(file))
	return paths
