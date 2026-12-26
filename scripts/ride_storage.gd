class_name RideStorage
extends RefCounted
## Ride history, one JSON file per track.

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


func add_ride(track_id: String, stats: RideStats) -> Error:
	var rides := load_rides(track_id)
	rides.append(stats.to_dictionary())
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
