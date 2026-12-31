class_name RideStorage
extends RefCounted
## Ride history, one JSON file per track, and one CSV file per ride with a line per second.

## Keyboard power is not real, so these rides count only in debug mode. Rides without a power
## source were saved before there were power meters. All rides always stay in the files.
var with_keyboard_rides := false

var _folder: String


func _init(folder: String = "user://rides") -> void:
	_folder = folder


## Rides that count for the history and the records, oldest first.
func load_rides(track_id: String) -> Array[Dictionary]:
	return _read_rides(track_id).filter(func(ride: Dictionary) -> bool:
		return with_keyboard_rides or ride.get("power_source") == PowerCurve.METER)


func _read_rides(track_id: String) -> Array[Dictionary]:
	var rides: Array[Dictionary] = []
	var saved: Variant = JsonFile.read(_path(track_id)).get("rides")
	if saved is Array:
		for ride: Variant in saved:
			if ride is Dictionary:
				rides.append(ride)
	return rides


## Rides that count on all tracks, oldest first, each with its "track_id".
func load_all_rides() -> Array[Dictionary]:
	var rides: Array[Dictionary] = []
	if DirAccess.dir_exists_absolute(_folder):
		for file in DirAccess.get_files_at(_folder):
			if file.ends_with(".json"):
				for ride in load_rides(file.trim_suffix(".json")):
					ride["track_id"] = file.trim_suffix(".json")
					rides.append(ride)
	rides.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("date", "")) < str(b.get("date", "")))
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


## The file with a line per second that a ride names in "seconds_file".
func seconds_path(file: String) -> String:
	return _folder.path_join(file.get_file())


func add_ride(track_id: String, ride: Dictionary) -> Error:
	var rides := _read_rides(track_id)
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


## The fastest full lap, also from a standing start: a long track is often ridden only once.
static func best_time(rides: Array[Dictionary]) -> float:
	return minf(best_lap(rides), best_standing_lap(rides))


func _path(track_id: String) -> String:
	return _folder.path_join(track_id + ".json")
