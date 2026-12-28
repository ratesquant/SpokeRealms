class_name RideStorage
extends RefCounted
## Ride history, one JSON file per track, and one CSV file per ride with a line per second.

var _folder: String


func _init(folder: String = "user://rides") -> void:
	_folder = folder


func load_rides(track_id: String) -> Array[Dictionary]:
	var rides: Array[Dictionary] = []
	var saved: Variant = JsonFile.read(_path(track_id)).get("rides")
	if saved is Array:
		for ride: Variant in saved:
			if ride is Dictionary:
				rides.append(ride)
	return rides


## Rides on all tracks.
func load_all_rides() -> Array[Dictionary]:
	var rides: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(_folder):
		for file in DirAccess.get_files_at(_folder):
			if file.ends_with(".json"):
				rides.append_array(load_rides(file.trim_suffix(".json")))
	return rides


## For a ride that starts now. The file is made after its first second.
func new_recorder(track_id: String) -> RideRecorder:
	var now := Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path := _folder.path_join("%s_%s" % [track_id, now])
	var number := 2
	var free_path := path
	while FileAccess.file_exists(free_path + ".csv"):
		free_path = "%s_%d" % [path, number]
		number += 1
	return RideRecorder.new(free_path + ".csv")


func add_ride(track_id: String, ride: Dictionary) -> Error:
	var rides := load_rides(track_id)
	rides.append(ride)
	return JsonFile.write(_path(track_id), {"version": 1, "rides": rides})


static func best_standing_lap(rides: Array[Dictionary]) -> float:
	var best := INF
	for ride in rides:
		best = minf(best, RideStats.best_standing_lap(ride.get("lap_times_s", [])))
	return best


static func best_lap(rides: Array[Dictionary]) -> float:
	var best := INF
	for ride in rides:
		best = minf(best, RideStats.best_lap(ride.get("lap_times_s", [])))
	return best


func _path(track_id: String) -> String:
	return _folder.path_join(track_id + ".json")
