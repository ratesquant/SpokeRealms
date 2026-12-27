class_name TrackLibrary
extends RefCounted
## Finds the tracks. Add a .tres file to res://tracks/ to add a track.

const FOLDER := "res://tracks"
const CATEGORIES: Array[String] = ["Flat", "Rolling", "Climbs"]


static func load_all() -> Array[TrackData]:
	var tracks: Array[TrackData] = []
	for file in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			var track := load(FOLDER.path_join(file)) as TrackData
			if track != null:
				tracks.append(track)
	return tracks
