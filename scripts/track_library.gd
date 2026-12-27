class_name TrackLibrary
extends RefCounted
## Finds the tracks. Add a .tres file to res://tracks/ to add a track.
## Tracks steeper than TrackData.MAX_GRADE are refused.

const FOLDER := "res://tracks"
const CATEGORIES: Array[String] = ["Flat", "Rolling", "Climbs"]


static func load_all() -> Array[TrackData]:
	var tracks: Array[TrackData] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			var track := load(FOLDER.path_join(file)) as TrackData
			if track == null:
				continue
			if track.max_grade() > TrackData.MAX_GRADE + 1e-6:
				push_error("%s is steeper than the limit, skipping it" % file)
				continue
			tracks.append(track)
	return tracks
